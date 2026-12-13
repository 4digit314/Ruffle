import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../../data/database/storage.dart';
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
    String requestId,
  ) {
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
        final receipt = jsonDecode(
          reused.single['snapshot_json'] as String,
        ) as Map<String, dynamic>;
        if (reused.single['event_id'] != eventId ||
            receipt['initialEventVersion'] != expectedVersion) {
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
        'SELECT id,eligible_count,prize_count,draw_count,pending_draw_id FROM raffle_runs WHERE event_id=?',
        [eventId],
      );
      if (existing.isNotEmpty) {
        final run = existing.single;
        if (event['locked_at'] == null) {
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
        if (pending != null &&
            (await tx.select('SELECT id FROM draws WHERE id=? AND run_id=?', [
              pending,
              run['id'],
            ])).isEmpty) {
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
        if (!_zones.isCurrentOrFutureDate(
          event['zone_id'] as String,
          date,
          instant,
        )) {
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
      final media = await tx.select(
        "SELECT role,position,asset_id,bundled_asset_key,dwell_ms FROM media_assignments WHERE owner_type='event' AND owner_id=? ORDER BY role,position",
        [eventId],
      );
      final settings = await tx.select(
        "SELECT scope,scope_id,version,validated_json FROM settings WHERE scope='global' OR (scope='event' AND scope_id=?) ORDER BY scope,scope_id",
        [eventId],
      );
      final encodedRanges = [
        for (final range in ranges.ranges) [range.start, range.end],
      ];
      final snapshot = jsonEncode({
        'schemaVersion': 1,
        'initialEventVersion': expectedVersion,
        'ranges': encodedRanges,
        'prizeCount': prizes,
        'media': media,
        'settings': settings,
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
