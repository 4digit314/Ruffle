import 'package:timezone/timezone.dart' as tz;

import '../../../data/database/storage.dart';
import '../../events/domain/event_time.dart';

enum PlayKind { start, resume, results }

final class PlayEvent {
  const PlayEvent(
    this.id,
    this.name,
    this.date,
    this.version,
    this.kind,
    this.runId,
  );
  final String id, name, date;
  final int version;
  final PlayKind kind;
  final String? runId;
}

final class PlayPage {
  const PlayPage(this.events, this.hasNext);
  final List<PlayEvent> events;
  final bool hasNext;
}

/// Public-safe projection: no guest roster, settings or media content.
final class PlayCatalog {
  PlayCatalog(this._database, {required this.now}) : _zones = EventTimeZones();
  final EncryptedDatabase _database;
  final DateTime Function() now;
  // Initialises the offline timezone catalogue.
  final EventTimeZones _zones;

  Future<PlayPage> list({int offset = 0}) => _database.write((tx) async {
    if (offset < 0) throw ArgumentError.value(offset, 'offset');
    final rows = await tx.select(
      "SELECT e.id,e.name,e.event_date,e.zone_id,e.locked_at,e.version,r.id AS run_id,r.draw_count,r.prize_count,r.pending_draw_id FROM events e LEFT JOIN raffle_runs r ON r.event_id=e.id WHERE e.lifecycle='Open' AND e.archived=0 ORDER BY e.event_date,e.name,e.id LIMIT 50 OFFSET ?",
      [offset],
    );
    final events = <PlayEvent>[];
    final instant = now().toUtc();
    for (final row in rows) {
      final run = row['run_id'] as String?;
      if (run == null) {
        if (row['locked_at'] != null) continue;
        try {
          final day = DateTime.parse('${row['event_date']}T00:00:00Z');
          // Date-only check deliberately ignores the event's start time.
          if (!_zones.isCurrentOrFutureDate(
            row['zone_id'] as String,
            day,
            instant,
          )) {
            continue;
          }
          final local = tz.TZDateTime.from(
            instant,
            tz.getLocation(row['zone_id'] as String),
          );
          if (day.year != local.year ||
              day.month != local.month ||
              day.day != local.day) {
            continue;
          }
        } catch (_) {
          continue;
        }
      } else if (row['locked_at'] == null) {
        continue;
      }
      final kind = run == null
          ? PlayKind.start
          : (row['draw_count'] == row['prize_count'] &&
                    row['pending_draw_id'] == null
                ? PlayKind.results
                : PlayKind.resume);
      events.add(
        PlayEvent(
          row['id'] as String,
          row['name'] as String,
          row['event_date'] as String,
          row['version'] as int,
          kind,
          run,
        ),
      );
    }
    return PlayPage(List.unmodifiable(events), rows.length == 50);
  });
}
