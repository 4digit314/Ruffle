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
    final instant = now().toUtc();
    final events = [
      for (final row in rows)
        if (_project(row, instant) case final event?) event,
    ];
    return PlayPage(List.unmodifiable(events), rows.length == 50);
  });

  /// Revalidates a deep link against current event state, including local day.
  Future<PlayEvent?> lookup(String eventId) => _database.write((tx) async {
    final rows = await tx.select(
      "SELECT e.id,e.name,e.event_date,e.zone_id,e.locked_at,e.version,r.id AS run_id,r.draw_count,r.prize_count,r.pending_draw_id FROM events e LEFT JOIN raffle_runs r ON r.event_id=e.id WHERE e.id=? AND e.lifecycle='Open' AND e.archived=0",
      [eventId],
    );
    return rows.isEmpty ? null : _project(rows.single, now().toUtc());
  });

  PlayEvent? _project(Map<String, Object?> row, DateTime instant) {
    final run = row['run_id'] as String?;
    if (run == null) {
      if (row['locked_at'] != null) return null;
      try {
        final day = DateTime.parse('${row['event_date']}T00:00:00Z');
        if (!_zones.isCurrentDate(row['zone_id'] as String, day, instant)) {
          return null;
        }
      } catch (_) {
        return null;
      }
    } else if (row['locked_at'] == null) {
      return null;
    }
    final kind = run == null
        ? PlayKind.start
        : (row['draw_count'] == row['prize_count'] &&
                  row['pending_draw_id'] == null
              ? PlayKind.results
              : PlayKind.resume);
    return PlayEvent(
      row['id'] as String,
      row['name'] as String,
      row['event_date'] as String,
      row['version'] as int,
      kind,
      run,
    );
  }
}
