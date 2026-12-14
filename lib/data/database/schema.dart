import 'package:sqlite3/sqlite3.dart';

/// Version of the application schema, independent of the cipher profile.
const databaseSchemaVersion = 8;

/// Creates the initial schema atomically on a verified encrypted connection.
/// Existing or unknown databases are never replaced or guessed.
void migrateDatabase(Database db) {
  // Rebuilding the parent events table requires foreign keys to be disabled
  // outside the transaction. Integrity is checked before committing.
  db.execute('PRAGMA foreign_keys = OFF');
  db.execute('PRAGMA recursive_triggers = ON');
  db.execute('PRAGMA legacy_alter_table = ON');
  db.execute('BEGIN IMMEDIATE');
  try {
    final version =
        db.select('PRAGMA user_version').single.values.single as int;
    if (version > databaseSchemaVersion) {
      throw StateError('Database requires a newer application version');
    }
    if (version == 0) {
      final tables = db.select(
        "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'",
      );
      if (tables.isNotEmpty) throw StateError('Unknown database format');
      for (final statement in _initialSchema) {
        db.execute(statement);
      }
      for (final statement in _migrationFromVersion3) {
        db.execute(statement);
      }
      db.execute(
        "INSERT INTO database_meta VALUES (1, 5, 1, 'ruffle-v1', '0.1.0')",
      );
      db.execute('PRAGMA user_version = 5');
      _migrateGuestReceipts(db);
    } else {
      final rows = db.select(
        'SELECT schema_version, cipher_profile_version, format_id FROM database_meta WHERE id = 1',
      );
      if (rows.length != 1 ||
          rows.single['schema_version'] != version ||
          rows.single['cipher_profile_version'] != 1 ||
          rows.single['format_id'] != 'ruffle-v1') {
        throw StateError('Unsupported database format');
      }
      if (version == 1) {
        for (final statement in _migrationFromVersion1) {
          db.execute(statement);
        }
      }
      if (version <= 2) {
        final inconsistent = db.select(
          "SELECT a.id FROM media_assets a WHERE (SELECT COALESCE(SUM(length(c.bytes)),0) FROM media_chunks c WHERE c.asset_id=a.id) > a.byte_length OR (a.state='Failed' AND EXISTS (SELECT 1 FROM media_chunks c WHERE c.asset_id=a.id)) LIMIT 1",
        );
        if (inconsistent.isNotEmpty) {
          throw StateError('Media quota data requires recovery');
        }
        for (final statement in _migrationFromVersion2) {
          db.execute(statement);
        }
      }
      if (version <= 3) {
        final inconsistent = db.select(
          "SELECT 1 WHERE (SELECT COALESCE(SUM(byte_length),0) FROM media_assets WHERE state IN ('Importing','Ready')) + (SELECT COALESCE(SUM(length(bytes)),0) FROM media_thumbnails) > 1073741824 OR EXISTS (SELECT 1 FROM media_thumbnails t JOIN media_assets a ON a.id=t.asset_id WHERE a.state='Failed')",
        );
        if (inconsistent.isNotEmpty) {
          throw StateError('Media thumbnail quota data requires recovery');
        }
        for (final statement in _migrationFromVersion3) {
          db.execute(statement);
        }
        db.execute('UPDATE database_meta SET schema_version = 4 WHERE id = 1');
        db.execute('PRAGMA user_version = 4');
      }
      if (version <= 4) {
        _migrateEventCapacity(db);
        db.execute('UPDATE database_meta SET schema_version = 5 WHERE id = 1');
        db.execute('PRAGMA user_version = 5');
      }
    }
    if (version > 0 && version <= 5) {
      _migrateGuestReceipts(db);
    }
    if (version <= 6) {
      _migratePendingGuest(db);
    }
    if (version <= 7) {
      _migrateDrawIntents(db);
    }
    if (db.select('PRAGMA foreign_key_check').isNotEmpty) {
      throw StateError('Database has invalid foreign keys');
    }
    db.execute('COMMIT');
  } catch (_) {
    db.execute('ROLLBACK');
    rethrow;
  } finally {
    db.execute('PRAGMA legacy_alter_table = OFF');
    db.execute('PRAGMA foreign_keys = ON');
  }
}

void _migrateDrawIntents(Database db) {
  db.execute(
    'CREATE TABLE draw_intents (request_id TEXT PRIMARY KEY NOT NULL REFERENCES draws(request_id), expected_version INTEGER NOT NULL CHECK(expected_version >= 0))',
  );
  db.execute(
    "CREATE TRIGGER draw_intents_no_update BEFORE UPDATE ON draw_intents BEGIN SELECT RAISE(ABORT, 'draw intent is immutable'); END",
  );
  db.execute(
    "CREATE TRIGGER draw_intents_no_delete BEFORE DELETE ON draw_intents BEGIN SELECT RAISE(ABORT, 'draw intent is immutable'); END",
  );
  db.execute('UPDATE database_meta SET schema_version = 8 WHERE id = 1');
  db.execute('PRAGMA user_version = 8');
}

void _migratePendingGuest(Database db) {
  db.execute(
    'CREATE TABLE pending_guest_confirmation (id INTEGER PRIMARY KEY CHECK(id=1), registration_token TEXT NOT NULL UNIQUE REFERENCES guest_receipts(registration_token))',
  );
  db.execute('UPDATE database_meta SET schema_version = 7 WHERE id = 1');
  db.execute('PRAGMA user_version = 7');
}

void _migrateGuestReceipts(Database db) {
  db.execute(
    'CREATE TABLE guest_receipts (registration_token TEXT PRIMARY KEY NOT NULL, event_id TEXT NOT NULL REFERENCES events(id), original_name TEXT NOT NULL)',
  );
  db.execute(
    'INSERT INTO guest_receipts SELECT registration_token,event_id,name FROM guests',
  );
  db.execute(
    "CREATE TRIGGER guest_receipts_no_update BEFORE UPDATE ON guest_receipts BEGIN SELECT RAISE(ABORT, 'receipt is immutable'); END",
  );
  db.execute(
    "CREATE TRIGGER guest_receipts_no_delete BEFORE DELETE ON guest_receipts BEGIN SELECT RAISE(ABORT, 'receipt is immutable'); END",
  );
  db.execute(
    'CREATE TABLE guest_correction_receipts (request_id TEXT PRIMARY KEY NOT NULL, payload_hash TEXT NOT NULL)',
  );
  db.execute(
    "CREATE TRIGGER guest_correction_receipts_no_update BEFORE UPDATE ON guest_correction_receipts BEGIN SELECT RAISE(ABORT, 'receipt is immutable'); END",
  );
  db.execute(
    "CREATE TRIGGER guest_correction_receipts_no_delete BEFORE DELETE ON guest_correction_receipts BEGIN SELECT RAISE(ABORT, 'receipt is immutable'); END",
  );
  db.execute('UPDATE database_meta SET schema_version = 6 WHERE id = 1');
  db.execute('PRAGMA user_version = 6');
}

void _migrateEventCapacity(Database db) {
  if (db
      .select('SELECT 1 FROM events WHERE guest_capacity > 1000 LIMIT 1')
      .isNotEmpty) {
    throw StateError('Event capacity exceeds the supported limit');
  }
  final triggerSql = db
      .select(
        "SELECT sql FROM sqlite_master WHERE type='trigger' AND tbl_name='events'",
      )
      .map((row) => row['sql'] as String)
      .toList();
  final eventTable = _initialSchema.firstWhere(
    (s) => s.startsWith('CREATE TABLE events '),
  );
  db.execute(
    eventTable.replaceFirst('CREATE TABLE events ', 'CREATE TABLE events_new '),
  );
  db.execute('INSERT INTO events_new SELECT * FROM events');
  db.execute('DROP TABLE events');
  db.execute('ALTER TABLE events_new RENAME TO events');
  db.execute(
    'CREATE INDEX events_listing ON events(event_date, archived, lifecycle)',
  );
  for (final sql in triggerSql) {
    db.execute(sql);
  }
}

const _initialSchema = <String>[
  r'''CREATE TABLE database_meta (id INTEGER PRIMARY KEY CHECK(id = 1), schema_version INTEGER NOT NULL, cipher_profile_version INTEGER NOT NULL, format_id TEXT NOT NULL, app_created_version TEXT NOT NULL);''',
  r'''CREATE TABLE events (id TEXT NOT NULL PRIMARY KEY, name TEXT NOT NULL, organiser TEXT NOT NULL, description TEXT NOT NULL, event_date TEXT NOT NULL, start_time TEXT, zone_id TEXT NOT NULL, selected_offset INTEGER, country_code TEXT NOT NULL, city TEXT NOT NULL, guest_capacity INTEGER NOT NULL CHECK(guest_capacity BETWEEN 0 AND 1000), prize_count INTEGER NOT NULL CHECK(prize_count BETWEEN 1 AND 1000), lifecycle TEXT NOT NULL CHECK(lifecycle IN ('Open','Closed')), archived INTEGER NOT NULL DEFAULT 0 CHECK(archived IN (0,1)), locked_at INTEGER, version INTEGER NOT NULL CHECK(version >= 0), created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL);''',
  r'''CREATE INDEX events_listing ON events(event_date, archived, lifecycle);''',
  r'''CREATE TRIGGER event_lock_monotonic BEFORE UPDATE OF locked_at ON events WHEN OLD.locked_at IS NOT NULL AND NEW.locked_at IS NOT OLD.locked_at BEGIN SELECT RAISE(ABORT, 'event lock is permanent'); END;''',
  r'''CREATE TRIGGER event_locked_core BEFORE UPDATE OF id, name, organiser, description, event_date, start_time, zone_id, selected_offset, country_code, city, guest_capacity, prize_count ON events WHEN OLD.locked_at IS NOT NULL BEGIN SELECT RAISE(ABORT, 'event is locked'); END;''',
  r'''CREATE TRIGGER event_locked_delete BEFORE DELETE ON events WHEN OLD.locked_at IS NOT NULL BEGIN SELECT RAISE(ABORT, 'event is locked'); END;''',
  r'''CREATE TABLE ticket_ranges (event_id TEXT NOT NULL REFERENCES events(id), ordinal INTEGER NOT NULL CHECK(ordinal BETWEEN 0 AND 999), start_number INTEGER NOT NULL CHECK(start_number BETWEEN 1 AND 999999999), end_number INTEGER NOT NULL CHECK(end_number BETWEEN start_number AND 999999999), PRIMARY KEY(event_id,ordinal));''',
  r'''CREATE TABLE guests (id TEXT NOT NULL PRIMARY KEY, event_id TEXT NOT NULL REFERENCES events(id), name TEXT NOT NULL, registration_token TEXT NOT NULL UNIQUE, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL);''',
  r'''CREATE INDEX guests_event ON guests(event_id);''',
  r'''CREATE TABLE raffle_runs (id TEXT NOT NULL PRIMARY KEY, event_id TEXT NOT NULL UNIQUE REFERENCES events(id), eligible_count INTEGER NOT NULL CHECK(eligible_count BETWEEN 1 AND 100000), prize_count INTEGER NOT NULL CHECK(prize_count BETWEEN 1 AND 1000 AND prize_count <= eligible_count), draw_count INTEGER NOT NULL DEFAULT 0 CHECK(draw_count BETWEEN 0 AND prize_count), pending_draw_id TEXT, algorithm_version INTEGER NOT NULL, eligibility_hash TEXT NOT NULL, snapshot_json TEXT NOT NULL, version INTEGER NOT NULL CHECK(version >= 0), started_at INTEGER NOT NULL, FOREIGN KEY(pending_draw_id,id) REFERENCES draws(id,run_id) DEFERRABLE INITIALLY DEFERRED);''',
  r'''CREATE TABLE remaining_tickets (run_id TEXT NOT NULL REFERENCES raffle_runs(id), position INTEGER NOT NULL CHECK(position >= 0), ticket_number INTEGER NOT NULL CHECK(ticket_number BETWEEN 1 AND 999999999), PRIMARY KEY(run_id,position), UNIQUE(run_id,ticket_number));''',
  r'''CREATE TABLE draws (id TEXT NOT NULL PRIMARY KEY, run_id TEXT NOT NULL REFERENCES raffle_runs(id), ordinal INTEGER NOT NULL CHECK(ordinal >= 0), ticket_number INTEGER NOT NULL CHECK(ticket_number BETWEEN 1 AND 999999999), request_id TEXT NOT NULL UNIQUE, committed_at INTEGER NOT NULL, reveal_ack_at INTEGER, UNIQUE(id,run_id), UNIQUE(run_id,ordinal), UNIQUE(run_id,ticket_number));''',
  r'''CREATE TRIGGER draws_immutable BEFORE UPDATE OF id, run_id, ordinal, ticket_number, request_id, committed_at ON draws BEGIN SELECT RAISE(ABORT, 'draw is immutable'); END;''',
  r'''CREATE TRIGGER draws_no_delete BEFORE DELETE ON draws BEGIN SELECT RAISE(ABORT, 'draw is immutable'); END;''',
  r'''CREATE TABLE presentation_sessions (id TEXT NOT NULL PRIMARY KEY, run_id TEXT NOT NULL REFERENCES raffle_runs(id), mode TEXT NOT NULL, is_foreground INTEGER NOT NULL DEFAULT 0 CHECK(is_foreground IN (0,1)), recovery_required INTEGER NOT NULL CHECK(recovery_required IN (0,1)), updated_at INTEGER NOT NULL);''',
  r'''CREATE UNIQUE INDEX one_foreground_session ON presentation_sessions(is_foreground) WHERE is_foreground=1;''',
  r'''CREATE TABLE presentation_restore (session_id TEXT NOT NULL REFERENCES presentation_sessions(id), capability TEXT NOT NULL, original_value TEXT, applied_value TEXT, phase TEXT NOT NULL, ownership_token TEXT NOT NULL, result_code TEXT, PRIMARY KEY(session_id,capability));''',
  r'''CREATE TABLE media_assets (id TEXT NOT NULL PRIMARY KEY, hash TEXT, kind TEXT NOT NULL, byte_length INTEGER NOT NULL CHECK(byte_length >= 0), mime TEXT NOT NULL, width INTEGER, height INTEGER, duration_ms INTEGER, state TEXT NOT NULL CHECK(state IN ('Importing','Ready','Failed')), revision INTEGER NOT NULL DEFAULT 1 CHECK(revision > 0), created_at INTEGER NOT NULL);''',
  r'''CREATE TRIGGER media_quota_insert BEFORE INSERT ON media_assets WHEN NEW.state IN ('Importing','Ready') AND NEW.byte_length > 1073741824 - (SELECT COALESCE(SUM(byte_length),0) FROM media_assets WHERE state IN ('Importing','Ready')) BEGIN SELECT RAISE(ABORT, 'media quota exceeded'); END;''',
  r'''CREATE TRIGGER media_quota_update BEFORE UPDATE OF state, byte_length ON media_assets WHEN NEW.state IN ('Importing','Ready') AND NEW.byte_length > 1073741824 - (SELECT COALESCE(SUM(byte_length),0) FROM media_assets WHERE state IN ('Importing','Ready') AND id != OLD.id) BEGIN SELECT RAISE(ABORT, 'media quota exceeded'); END;''',
  r'''CREATE TRIGGER ready_asset_no_delete BEFORE DELETE ON media_assets WHEN OLD.state='Ready' BEGIN SELECT RAISE(ABORT, 'ready asset is retained'); END;''',
  r'''CREATE INDEX media_assets_hash ON media_assets(hash);''',
  r'''CREATE TABLE media_chunks (asset_id TEXT NOT NULL REFERENCES media_assets(id), chunk_index INTEGER NOT NULL CHECK(chunk_index >= 0), bytes BLOB NOT NULL CHECK(length(bytes) BETWEEN 1 AND 262144), PRIMARY KEY(asset_id,chunk_index));''',
  r'''CREATE TABLE media_thumbnails (asset_id TEXT NOT NULL REFERENCES media_assets(id), variant TEXT NOT NULL, bytes BLOB NOT NULL CHECK(length(bytes) BETWEEN 1 AND 262144), PRIMARY KEY(asset_id,variant));''',
  r'''CREATE TRIGGER media_chunk_reservation_insert BEFORE INSERT ON media_chunks WHEN (SELECT state FROM media_assets WHERE id=NEW.asset_id)!='Importing' OR length(NEW.bytes) > (SELECT byte_length FROM media_assets WHERE id=NEW.asset_id) - (SELECT COALESCE(SUM(length(bytes)),0) FROM media_chunks WHERE asset_id=NEW.asset_id AND chunk_index!=NEW.chunk_index) BEGIN SELECT RAISE(ABORT, 'media reservation exceeded'); END;''',
  r'''CREATE TRIGGER media_chunk_reservation_update BEFORE UPDATE ON media_chunks WHEN (SELECT state FROM media_assets WHERE id=NEW.asset_id)!='Importing' OR length(NEW.bytes) > (SELECT byte_length FROM media_assets WHERE id=NEW.asset_id) - (SELECT COALESCE(SUM(length(bytes)),0) FROM media_chunks WHERE asset_id=NEW.asset_id AND NOT (asset_id=OLD.asset_id AND chunk_index=OLD.chunk_index)) BEGIN SELECT RAISE(ABORT, 'media reservation exceeded'); END;''',
  r'''CREATE TRIGGER media_reservation_not_below_chunks BEFORE UPDATE OF byte_length ON media_assets WHEN NEW.byte_length < (SELECT COALESCE(SUM(length(bytes)),0) FROM media_chunks WHERE asset_id=OLD.id) BEGIN SELECT RAISE(ABORT, 'media reservation below stored bytes'); END;''',
  r'''CREATE TRIGGER failed_asset_has_no_chunks BEFORE UPDATE OF state ON media_assets WHEN NEW.state='Failed' AND EXISTS (SELECT 1 FROM media_chunks WHERE asset_id=OLD.id) BEGIN SELECT RAISE(ABORT, 'remove staged chunks first'); END;''',
  r'''CREATE TRIGGER media_chunks_ready_insert BEFORE INSERT ON media_chunks WHEN (SELECT state FROM media_assets WHERE id=NEW.asset_id)='Ready' BEGIN SELECT RAISE(ABORT, 'ready asset is immutable'); END;''',
  r'''CREATE TRIGGER media_chunks_ready_update BEFORE UPDATE ON media_chunks WHEN (SELECT state FROM media_assets WHERE id=OLD.asset_id)='Ready' OR (SELECT state FROM media_assets WHERE id=NEW.asset_id)='Ready' BEGIN SELECT RAISE(ABORT, 'ready asset is immutable'); END;''',
  r'''CREATE TRIGGER media_chunks_ready_delete BEFORE DELETE ON media_chunks WHEN (SELECT state FROM media_assets WHERE id=OLD.asset_id)='Ready' BEGIN SELECT RAISE(ABORT, 'ready asset is immutable'); END;''',
  r'''CREATE TRIGGER media_thumbnails_ready_insert BEFORE INSERT ON media_thumbnails WHEN (SELECT state FROM media_assets WHERE id=NEW.asset_id)='Ready' BEGIN SELECT RAISE(ABORT, 'ready asset is immutable'); END;''',
  r'''CREATE TRIGGER media_thumbnails_ready_update BEFORE UPDATE ON media_thumbnails WHEN (SELECT state FROM media_assets WHERE id=OLD.asset_id)='Ready' OR (SELECT state FROM media_assets WHERE id=NEW.asset_id)='Ready' BEGIN SELECT RAISE(ABORT, 'ready asset is immutable'); END;''',
  r'''CREATE TRIGGER media_thumbnails_ready_delete BEFORE DELETE ON media_thumbnails WHEN (SELECT state FROM media_assets WHERE id=OLD.asset_id)='Ready' BEGIN SELECT RAISE(ABORT, 'ready asset is immutable'); END;''',
  r'''CREATE TRIGGER ready_asset_immutable BEFORE UPDATE OF id, hash, kind, byte_length, mime, width, height, duration_ms, state, revision ON media_assets WHEN OLD.state='Ready' BEGIN SELECT RAISE(ABORT, 'ready asset is immutable'); END;''',
  r'''CREATE TABLE media_assignments (owner_type TEXT NOT NULL, owner_id TEXT NOT NULL, role TEXT NOT NULL, position INTEGER NOT NULL CHECK(position >= 0), asset_id TEXT REFERENCES media_assets(id), bundled_asset_key TEXT, dwell_ms INTEGER, CHECK((asset_id IS NULL) != (bundled_asset_key IS NULL)), PRIMARY KEY(owner_type,owner_id,role,position));''',
  r'''CREATE INDEX media_assignments_asset ON media_assignments(asset_id);''',
  r'''CREATE TABLE settings (scope TEXT NOT NULL, scope_id TEXT NOT NULL, version INTEGER NOT NULL CHECK(version >= 0), validated_json TEXT NOT NULL, PRIMARY KEY(scope,scope_id));''',
  r'''CREATE TABLE audit_entries (sequence INTEGER PRIMARY KEY, event_id TEXT REFERENCES events(id), action TEXT NOT NULL, actor_mode TEXT NOT NULL, utc_ms INTEGER NOT NULL, payload_json TEXT NOT NULL);''',
  r'''CREATE TRIGGER audit_no_update BEFORE UPDATE ON audit_entries BEGIN SELECT RAISE(ABORT, 'audit is append only'); END;''',
  r'''CREATE TRIGGER audit_no_delete BEFORE DELETE ON audit_entries BEGIN SELECT RAISE(ABORT, 'audit is append only'); END;''',
  r'''CREATE TRIGGER ranges_locked_insert BEFORE INSERT ON ticket_ranges WHEN (SELECT locked_at FROM events WHERE id=NEW.event_id) IS NOT NULL BEGIN SELECT RAISE(ABORT, 'event is locked'); END;''',
  r'''CREATE TRIGGER ranges_locked_update BEFORE UPDATE ON ticket_ranges WHEN (SELECT locked_at FROM events WHERE id=OLD.event_id) IS NOT NULL OR (SELECT locked_at FROM events WHERE id=NEW.event_id) IS NOT NULL BEGIN SELECT RAISE(ABORT, 'event is locked'); END;''',
  r'''CREATE TRIGGER ranges_locked_delete BEFORE DELETE ON ticket_ranges WHEN (SELECT locked_at FROM events WHERE id=OLD.event_id) IS NOT NULL BEGIN SELECT RAISE(ABORT, 'event is locked'); END;''',
  r'''CREATE TRIGGER guests_locked_insert BEFORE INSERT ON guests WHEN (SELECT locked_at FROM events WHERE id=NEW.event_id) IS NOT NULL BEGIN SELECT RAISE(ABORT, 'event is locked'); END;''',
  r'''CREATE TRIGGER guests_locked_update BEFORE UPDATE ON guests WHEN (SELECT locked_at FROM events WHERE id=OLD.event_id) IS NOT NULL OR (SELECT locked_at FROM events WHERE id=NEW.event_id) IS NOT NULL BEGIN SELECT RAISE(ABORT, 'event is locked'); END;''',
  r'''CREATE TRIGGER guests_locked_delete BEFORE DELETE ON guests WHEN (SELECT locked_at FROM events WHERE id=OLD.event_id) IS NOT NULL BEGIN SELECT RAISE(ABORT, 'event is locked'); END;''',
  r'''CREATE TRIGGER assignments_ready_insert BEFORE INSERT ON media_assignments WHEN NEW.asset_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM media_assets WHERE id=NEW.asset_id AND state='Ready') BEGIN SELECT RAISE(ABORT, 'asset not ready'); END;''',
  r'''CREATE TRIGGER assignments_ready_update BEFORE UPDATE ON media_assignments WHEN NEW.asset_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM media_assets WHERE id=NEW.asset_id AND state='Ready') BEGIN SELECT RAISE(ABORT, 'asset not ready'); END;''',
  r'''CREATE TRIGGER assignments_locked_insert BEFORE INSERT ON media_assignments WHEN NEW.owner_type='event' AND (SELECT locked_at FROM events WHERE id=NEW.owner_id) IS NOT NULL BEGIN SELECT RAISE(ABORT, 'event is locked'); END;''',
  r'''CREATE TRIGGER assignments_locked_update BEFORE UPDATE ON media_assignments WHEN (OLD.owner_type='event' AND (SELECT locked_at FROM events WHERE id=OLD.owner_id) IS NOT NULL) OR (NEW.owner_type='event' AND (SELECT locked_at FROM events WHERE id=NEW.owner_id) IS NOT NULL) BEGIN SELECT RAISE(ABORT, 'event is locked'); END;''',
  r'''CREATE TRIGGER assignments_locked_delete BEFORE DELETE ON media_assignments WHEN OLD.owner_type='event' AND (SELECT locked_at FROM events WHERE id=OLD.owner_id) IS NOT NULL BEGIN SELECT RAISE(ABORT, 'event is locked'); END;''',
  r'''CREATE TRIGGER settings_locked_insert BEFORE INSERT ON settings WHEN NEW.scope='event' AND (SELECT locked_at FROM events WHERE id=NEW.scope_id) IS NOT NULL BEGIN SELECT RAISE(ABORT, 'event is locked'); END;''',
  r'''CREATE TRIGGER settings_locked_update BEFORE UPDATE ON settings WHEN (OLD.scope='event' AND (SELECT locked_at FROM events WHERE id=OLD.scope_id) IS NOT NULL) OR (NEW.scope='event' AND (SELECT locked_at FROM events WHERE id=NEW.scope_id) IS NOT NULL) BEGIN SELECT RAISE(ABORT, 'event is locked'); END;''',
  r'''CREATE TRIGGER settings_locked_delete BEFORE DELETE ON settings WHEN OLD.scope='event' AND (SELECT locked_at FROM events WHERE id=OLD.scope_id) IS NOT NULL BEGIN SELECT RAISE(ABORT, 'event is locked'); END;''',
  r'''CREATE TRIGGER assigned_asset_stays_ready BEFORE UPDATE OF state ON media_assets WHEN NEW.state!='Ready' AND EXISTS (SELECT 1 FROM media_assignments WHERE asset_id=OLD.id) BEGIN SELECT RAISE(ABORT, 'asset is assigned'); END;''',
  r'''CREATE TRIGGER run_no_delete BEFORE DELETE ON raffle_runs BEGIN SELECT RAISE(ABORT, 'run is retained'); END;''',
  r'''CREATE TRIGGER reveal_ack_monotonic BEFORE UPDATE OF reveal_ack_at ON draws WHEN OLD.reveal_ack_at IS NOT NULL AND NEW.reveal_ack_at IS NOT OLD.reveal_ack_at BEGIN SELECT RAISE(ABORT, 'reveal acknowledgement is permanent'); END;''',
  r'''CREATE TRIGGER run_snapshot_immutable BEFORE UPDATE OF id, event_id, eligible_count, prize_count, algorithm_version, eligibility_hash, snapshot_json, started_at ON raffle_runs BEGIN SELECT RAISE(ABORT, 'run snapshot is immutable'); END;''',
];

const _migrationFromVersion1 = <String>[
  'DROP TRIGGER run_snapshot_immutable',
  r'''CREATE TRIGGER run_snapshot_immutable BEFORE UPDATE OF id, event_id, eligible_count, prize_count, algorithm_version, eligibility_hash, snapshot_json, started_at ON raffle_runs BEGIN SELECT RAISE(ABORT, 'run snapshot is immutable'); END;''',
  r'''CREATE TRIGGER run_no_delete BEFORE DELETE ON raffle_runs BEGIN SELECT RAISE(ABORT, 'run is retained'); END;''',
  r'''CREATE TRIGGER reveal_ack_monotonic BEFORE UPDATE OF reveal_ack_at ON draws WHEN OLD.reveal_ack_at IS NOT NULL AND NEW.reveal_ack_at IS NOT OLD.reveal_ack_at BEGIN SELECT RAISE(ABORT, 'reveal acknowledgement is permanent'); END;''',
];

const _migrationFromVersion2 = <String>[
  r'''CREATE TRIGGER media_chunk_reservation_insert BEFORE INSERT ON media_chunks WHEN (SELECT state FROM media_assets WHERE id=NEW.asset_id)!='Importing' OR length(NEW.bytes) > (SELECT byte_length FROM media_assets WHERE id=NEW.asset_id) - (SELECT COALESCE(SUM(length(bytes)),0) FROM media_chunks WHERE asset_id=NEW.asset_id AND chunk_index!=NEW.chunk_index) BEGIN SELECT RAISE(ABORT, 'media reservation exceeded'); END;''',
  r'''CREATE TRIGGER media_chunk_reservation_update BEFORE UPDATE ON media_chunks WHEN (SELECT state FROM media_assets WHERE id=NEW.asset_id)!='Importing' OR length(NEW.bytes) > (SELECT byte_length FROM media_assets WHERE id=NEW.asset_id) - (SELECT COALESCE(SUM(length(bytes)),0) FROM media_chunks WHERE asset_id=NEW.asset_id AND NOT (asset_id=OLD.asset_id AND chunk_index=OLD.chunk_index)) BEGIN SELECT RAISE(ABORT, 'media reservation exceeded'); END;''',
  r'''CREATE TRIGGER media_reservation_not_below_chunks BEFORE UPDATE OF byte_length ON media_assets WHEN NEW.byte_length < (SELECT COALESCE(SUM(length(bytes)),0) FROM media_chunks WHERE asset_id=OLD.id) BEGIN SELECT RAISE(ABORT, 'media reservation below stored bytes'); END;''',
  r'''CREATE TRIGGER failed_asset_has_no_chunks BEFORE UPDATE OF state ON media_assets WHEN NEW.state='Failed' AND EXISTS (SELECT 1 FROM media_chunks WHERE asset_id=OLD.id) BEGIN SELECT RAISE(ABORT, 'remove staged chunks first'); END;''',
];

// Thumbnail payloads are additional to the reserved original-media length.
const _migrationFromVersion3 = <String>[
  'DROP TRIGGER media_quota_insert',
  'DROP TRIGGER media_quota_update',
  r'''CREATE TRIGGER media_quota_insert BEFORE INSERT ON media_assets WHEN NEW.state IN ('Importing','Ready') AND NEW.byte_length > 1073741824 - (SELECT COALESCE(SUM(byte_length),0) FROM media_assets WHERE state IN ('Importing','Ready')) - (SELECT COALESCE(SUM(length(bytes)),0) FROM media_thumbnails) BEGIN SELECT RAISE(ABORT, 'media quota exceeded'); END;''',
  r'''CREATE TRIGGER media_quota_update BEFORE UPDATE OF state, byte_length ON media_assets WHEN NEW.state IN ('Importing','Ready') AND NEW.byte_length > 1073741824 - (SELECT COALESCE(SUM(byte_length),0) FROM media_assets WHERE state IN ('Importing','Ready') AND id != OLD.id) - (SELECT COALESCE(SUM(length(bytes)),0) FROM media_thumbnails) BEGIN SELECT RAISE(ABORT, 'media quota exceeded'); END;''',
  r'''CREATE TRIGGER thumbnail_quota_insert BEFORE INSERT ON media_thumbnails WHEN (SELECT state FROM media_assets WHERE id=NEW.asset_id)!='Importing' OR length(NEW.bytes) > 1073741824 - (SELECT COALESCE(SUM(byte_length),0) FROM media_assets WHERE state IN ('Importing','Ready')) - (SELECT COALESCE(SUM(length(bytes)),0) FROM media_thumbnails WHERE NOT (asset_id=NEW.asset_id AND variant=NEW.variant)) BEGIN SELECT RAISE(ABORT, 'thumbnail quota exceeded'); END;''',
  r'''CREATE TRIGGER thumbnail_quota_update BEFORE UPDATE ON media_thumbnails WHEN (SELECT state FROM media_assets WHERE id=NEW.asset_id)!='Importing' OR length(NEW.bytes) > 1073741824 - (SELECT COALESCE(SUM(byte_length),0) FROM media_assets WHERE state IN ('Importing','Ready')) - (SELECT COALESCE(SUM(length(bytes)),0) FROM media_thumbnails WHERE NOT (asset_id=OLD.asset_id AND variant=OLD.variant)) BEGIN SELECT RAISE(ABORT, 'thumbnail quota exceeded'); END;''',
  r'''CREATE TRIGGER failed_asset_has_no_thumbnails BEFORE UPDATE OF state ON media_assets WHEN NEW.state='Failed' AND EXISTS (SELECT 1 FROM media_thumbnails WHERE asset_id=OLD.id) BEGIN SELECT RAISE(ABORT, 'remove staged thumbnails first'); END;''',
];
