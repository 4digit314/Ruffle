import 'dart:convert';

import 'presentation_options.dart';
import '../../media/application/bundled_media.dart';

import 'package:crypto/crypto.dart';

import '../../../data/database/storage.dart';
import '../../../data/database/drift_connection.dart';
import '../../events/domain/event_time.dart';
import '../../events/domain/ticket_ranges.dart';

enum StartFailure {
  missing,
  closed,
  archived,
  locked,
  stale,
  dateIneligible,
  invalidConfiguration,
  requestConflict,
  complete,
  corrupt,
}

final class StartException implements Exception {
  const StartException(this.failure);
  final StartFailure failure;
}

final class StartedRun {
  const StartedRun(this.id, {required this.resumed});
  final String id;
  final bool resumed;
}

/// First-play writes and retries share the database's serialized transaction.
/// The request UUID is also the run ID, so a replay cannot create another run.
final class RaffleStartService {
  RaffleStartService(this._database, {required this.now, EventTimeZones? zones})
    : _zones = zones ?? EventTimeZones();
  final EncryptedDatabase _database;
  final DateTime Function() now;
  final EventTimeZones _zones;

  Future<StartedRun> start(
    String eventId,
    int expectedVersion,
    String requestId, {
    bool requireAndroidPlayback = false,
  }) {
    if (!RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    ).hasMatch(requestId)) {
      throw ArgumentError.value(
        requestId,
        'requestId',
        'Expected a version 4 UUID',
      );
    }
    return _database.write((tx) async {
      final reused = await tx.select(
        'SELECT event_id,snapshot_json FROM raffle_runs WHERE id=?',
        [requestId],
      );
      if (reused.isNotEmpty) {
        if (reused.single['event_id'] != eventId) {
          throw const StartException(StartFailure.requestConflict);
        }
        late final Map<String, dynamic> receipt;
        try {
          receipt = jsonDecode(
            reused.single['snapshot_json'] as String,
          ) as Map<String, dynamic>;
          if (receipt['initialEventVersion'] is! int) {
            throw const FormatException('Invalid initial event version');
          }
        } catch (_) {
          throw const StartException(StartFailure.corrupt);
        }
        if (receipt['initialEventVersion'] != expectedVersion) {
          throw const StartException(StartFailure.requestConflict);
        }
      }
      final events = await tx.select('SELECT * FROM events WHERE id=?', [
        eventId,
      ]);
      if (events.isEmpty) throw const StartException(StartFailure.missing);
      final event = events.single;
      if (event['lifecycle'] != 'Open') {
        throw const StartException(StartFailure.closed);
      }
      if (event['archived'] != 0) {
        throw const StartException(StartFailure.archived);
      }
      final existing = await tx.select(
        'SELECT id,eligible_count,prize_count,draw_count,pending_draw_id,snapshot_json,eligibility_hash FROM raffle_runs WHERE event_id=?',
        [eventId],
      );
      if (existing.isNotEmpty) {
        final run = existing.single;
        if (event['locked_at'] == null) {
          throw const StartException(StartFailure.corrupt);
        }
        // The permanent event ranges and frozen snapshot must still describe
        // the same eligibility set before an existing run is returned.
        try {
          final snapshot = jsonDecode(
            run['snapshot_json'] as String,
          ) as Map<String, dynamic>;
          final frozen = snapshot['ranges'] as List<dynamic>;
          final eligibility = TicketRanges.fromRanges([
            for (final item in frozen)
              TicketRange((item as List<dynamic>)[0] as int, item[1] as int),
          ]);
          final canonical = [
            for (final range in eligibility.ranges) [range.start, range.end],
          ];
          final current = await tx.select(
            'SELECT start_number,end_number FROM ticket_ranges WHERE event_id=? ORDER BY ordinal',
            [eventId],
          );
          final media = await tx.select(
            "SELECT role,position,asset_id,bundled_asset_key,dwell_ms FROM media_assignments WHERE owner_type='event' AND owner_id=? ORDER BY role,position",
            [eventId],
          );
          if (snapshot['schemaVersion'] != 1 ||
              snapshot['settings'] is! Map<String, dynamic> ||
              jsonEncode(snapshot['media']) != jsonEncode(media) ||
              snapshot['prizeCount'] != run['prize_count'] ||
              eligibility.count != run['eligible_count'] ||
              jsonEncode(canonical) != jsonEncode(frozen) ||
              jsonEncode(canonical) !=
                  jsonEncode([
                    for (final row in current)
                      [row['start_number'], row['end_number']],
                  ]) ||
              sha256.convert(utf8.encode(jsonEncode(canonical))).toString() !=
                  run['eligibility_hash']) {
            throw const FormatException('Eligibility snapshot mismatch');
          }
        } catch (_) {
          throw const StartException(StartFailure.corrupt);
        }
        if (requireAndroidPlayback) await _checkAndroidMedia(tx, eventId);
        // Probe the indexed ticket sets once per disjoint range, instead of
        // comparing every ticket against up to 1000 ranges. Together with the
        // count and uniqueness checks below this proves set membership.
        final matching = (await tx.select(
          'SELECT COALESCE(SUM((SELECT COUNT(*) FROM remaining_tickets t WHERE t.run_id=? AND t.ticket_number BETWEEN r.start_number AND r.end_number) + (SELECT COUNT(*) FROM draws d WHERE d.run_id=? AND d.ticket_number BETWEEN r.start_number AND r.end_number)),0) AS n FROM ticket_ranges r WHERE r.event_id=?',
          [run['id'], run['id'], eventId],
        )).single;
        if (matching['n'] != run['eligible_count']) {
          throw const StartException(StartFailure.corrupt);
        }
        final counts = (await tx.select(
          'SELECT COUNT(*) AS n,MIN(position) AS lo,MAX(position) AS hi FROM remaining_tickets WHERE run_id=?',
          [run['id']],
        )).single;
        final draws = (await tx.select(
          'SELECT COUNT(*) AS n,MIN(ordinal) AS lo,MAX(ordinal) AS hi FROM draws WHERE run_id=?',
          [run['id']],
        )).single;
        final drawn = run['draw_count'] as int;
        final remaining = (run['eligible_count'] as int) - drawn;
        if (counts['n'] != remaining ||
            (remaining > 0 &&
                (counts['lo'] != 0 || counts['hi'] != remaining - 1)) ||
            draws['n'] != drawn ||
            (drawn > 0 && (draws['lo'] != 0 || draws['hi'] != drawn - 1))) {
          throw const StartException(StartFailure.corrupt);
        }
        final duplicate = await tx.select(
          'SELECT d.id FROM draws d JOIN remaining_tickets t ON t.run_id=d.run_id AND t.ticket_number=d.ticket_number WHERE d.run_id=? LIMIT 1',
          [run['id']],
        );
        if (duplicate.isNotEmpty) {
          throw const StartException(StartFailure.corrupt);
        }
        final pending = run['pending_draw_id'];
        final unacknowledged = await tx.select(
          'SELECT id,ordinal FROM draws WHERE run_id=? AND reveal_ack_at IS NULL',
          [run['id']],
        );
        if ((pending == null && unacknowledged.isNotEmpty) ||
            (pending != null &&
                (unacknowledged.length != 1 ||
                    unacknowledged.single['id'] != pending ||
                    unacknowledged.single['ordinal'] != drawn - 1))) {
          throw const StartException(StartFailure.corrupt);
        }
        if (drawn == run['prize_count'] && pending == null) {
          throw const StartException(StartFailure.complete);
        }
        return StartedRun(run['id'] as String, resumed: true);
      }
      if (event['locked_at'] != null) {
        throw const StartException(StartFailure.locked);
      }
      if (event['version'] != expectedVersion) {
        throw const StartException(StartFailure.stale);
      }
      final instant = now().toUtc();
      try {
        final date = DateTime.parse('${event['event_date']}T00:00:00Z');
        if (!_zones.isCurrentDate(event['zone_id'] as String, date, instant)) {
          throw const StartException(StartFailure.dateIneligible);
        }
      } on StartException {
        rethrow;
      } catch (_) {
        throw const StartException(StartFailure.invalidConfiguration);
      }
      final rows = await tx.select(
        'SELECT ordinal,start_number,end_number FROM ticket_ranges WHERE event_id=? ORDER BY ordinal',
        [eventId],
      );
      late final TicketRanges ranges;
      try {
        for (var i = 0; i < rows.length; i++) {
          if (rows[i]['ordinal'] != i) {
            throw const FormatException('Non-contiguous ranges');
          }
        }
        ranges = TicketRanges.fromRanges([
          for (final row in rows)
            TicketRange(row['start_number'] as int, row['end_number'] as int),
        ]);
        for (var i = 0; i < rows.length; i++) {
          if (rows[i]['start_number'] != ranges.ranges[i].start ||
              rows[i]['end_number'] != ranges.ranges[i].end) {
            throw const FormatException('Unsorted ranges');
          }
        }
      } catch (_) {
        throw const StartException(StartFailure.invalidConfiguration);
      }
      final prizes = event['prize_count'] as int;
      if (prizes > ranges.count) {
        throw const StartException(StartFailure.invalidConfiguration);
      }
      // Freeze inherited event defaults as event-owned references before the
      // lock. A role explicitly assigned to the event replaces that role's
      // entire global playlist. Home media has a separate owner and is ignored.
      await tx.execute(
        "INSERT INTO media_assignments(owner_type,owner_id,role,position,asset_id,bundled_asset_key,dwell_ms) SELECT 'event',?,g.role,g.position,g.asset_id,g.bundled_asset_key,g.dwell_ms FROM media_assignments g WHERE g.owner_type='global' AND g.owner_id='event-default' AND NOT EXISTS (SELECT 1 FROM media_assignments e WHERE e.owner_type='event' AND e.owner_id=? AND e.role=g.role)",
        [eventId, eventId],
      );
      final media = await tx.select(
        "SELECT role,position,asset_id,bundled_asset_key,dwell_ms FROM media_assignments WHERE owner_type='event' AND owner_id=? ORDER BY role,position",
        [eventId],
      );
      if (requireAndroidPlayback) await _checkAndroidMedia(tx, eventId);
      final settings = await tx.select(
        "SELECT scope,scope_id,version,validated_json FROM settings WHERE scope='global' OR (scope='event' AND scope_id=?) ORDER BY scope,scope_id",
        [eventId],
      );
      // Resolve inherited values before locking. There is one global document
      // and one optional per-event document in this initial snapshot contract.
      final effectiveSettings = <String, Object?>{
        'brightness': 75,
        'audio': 75,
      };
      try {
        final globals = settings
            .where((row) => row['scope'] == 'global')
            .toList();
        final overrides = settings
            .where((row) => row['scope'] == 'event')
            .toList();
        if (globals.length > 1 || overrides.length > 1) {
          throw const FormatException('Ambiguous settings');
        }
        for (final row in [...globals, ...overrides]) {
          final value = jsonDecode(row['validated_json'] as String);
          if (value is! Map<String, dynamic>) {
            throw const FormatException('Invalid settings');
          }
          effectiveSettings.addAll(value);
        }
        for (final name in ['brightness', 'audio']) {
          final value = effectiveSettings[name];
          if (value is! num || !value.isFinite || value < 0 || value > 100) {
            throw const FormatException('Invalid presentation level');
          }
        }
        PresentationOptions.fromJson(effectiveSettings);
      } catch (_) {
        throw const StartException(StartFailure.invalidConfiguration);
      }
      final encodedRanges = [
        for (final range in ranges.ranges) [range.start, range.end],
      ];
      final snapshot = jsonEncode({
        'schemaVersion': 1,
        'initialEventVersion': expectedVersion,
        'ranges': encodedRanges,
        'prizeCount': prizes,
        'media': media,
        'settings': effectiveSettings,
      });
      final hash = sha256
          .convert(utf8.encode(jsonEncode(encodedRanges)))
          .toString();
      final timestamp = instant.millisecondsSinceEpoch;
      await tx.execute(
        'INSERT INTO raffle_runs(id,event_id,eligible_count,prize_count,draw_count,pending_draw_id,algorithm_version,eligibility_hash,snapshot_json,version,started_at) VALUES(?,?,?,?,0,NULL,1,?,?,0,?)',
        [requestId, eventId, ranges.count, prizes, hash, snapshot, timestamp],
      );
      final values = <Object?>[];
      var position = 0;
      Future<void> flush() async {
        if (values.isEmpty) return;
        final placeholders = List.filled(
          values.length ~/ 3,
          '(?,?,?)',
        ).join(',');
        await tx.execute(
          'INSERT INTO remaining_tickets(run_id,position,ticket_number) VALUES $placeholders',
          List<Object?>.of(values),
        );
        values.clear();
      }

      for (final range in ranges.ranges) {
        for (var ticket = range.start; ticket <= range.end; ticket++) {
          values.addAll([requestId, position++, ticket]);
          if (values.length == 750) await flush();
        }
      }
      await flush();
      await tx.execute(
        'UPDATE events SET locked_at=?,version=version+1,updated_at=? WHERE id=?',
        [timestamp, timestamp, eventId],
      );
      await tx.execute(
        "INSERT INTO audit_entries(event_id,action,actor_mode,utc_ms,payload_json) VALUES (?,'raffle_start','participant',?,?)",
        [
          eventId,
          timestamp,
          jsonEncode({'runId': requestId}),
        ],
      );
      return StartedRun(requestId, resumed: false);
    });
  }
}

/// Validate every playlist reference atomically before locking the event.
Future<void> _checkAndroidMedia(DriftTransaction tx, String eventId) async {
  final rows = await tx.select(
    "SELECT m.role,m.asset_id,m.bundled_asset_key,a.kind,a.mime,a.state FROM media_assignments m LEFT JOIN media_assets a ON a.id=m.asset_id WHERE m.owner_type='event' AND m.owner_id=?",
    [eventId],
  );
  if (rows.length > 1000 ||
      rows.any(
        (row) =>
            row['role'] != 'background' ||
            (row['asset_id'] == null
                ? !BundledMedia.isBackground(
                    row['bundled_asset_key'] as String?,
                  )
                : row['state'] != 'Ready' ||
                      !{
                        'video/mp4',
                        'image/png',
                        'image/jpeg',
                        'image/gif',
                      }.contains(row['mime'])),
      )) {
    throw const StartException(StartFailure.invalidConfiguration);
  }
}
