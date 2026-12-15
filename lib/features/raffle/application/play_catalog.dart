import 'dart:convert';

import '../../../data/database/storage.dart';
import 'presentation_options.dart';
import '../../media/application/bundled_media.dart';
import '../../events/domain/event_time.dart';
import '../../events/domain/ticket_ranges.dart';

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

/// A participant-safe, non-mutating preparation summary.
final class PlayMediaReference {
  const PlayMediaReference(
    this.role,
    this.position,
    this.assetId,
    this.bundledKey,
    this.mime,
  );
  final String role;
  final int position;
  final String? assetId;
  final String? bundledKey;
  final String? mime;
}

final class PlayPreview {
  const PlayPreview(
    this.event,
    this.ticketCount,
    this.prizeCount,
    this.media, {
    this.options = const PresentationOptions(),
    this.audio = 75,
  });
  final PlayEvent event;
  final int ticketCount;
  final int prizeCount;
  final List<PlayMediaReference> media;
  final PresentationOptions options;
  final double audio;
}

/// Media formats currently supported by the Android presentation player.
bool supportsAndroidPlayback(PlayPreview preview) =>
    preview.media.length <= 1000 &&
    preview.media.every(
      (item) =>
          item.role == 'background' &&
          (item.assetId == null
              ? BundledMedia.isBackground(item.bundledKey)
              : {
                  'video/mp4',
                  'image/png',
                  'image/jpeg',
                  'image/gif',
                }.contains(item.mime)),
    );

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
    final events = [for (final row in rows) ?_project(row, instant)];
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

  /// Reads only public configuration; this never creates a run or locks an event.
  Future<PlayPreview?> preview(String eventId) => _database.write((tx) async {
    final rows = await tx.select(
      "SELECT e.id,e.name,e.event_date,e.zone_id,e.locked_at,e.version,e.prize_count AS event_prizes,r.id AS run_id,r.draw_count,r.prize_count,r.pending_draw_id FROM events e LEFT JOIN raffle_runs r ON r.event_id=e.id WHERE e.id=? AND e.lifecycle='Open' AND e.archived=0",
      [eventId],
    );
    if (rows.isEmpty) return null;
    final row = rows.single;
    final event = _project(row, now().toUtc());
    if (event == null || event.kind == PlayKind.results) return null;
    final rangeRows = await tx.select(
      'SELECT start_number,end_number FROM ticket_ranges WHERE event_id=? ORDER BY ordinal',
      [eventId],
    );
    try {
      final ranges = TicketRanges.fromRanges([
        for (final range in rangeRows)
          TicketRange(range['start_number'] as int, range['end_number'] as int),
      ]);
      final prizes = row['event_prizes'] as int;
      if (prizes < 1 || prizes > ranges.count) return null;
      final mediaRows = await tx.select(
        "SELECT m.role,m.position,m.asset_id,m.bundled_asset_key,a.state,a.mime FROM media_assignments m LEFT JOIN media_assets a ON a.id=m.asset_id WHERE (m.owner_type='event' AND m.owner_id=?) OR (?=1 AND m.owner_type='global' AND m.owner_id='event-default' AND NOT EXISTS (SELECT 1 FROM media_assignments e WHERE e.owner_type='event' AND e.owner_id=? AND e.role=m.role)) ORDER BY m.role,m.position",
        [eventId, event.runId == null ? 1 : 0, eventId],
      );
      final media = <PlayMediaReference>[];
      for (final item in mediaRows) {
        final asset = item['asset_id'] as String?;
        final bundled = item['bundled_asset_key'] as String?;
        if ((asset == null) == (bundled == null) ||
            (asset != null && item['state'] != 'Ready') ||
            (bundled != null && bundled.isEmpty)) {
          return null;
        }
        media.add(
          PlayMediaReference(
            item['role'] as String,
            item['position'] as int,
            asset,
            bundled,
            item['mime'] as String?,
          ),
        );
      }
      final values = <String, dynamic>{};
      if (event.runId != null) {
        final run = await tx.select(
          'SELECT snapshot_json FROM raffle_runs WHERE id=?',
          [event.runId],
        );
        values.addAll(
          (jsonDecode(run.single['snapshot_json'] as String)
                  as Map<String, dynamic>)['settings']
              as Map<String, dynamic>,
        );
      } else {
        for (final scope in ['global', 'event']) {
          final settings = await tx.select(
            "SELECT validated_json FROM settings WHERE scope=? AND (?='global' OR scope_id=?)",
            [scope, scope, eventId],
          );
          if (settings.length > 1) return null;
          if (settings.isNotEmpty) {
            values.addAll(
              jsonDecode(settings.single['validated_json'] as String)
                  as Map<String, dynamic>,
            );
          }
        }
      }
      return PlayPreview(
        event,
        ranges.count,
        prizes,
        List.unmodifiable(media),
        options: PresentationOptions.fromJson(values),
        audio: (values['audio'] as num? ?? 75).toDouble(),
      );
    } catch (_) {
      return null;
    }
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
