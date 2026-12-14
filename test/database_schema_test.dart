import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/schema.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Database db;
  setUp(() {
    db = sqlite3.openInMemory();
  });
  tearDown(() {
    db.close();
  });

  test('initial migration is idempotent and records the profile', () {
    migrateDatabase(db);
    migrateDatabase(db);
    expect(db.select('PRAGMA user_version').single.values.single, 8);
    expect(
      db.select('SELECT format_id FROM database_meta').single['format_id'],
      'ruffle-v1',
    );
    expect(db.select('PRAGMA foreign_key_check'), isEmpty);
  });

  test('unknown and newer databases are not modified', () {
    db.execute('CREATE TABLE unknown (id INTEGER)');
    expect(() => migrateDatabase(db), throwsStateError);
    expect(
      db.select("SELECT name FROM sqlite_master WHERE name='database_meta'"),
      isEmpty,
    );
    db.execute('DROP TABLE unknown');
    db.execute('PRAGMA user_version = 9');
    expect(() => migrateDatabase(db), throwsStateError);
    expect(db.select('PRAGMA user_version').single.values.single, 9);
  });

  test(
    'locked event keeps core and guests frozen while lifecycle can change',
    () {
      migrateDatabase(db);
      db.execute(
        "INSERT INTO events VALUES ('e','name','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',10,1,'Open',0,NULL,0,1,1)",
      );
      db.execute("INSERT INTO guests VALUES ('g','e','guest','token',1,1)");
      db.execute("UPDATE events SET locked_at=1 WHERE id='e'");
      expect(
        () => db.execute("UPDATE events SET name='changed' WHERE id='e'"),
        throwsA(isA<SqliteException>()),
      );
      expect(
        () => db.execute("UPDATE events SET locked_at=NULL WHERE id='e'"),
        throwsA(isA<SqliteException>()),
      );
      expect(
        () => db.execute("DELETE FROM guests WHERE id='g'"),
        throwsA(isA<SqliteException>()),
      );
      db.execute(
        "UPDATE events SET lifecycle='Closed', archived=1 WHERE id='e'",
      );
      expect(
        db
            .select("SELECT archived FROM events WHERE id='e'")
            .single['archived'],
        1,
      );
    },
  );

  test('failed initial migration rolls back all schema changes', () {
    db.execute('PRAGMA max_page_count = 1');
    expect(() => migrateDatabase(db), throwsA(anything));
    expect(db.select('PRAGMA user_version').single.values.single, 0);
    expect(
      db.select(
        "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'",
      ),
      isEmpty,
    );
  });

  test('pending draw must belong to its own run', () {
    migrateDatabase(db);
    for (final id in ['a', 'b']) {
      db.execute(
        "INSERT INTO events VALUES (?, 'name','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',10,1,'Open',0,NULL,0,1,1)",
        [id],
      );
      db.execute(
        "INSERT INTO raffle_runs VALUES (?, ?, 1, 1, 0, NULL, 1, 'hash', '{}', 0, 1)",
        ['r$id', id],
      );
    }
    db.execute("INSERT INTO draws VALUES ('d','ra',0,1,'request',1,NULL)");
    expect(
      () => db.execute(
        "UPDATE raffle_runs SET pending_draw_id='d' WHERE id='rb'",
      ),
      throwsA(isA<SqliteException>()),
    );
    db.execute("UPDATE raffle_runs SET pending_draw_id='d' WHERE id='ra'");
  });

  test('replacement cannot bypass locked events or append-only audit', () {
    migrateDatabase(db);
    const event =
        "INSERT INTO events VALUES ('e','name','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',10,1,'Open',0,1,0,1,1)";
    db.execute(event);
    expect(
      () => db.execute(
        event.replaceFirst('INSERT INTO', 'INSERT OR REPLACE INTO'),
      ),
      throwsA(isA<SqliteException>()),
    );
    expect(
      db
          .select("SELECT locked_at FROM events WHERE id='e'")
          .single['locked_at'],
      1,
    );
    db.execute(
      "INSERT INTO audit_entries VALUES (1,'e','original','admin',1,'{}')",
    );
    expect(
      () => db.execute(
        "INSERT OR REPLACE INTO audit_entries VALUES (1,'e','changed','admin',2,'{}')",
      ),
      throwsA(isA<SqliteException>()),
    );
    expect(
      db.select('SELECT action FROM audit_entries').single['action'],
      'original',
    );
  });

  test('run identity and reveal acknowledgement are immutable', () {
    migrateDatabase(db);
    db.execute(
      "INSERT INTO events VALUES ('e','name','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',10,1,'Open',0,NULL,0,1,1)",
    );
    db.execute(
      "INSERT INTO raffle_runs VALUES ('r','e',1,1,0,NULL,1,'hash','{}',0,1)",
    );
    expect(
      () => db.execute("UPDATE raffle_runs SET id='other' WHERE id='r'"),
      throwsA(isA<SqliteException>()),
    );
    expect(
      () => db.execute("DELETE FROM raffle_runs WHERE id='r'"),
      throwsA(isA<SqliteException>()),
    );
    db.execute("INSERT INTO draws VALUES ('d','r',0,1,'req',1,NULL)");
    db.execute("UPDATE draws SET reveal_ack_at=2 WHERE id='d'");
    expect(
      () => db.execute("UPDATE draws SET reveal_ack_at=NULL WHERE id='d'"),
      throwsA(isA<SqliteException>()),
    );
  });

  test(
    'version 1 databases migrate transactionally to the hardened schema',
    () {
      migrateDatabase(db);
      db.execute('DROP TRIGGER media_chunk_reservation_insert');
      db.execute('DROP TRIGGER media_chunk_reservation_update');
      db.execute('DROP TRIGGER media_reservation_not_below_chunks');
      db.execute('DROP TRIGGER failed_asset_has_no_chunks');
      db.execute('DROP TRIGGER run_no_delete');
      db.execute('DROP TRIGGER reveal_ack_monotonic');
      db.execute('DROP TRIGGER run_snapshot_immutable');
      db.execute(
        "CREATE TRIGGER run_snapshot_immutable BEFORE UPDATE OF event_id, eligible_count, prize_count, algorithm_version, eligibility_hash, snapshot_json, started_at ON raffle_runs BEGIN SELECT RAISE(ABORT, 'run snapshot is immutable'); END",
      );
      db.execute('DROP TRIGGER thumbnail_quota_insert');
      db.execute('DROP TRIGGER thumbnail_quota_update');
      db.execute('DROP TRIGGER failed_asset_has_no_thumbnails');
      db.execute('DROP TABLE IF EXISTS draw_intents');
      db.execute('DROP TABLE pending_guest_confirmation');
      db.execute('DROP TABLE guest_receipts');
      db.execute('DROP TABLE guest_correction_receipts');
      db.execute('UPDATE database_meta SET schema_version=1');
      db.execute('PRAGMA user_version=1');
      db.execute(
        "INSERT INTO events VALUES ('e','name','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',10,1,'Open',0,NULL,0,1,1)",
      );
      db.execute(
        "INSERT INTO raffle_runs VALUES ('r','e',1,1,0,NULL,1,'hash','{}',0,1)",
      );
      migrateDatabase(db);
      expect(db.select('PRAGMA user_version').single.values.single, 8);
      expect(
        db
            .select('SELECT schema_version FROM database_meta')
            .single['schema_version'],
        8,
      );
      expect(
        () => db.execute("UPDATE raffle_runs SET id='changed' WHERE id='r'"),
        throwsA(isA<SqliteException>()),
      );
      expect(
        () => db.execute("DELETE FROM raffle_runs WHERE id='r'"),
        throwsA(isA<SqliteException>()),
      );
      expect(db.select("SELECT id FROM raffle_runs").single['id'], 'r');
    },
  );

  test('failed version 1 upgrade restores the original schema and version', () {
    migrateDatabase(db);
    db.execute('DROP TRIGGER reveal_ack_monotonic');
    db.execute('DROP TRIGGER run_snapshot_immutable');
    db.execute(
      "CREATE TRIGGER run_snapshot_immutable BEFORE UPDATE OF event_id ON raffle_runs BEGIN SELECT RAISE(ABORT, 'old trigger'); END",
    );
    db.execute('UPDATE database_meta SET schema_version=1');
    db.execute('PRAGMA user_version=1');
    // The existing trigger deliberately conflicts after the migration has
    // replaced run_snapshot_immutable, forcing the transaction to roll back.
    expect(() => migrateDatabase(db), throwsA(isA<SqliteException>()));
    expect(db.select('PRAGMA user_version').single.values.single, 1);
    expect(
      db
          .select('SELECT schema_version FROM database_meta')
          .single['schema_version'],
      1,
    );
    expect(
      db
          .select(
            "SELECT sql FROM sqlite_master WHERE type='trigger' AND name='run_snapshot_immutable'",
          )
          .single['sql'],
      contains('old trigger'),
    );
    expect(
      db.select(
        "SELECT name FROM sqlite_master WHERE name='reveal_ack_monotonic'",
      ),
      isEmpty,
    );
  });

  test('version 2 upgrade rejects oversized chunks without changing data', () {
    migrateDatabase(db);
    db.execute('DROP TRIGGER media_chunk_reservation_insert');
    db.execute('DROP TRIGGER media_chunk_reservation_update');
    db.execute('DROP TRIGGER media_reservation_not_below_chunks');
    db.execute('DROP TRIGGER failed_asset_has_no_chunks');
    db.execute('DROP TRIGGER thumbnail_quota_insert');
    db.execute('DROP TRIGGER thumbnail_quota_update');
    db.execute('DROP TRIGGER failed_asset_has_no_thumbnails');
    db.execute('UPDATE database_meta SET schema_version=2');
    db.execute('PRAGMA user_version=2');
    db.execute(
      "INSERT INTO media_assets(id,kind,byte_length,mime,state,created_at) VALUES('a','image',1,'image/png','Importing',1)",
    );
    db.execute("INSERT INTO media_chunks VALUES('a',0,X'0102')");
    expect(() => migrateDatabase(db), throwsStateError);
    expect(db.select('PRAGMA user_version').single.values.single, 2);
    expect(
      db.select('SELECT length(bytes) AS n FROM media_chunks').single['n'],
      2,
    );
    expect(
      db.select(
        "SELECT name FROM sqlite_master WHERE name='media_chunk_reservation_insert'",
      ),
      isEmpty,
    );
  });

  test('thumbnail bytes share quota and cannot survive failed staging', () {
    migrateDatabase(db);
    db.execute(
      "INSERT INTO media_assets(id,kind,byte_length,mime,state,created_at) VALUES('a','image',1073741823,'image/png','Importing',1)",
    );
    db.execute("INSERT INTO media_thumbnails VALUES('a','small',X'01')");
    expect(
      () =>
          db.execute("INSERT INTO media_thumbnails VALUES('a','large',X'02')"),
      throwsA(isA<SqliteException>()),
    );
    expect(
      () => db.execute(
        "UPDATE media_thumbnails SET bytes=X'0102' WHERE asset_id='a'",
      ),
      throwsA(isA<SqliteException>()),
    );
    expect(
      () => db.execute(
        "INSERT OR REPLACE INTO media_thumbnails VALUES('a','small',X'0102')",
      ),
      throwsA(isA<SqliteException>()),
    );
    expect(
      () => db.execute("UPDATE media_assets SET state='Failed' WHERE id='a'"),
      throwsA(isA<SqliteException>()),
    );
    db.execute("DELETE FROM media_thumbnails WHERE asset_id='a'");
    db.execute("UPDATE media_assets SET state='Failed' WHERE id='a'");
    expect(
      () =>
          db.execute("INSERT INTO media_thumbnails VALUES('a','small',X'01')"),
      throwsA(isA<SqliteException>()),
    );
  });

  test('version 3 thumbnail inconsistency rolls back without data loss', () {
    migrateDatabase(db);
    db.execute('DROP TRIGGER thumbnail_quota_insert');
    db.execute('DROP TRIGGER thumbnail_quota_update');
    db.execute('DROP TRIGGER failed_asset_has_no_thumbnails');
    db.execute(
      "INSERT INTO media_assets(id,kind,byte_length,mime,state,created_at) VALUES('a','image',0,'image/png','Failed',1)",
    );
    db.execute("INSERT INTO media_thumbnails VALUES('a','small',X'01')");
    db.execute('UPDATE database_meta SET schema_version=3');
    db.execute('PRAGMA user_version=3');
    expect(() => migrateDatabase(db), throwsStateError);
    expect(db.select('PRAGMA user_version').single.values.single, 3);
    expect(
      db.select('SELECT length(bytes) AS n FROM media_thumbnails').single['n'],
      1,
    );
  });
  test('version 7 draw data is preserved and new intents are immutable', () {
    migrateDatabase(db);
    db.execute('DROP TABLE draw_intents');
    db.execute('UPDATE database_meta SET schema_version=7');
    db.execute('PRAGMA user_version=7');
    db.execute(
      "INSERT INTO events VALUES ('e','name','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',0,1,'Open',0,NULL,0,1,1)",
    );
    db.execute(
      "INSERT INTO raffle_runs VALUES ('r','e',1,1,0,NULL,1,'hash','{}',0,1)",
    );
    db.execute("INSERT INTO draws VALUES ('d','r',0,1,'req',1,NULL)");
    migrateDatabase(db);
    expect(db.select('PRAGMA user_version').single.values.single, 8);
    expect(
      db.select('SELECT request_id FROM draws').single['request_id'],
      'req',
    );
    expect(db.select('SELECT * FROM draw_intents'), isEmpty);
    db.execute("INSERT INTO draw_intents VALUES ('req',0)");
    expect(
      () => db.execute(
        "UPDATE draw_intents SET expected_version=1 WHERE request_id='req'",
      ),
      throwsA(isA<SqliteException>()),
    );
    expect(
      () => db.execute("DELETE FROM draw_intents WHERE request_id='req'"),
      throwsA(isA<SqliteException>()),
    );
  });

  test('version 7 draw migration rolls back on a schema conflict', () {
    migrateDatabase(db);
    db.execute('UPDATE database_meta SET schema_version=7');
    db.execute('PRAGMA user_version=7');
    expect(() => migrateDatabase(db), throwsA(isA<SqliteException>()));
    expect(db.select('PRAGMA user_version').single.values.single, 7);
    expect(
      db
          .select('SELECT schema_version FROM database_meta')
          .single['schema_version'],
      7,
    );
  });
}
