import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:country_picker/country_picker.dart';

import '../../../security/admin_mutation_executor.dart';
import '../domain/event_draft.dart';
import '../domain/event_time.dart';
import '../domain/ticket_ranges.dart';

final class EventForEdit {
  const EventForEdit(this.draft, this.version);
  final EventDraft draft;
  final int version;
}

final class ManagementEvent {
  const ManagementEvent({
    required this.id,
    required this.name,
    required this.organiser,
    required this.date,
    required this.time,
    required this.zone,
    required this.lifecycle,
    required this.archived,
    required this.locked,
    required this.version,
    required this.drawCount,
    required this.prizeCount,
  });
  final String id, name, organiser, date, zone, lifecycle;
  final String? time;
  final bool archived, locked;
  final int version, drawCount, prizeCount;
}

final class EventMediaReference {
  const EventMediaReference({
    required this.role,
    required this.position,
    required this.assetId,
    required this.bundledAssetKey,
    required this.dwellMs,
  });
  final String role;
  final int position;
  final String? assetId, bundledAssetKey;
  final int? dwellMs;
  List<Object?> get identity => [
    role,
    position,
    assetId,
    bundledAssetKey,
    dwellMs,
  ];
}

final class EventCloneTemplate {
  const EventCloneTemplate(this.fields, this.ranges, this.media);
  final Map<String, Object?> fields;
  final List<TicketRange> ranges;
  final List<EventMediaReference> media;
}

final class EventDetail {
  const EventDetail(this.fields, this.ranges, this.guestCount, this.drawCount);
  final Map<String, Object?> fields;
  final List<TicketRange> ranges;
  final int guestCount, drawCount;
}

enum EventWriteFailure {
  stale,
  closed,
  locked,
  archived,
  capacity,
  requestConflict,
  missing,
}

final class EventWriteException implements Exception {
  const EventWriteException(this.failure);
  final EventWriteFailure failure;
}

/// All writes run under the same serialized, transaction-scoped admin grant.
final class EventService {
  const EventService(this._admin, {required this.now});
  final AdminMutationExecutor _admin;
  final DateTime Function() now;

  Future<List<({String id, String name})>> listEditable({int offset = 0}) =>
      _admin.execute((tx) async {
        if (offset < 0) throw ArgumentError.value(offset, 'offset');
        final rows = await tx.select(
          "SELECT id,name FROM events WHERE lifecycle='Open' AND archived=0 AND locked_at IS NULL ORDER BY event_date,name,id LIMIT 50 OFFSET ?",
          [offset],
        );
        return [
          for (final row in rows)
            (id: row['id'] as String, name: row['name'] as String),
        ];
      });

  /// Administrator-only bounded projection; filtering is performed before paging.
  Future<List<ManagementEvent>> listManagement({
    int offset = 0,
    String search = '',
    String lifecycle = 'All',
    bool includeArchived = false,
    String dateFilter = 'All',
  }) => _admin.execute((tx) async {
    if (offset < 0 ||
        !['All', 'Open', 'Closed'].contains(lifecycle) ||
        !['All', 'Upcoming', 'Today', 'Past'].contains(dateFilter)) {
      throw ArgumentError('Invalid event filter');
    }
    final term =
        '%${search.trim().toLowerCase().replaceAll('\\', '\\\\').replaceAll('%', '\\%').replaceAll('_', '\\_')}%';
    final today = now().toLocal();
    final day =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    final condition = switch (dateFilter) {
      'Upcoming' => ' AND e.event_date > ?',
      'Today' => ' AND e.event_date = ?',
      'Past' => ' AND e.event_date < ?',
      _ => '',
    };
    final rows = await tx.select(
      "SELECT e.id,e.name,e.organiser,e.event_date,e.start_time,e.zone_id,e.lifecycle,e.archived,e.locked_at,e.version,e.prize_count,COALESCE(r.draw_count,0) AS draw_count FROM events e LEFT JOIN raffle_runs r ON r.event_id=e.id WHERE (?=1 OR e.archived=0) AND (?='All' OR e.lifecycle=?) AND (lower(e.name) LIKE ? ESCAPE '\\' OR lower(e.organiser) LIKE ? ESCAPE '\\')$condition ORDER BY CASE WHEN e.event_date >= ? THEN 0 ELSE 1 END, CASE WHEN e.event_date >= ? THEN e.event_date END ASC, CASE WHEN e.event_date < ? THEN e.event_date END DESC, e.name,e.id LIMIT 50 OFFSET ?",
      [
        includeArchived ? 1 : 0,
        lifecycle,
        lifecycle,
        term,
        term,
        if (dateFilter != 'All') day,
        day,
        day,
        day,
        offset,
      ],
    );
    return [
      for (final row in rows)
        ManagementEvent(
          id: row['id'] as String,
          name: row['name'] as String,
          organiser: row['organiser'] as String,
          date: row['event_date'] as String,
          time: row['start_time'] as String?,
          zone: row['zone_id'] as String,
          lifecycle: row['lifecycle'] as String,
          archived: row['archived'] == 1,
          locked: row['locked_at'] != null,
          version: row['version'] as int,
          drawCount: row['draw_count'] as int,
          prizeCount: row['prize_count'] as int,
        ),
    ];
  });

  Future<EventDetail> detail(String id) => _admin.execute((tx) async {
    final rows = await tx.select(
      "SELECT e.*, COALESCE(r.draw_count,0) AS draw_count, (SELECT count(*) FROM guests g WHERE g.event_id=e.id) AS guest_count FROM events e LEFT JOIN raffle_runs r ON r.event_id=e.id WHERE e.id=?",
      [id],
    );
    if (rows.isEmpty) {
      throw const EventWriteException(EventWriteFailure.missing);
    }
    final ranges = await tx.select(
      'SELECT start_number,end_number FROM ticket_ranges WHERE event_id=? ORDER BY ordinal',
      [id],
    );
    return EventDetail(
      Map.unmodifiable(rows.single),
      List.unmodifiable([
        for (final r in ranges)
          TicketRange(r['start_number'] as int, r['end_number'] as int),
      ]),
      rows.single['guest_count'] as int,
      rows.single['draw_count'] as int,
    );
  });

  /// Copy configuration into memory only; callers supply a new date before saving.
  Future<EventCloneTemplate> cloneTemplate(String id) =>
      _admin.execute((tx) async {
        final rows = await tx.select(
          'SELECT name,organiser,description,zone_id,country_code,city,guest_capacity,prize_count FROM events WHERE id=?',
          [id],
        );
        if (rows.isEmpty) {
          throw const EventWriteException(EventWriteFailure.missing);
        }
        final ranges = await tx.select(
          'SELECT start_number,end_number FROM ticket_ranges WHERE event_id=? ORDER BY ordinal',
          [id],
        );
        final media = await tx.select(
          "SELECT role,position,asset_id,bundled_asset_key,dwell_ms FROM media_assignments WHERE owner_type='event' AND owner_id=? ORDER BY role,position",
          [id],
        );
        return EventCloneTemplate(
          Map.unmodifiable(rows.single),
          List.unmodifiable([
            for (final r in ranges)
              TicketRange(r['start_number'] as int, r['end_number'] as int),
          ]),
          List.unmodifiable([
            for (final m in media)
              EventMediaReference(
                role: m['role'] as String,
                position: m['position'] as int,
                assetId: m['asset_id'] as String?,
                bundledAssetKey: m['bundled_asset_key'] as String?,
                dwellMs: m['dwell_ms'] as int?,
              ),
          ]),
        );
      });

  Future<EventForEdit> load(String id, EventTimeZones zones) => _admin.execute((
    tx,
  ) async {
    final rows = await tx.select('SELECT * FROM events WHERE id=?', [id]);
    if (rows.isEmpty) {
      throw const EventWriteException(EventWriteFailure.missing);
    }
    final row = rows.single;
    if (row['locked_at'] != null) {
      throw const EventWriteException(EventWriteFailure.locked);
    }
    if (row['archived'] != 0) {
      throw const EventWriteException(EventWriteFailure.archived);
    }
    if (row['lifecycle'] != 'Open') {
      throw const EventWriteException(EventWriteFailure.closed);
    }
    final ranges = await tx.select(
      'SELECT start_number,end_number FROM ticket_ranges WHERE event_id=? ORDER BY ordinal',
      [id],
    );
    final date = row['event_date'] as String;
    final time = row['start_time'] as String;
    final draft = EventDraft(
      name: row['name'] as String,
      organiser: row['organiser'] as String,
      description: row['description'] as String,
      wallTime: DateTime.parse('${date}T$time:00Z'),
      zoneId: row['zone_id'] as String,
      selectedOffset: row['selected_offset'] as int,
      countryCode: row['country_code'] as String,
      city: row['city'] as String,
      guestCapacity: row['guest_capacity'] as int,
      prizeCount: row['prize_count'] as int,
      tickets: TicketRanges.fromRanges([
        for (final range in ranges)
          TicketRange(range['start_number'] as int, range['end_number'] as int),
      ]),
      zones: zones,
    );
    return EventForEdit(draft, row['version'] as int);
  });

  List<Object?> _values(EventDraft d) => [
    d.name,
    d.organiser,
    d.description,
    '${d.wallTime.year.toString().padLeft(4, '0')}-${d.wallTime.month.toString().padLeft(2, '0')}-${d.wallTime.day.toString().padLeft(2, '0')}',
    '${d.wallTime.hour.toString().padLeft(2, '0')}:${d.wallTime.minute.toString().padLeft(2, '0')}',
    d.zoneId,
    d.selectedOffset,
    d.countryCode,
    d.city,
    d.guestCapacity,
    d.prizeCount,
  ];

  Future<void> _ranges(
    AuthorizedTransaction tx,
    String id,
    EventDraft draft,
  ) async {
    for (var i = 0; i < draft.tickets.ranges.length; i++) {
      final range = draft.tickets.ranges[i];
      await tx.execute(
        'INSERT INTO ticket_ranges(event_id, ordinal, start_number, end_number) VALUES (?, ?, ?, ?)',
        [id, i, range.start, range.end],
      );
    }
  }

  /// The caller supplies a stable UUID for retries. Reusing it with different
  /// content fails rather than creating a second event or hiding a conflict.
  Future<void> create(
    String id,
    EventDraft draft, {
    List<EventMediaReference> media = const [],
  }) {
    final mediaSnapshot = List<EventMediaReference>.unmodifiable(media);
    return _admin.execute((tx) async {
      if (!RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      ).hasMatch(id)) {
        throw ArgumentError.value(id, 'id', 'Expected a version 4 UUID');
      }
      if (CountryService().findByCode(draft.countryCode) == null) {
        throw const FormatException('Choose a valid country.');
      }
      final hash = sha256
          .convert(
            utf8.encode(
              jsonEncode([
                ..._values(draft),
                if (mediaSnapshot.isNotEmpty)
                  [for (final item in mediaSnapshot) item.identity],
                for (final range in draft.tickets.ranges)
                  [range.start, range.end],
              ]),
            ),
          )
          .toString();
      final payload = jsonEncode({
        'requestHash': hash,
        'tzdb': '2026e',
        'countryCatalogue': 'country_picker-2.0.28',
      });
      final existing = await tx.select('SELECT id FROM events WHERE id=?', [
        id,
      ]);
      if (existing.isNotEmpty) {
        final receipts = await tx.select(
          "SELECT payload_json FROM audit_entries WHERE event_id=? AND action='event_create'",
          [id],
        );
        if (receipts.length != 1 ||
            (jsonDecode(receipts.single['payload_json'] as String)
                    as Map<String, dynamic>)['requestHash'] !=
                hash) {
          throw const EventWriteException(EventWriteFailure.requestConflict);
        }
        return;
      }
      final time = now().toUtc().millisecondsSinceEpoch;
      await tx.execute(
        "INSERT INTO events (id,name,organiser,description,event_date,start_time,zone_id,selected_offset,country_code,city,guest_capacity,prize_count,lifecycle,archived,locked_at,version,created_at,updated_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,'Open',0,NULL,0,?,?)",
        [id, ..._values(draft), time, time],
      );
      await _ranges(tx, id, draft);
      for (final item in mediaSnapshot) {
        await tx.execute(
          "INSERT INTO media_assignments(owner_type,owner_id,role,position,asset_id,bundled_asset_key,dwell_ms) VALUES ('event',?,?,?,?,?,?)",
          [
            id,
            item.role,
            item.position,
            item.assetId,
            item.bundledAssetKey,
            item.dwellMs,
          ],
        );
      }
      await tx.execute(
        "INSERT INTO audit_entries(event_id,action,actor_mode,utc_ms,payload_json) VALUES (?,'event_create','admin',?,?)",
        [id, time, payload],
      );
    });
  }

  Future<void> update(String id, int expectedVersion, EventDraft draft) =>
      _admin.execute((tx) async {
        if (CountryService().findByCode(draft.countryCode) == null) {
          throw const FormatException('Choose a valid country.');
        }
        final rows = await tx.select(
          'SELECT version,lifecycle,archived,locked_at FROM events WHERE id=?',
          [id],
        );
        if (rows.isEmpty) {
          throw const EventWriteException(EventWriteFailure.missing);
        }
        final row = rows.single;
        if (row['version'] != expectedVersion) {
          throw const EventWriteException(EventWriteFailure.stale);
        }
        if (row['locked_at'] != null) {
          throw const EventWriteException(EventWriteFailure.locked);
        }
        if (row['archived'] != 0) {
          throw const EventWriteException(EventWriteFailure.archived);
        }
        if (row['lifecycle'] != 'Open') {
          throw const EventWriteException(EventWriteFailure.closed);
        }
        final guestCount =
            (await tx.select(
                  'SELECT COUNT(*) AS count FROM guests WHERE event_id=?',
                  [id],
                )).single['count']
                as int;
        if (guestCount > draft.guestCapacity) {
          throw const EventWriteException(EventWriteFailure.capacity);
        }
        final time = now().toUtc().millisecondsSinceEpoch;
        await tx.execute(
          'UPDATE events SET name=?,organiser=?,description=?,event_date=?,start_time=?,zone_id=?,selected_offset=?,country_code=?,city=?,guest_capacity=?,prize_count=?,version=version+1,updated_at=? WHERE id=?',
          [..._values(draft), time, id],
        );
        await tx.execute('DELETE FROM ticket_ranges WHERE event_id=?', [id]);
        await _ranges(tx, id, draft);
        await tx.execute(
          "INSERT INTO audit_entries(event_id,action,actor_mode,utc_ms,payload_json) VALUES (?,'event_update','admin',?,?)",
          [
            id,
            time,
            jsonEncode({
              'tzdb': '2026e',
              'countryCatalogue': 'country_picker-2.0.28',
            }),
          ],
        );
      });
}
