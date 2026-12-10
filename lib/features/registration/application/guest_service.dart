import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:characters/characters.dart';

import '../../../data/database/storage.dart';
import '../../../security/admin_mutation_executor.dart';

enum GuestFailure {
  missing,
  closed,
  locked,
  archived,
  capacity,
  conflict,
  stale,
  pending,
}

final class GuestException implements Exception {
  const GuestException(this.failure);
  final GuestFailure failure;
}

/// The public projection contains no guest names or identifiers.
final class RegistrationSummary {
  const RegistrationSummary(this.name, this.remaining);
  final String name;
  final int remaining;
}

final class GuestService {
  const GuestService(this._database, this._admin, {required this.now});
  final EncryptedDatabase _database;
  final AdminMutationExecutor _admin;
  final DateTime Function() now;

  static String _name(String value) {
    final name = value.trim();
    if (name.isEmpty || name.characters.length > 128) {
      throw const FormatException('Enter a name of 1–128 characters.');
    }
    return name;
  }

  static void _token(String token) {
    if (!RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    ).hasMatch(token)) {
      throw ArgumentError.value(token, 'token', 'Expected a version 4 UUID');
    }
  }

  static void _editable(Map<String, Object?> row) {
    if (row['locked_at'] != null) {
      throw const GuestException(GuestFailure.locked);
    }
    if (row['archived'] != 0) throw const GuestException(GuestFailure.archived);
    if (row['lifecycle'] != 'Open') {
      throw const GuestException(GuestFailure.closed);
    }
  }

  Future<List<({String id, String name})>> listEvents({int offset = 0}) =>
      _database.write((tx) async {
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

  Future<RegistrationSummary> summary(String eventId) =>
      _database.write((tx) async {
        final rows = await tx.select(
          'SELECT name,guest_capacity,lifecycle,archived,locked_at FROM events WHERE id=?',
          [eventId],
        );
        if (rows.isEmpty) throw const GuestException(GuestFailure.missing);
        final event = rows.single;
        _editable(event);
        final count =
            (await tx.select(
                  'SELECT COUNT(*) AS n FROM guests WHERE event_id=?',
                  [eventId],
                )).single['n']
                as int;
        return RegistrationSummary(
          event['name'] as String,
          (event['guest_capacity'] as int) - count,
        );
      });

  /// A receipt is committed with the guest, and survives later corrections.
  Future<void> append(
    String eventId,
    String value,
    String token,
  ) => _database.write((tx) async {
    _token(token);
    final name = _name(value);
    final receipts = await tx.select(
      'SELECT event_id,original_name FROM guest_receipts WHERE registration_token=?',
      [token],
    );
    if (receipts.isNotEmpty) {
      if (receipts.single['event_id'] != eventId ||
          receipts.single['original_name'] != name) {
        throw const GuestException(GuestFailure.conflict);
      }
      return;
    }
    final pending = await tx.select(
      'SELECT registration_token FROM pending_guest_confirmation WHERE id=1',
    );
    if (pending.isNotEmpty) throw const GuestException(GuestFailure.pending);
    final rows = await tx.select(
      'SELECT guest_capacity,lifecycle,archived,locked_at FROM events WHERE id=?',
      [eventId],
    );
    if (rows.isEmpty) throw const GuestException(GuestFailure.missing);
    final event = rows.single;
    _editable(event);
    final count =
        (await tx.select('SELECT COUNT(*) AS n FROM guests WHERE event_id=?', [
              eventId,
            ])).single['n']
            as int;
    if (count >= (event['guest_capacity'] as int)) {
      throw const GuestException(GuestFailure.capacity);
    }
    final time = now().toUtc().millisecondsSinceEpoch;
    await tx.execute(
      'INSERT INTO guests(id,event_id,name,registration_token,created_at,updated_at) VALUES (?,?,?,?,?,?)',
      [token, eventId, name, token, time, time],
    );
    await tx.execute(
      'INSERT INTO guest_receipts(registration_token,event_id,original_name) VALUES (?,?,?)',
      [token, eventId, name],
    );
    await tx.execute(
      'INSERT INTO pending_guest_confirmation(id,registration_token) VALUES (1,?)',
      [token],
    );
    await tx.execute(
      "INSERT INTO audit_entries(event_id,action,actor_mode,utc_ms,payload_json) VALUES (?,'guest_append','participant',?,'{}')",
      [eventId, time],
    );
  });

  /// Contains only an opaque token: never exposes a guest name to a participant.
  Future<String?> pendingConfirmation() => _database.write((tx) async {
    final rows = await tx.select(
      'SELECT registration_token FROM pending_guest_confirmation WHERE id=1',
    );
    return rows.isEmpty ? null : rows.single['registration_token'] as String;
  });

  /// Called only after the saved-entry confirmation has been presented.
  Future<void> acknowledgeConfirmation(String token) =>
      _database.write((tx) async {
        _token(token);
        await tx.execute(
          'DELETE FROM pending_guest_confirmation WHERE id=1 AND registration_token=?',
          [token],
        );
      });

  Future<List<({String id, String name, int updatedAt})>> roster(
    String eventId, {
    int offset = 0,
  }) => _admin.execute((tx) async {
    if (offset < 0) throw ArgumentError.value(offset, 'offset');
    final rows = await tx.select(
      'SELECT id,name,updated_at FROM guests WHERE event_id=? ORDER BY created_at,id LIMIT 50 OFFSET ?',
      [eventId, offset],
    );
    return [
      for (final row in rows)
        (
          id: row['id'] as String,
          name: row['name'] as String,
          updatedAt: row['updated_at'] as int,
        ),
    ];
  });

  Future<void> correct(
    String eventId,
    String guestId, {
    required String expectedName,
    required int expectedUpdatedAt,
    required String requestId,
    String? name,
  }) => _admin.execute((tx) async {
    _token(requestId);
    final normalized = name == null ? null : _name(name);
    final payloadHash = sha256
        .convert(
          utf8.encode(
            jsonEncode([
              eventId,
              guestId,
              expectedName,
              expectedUpdatedAt,
              normalized,
            ]),
          ),
        )
        .toString();
    final prior = await tx.select(
      'SELECT payload_hash FROM guest_correction_receipts WHERE request_id=?',
      [requestId],
    );
    if (prior.isNotEmpty) {
      if (prior.single['payload_hash'] != payloadHash) {
        throw const GuestException(GuestFailure.conflict);
      }
      return;
    }
    final rows = await tx.select(
      'SELECT lifecycle,archived,locked_at FROM events WHERE id=?',
      [eventId],
    );
    if (rows.isEmpty) throw const GuestException(GuestFailure.missing);
    _editable(rows.single);
    final guest = await tx.select(
      'SELECT name,updated_at FROM guests WHERE id=? AND event_id=?',
      [guestId, eventId],
    );
    if (guest.isEmpty) throw const GuestException(GuestFailure.missing);
    if (guest.single['name'] != expectedName ||
        guest.single['updated_at'] != expectedUpdatedAt) {
      throw const GuestException(GuestFailure.stale);
    }
    final currentTime = now().toUtc().millisecondsSinceEpoch;
    final time = currentTime > expectedUpdatedAt
        ? currentTime
        : expectedUpdatedAt + 1;
    if (normalized == null) {
      await tx.execute('DELETE FROM guests WHERE id=? AND event_id=?', [
        guestId,
        eventId,
      ]);
    } else {
      await tx.execute(
        'UPDATE guests SET name=?,updated_at=? WHERE id=? AND event_id=?',
        [normalized, time, guestId, eventId],
      );
    }
    await tx.execute(
      'INSERT INTO guest_correction_receipts(request_id,payload_hash) VALUES (?,?)',
      [requestId, payloadHash],
    );
    await tx.execute(
      "INSERT INTO audit_entries(event_id,action,actor_mode,utc_ms,payload_json) VALUES (?,?, 'admin',?,?)",
      [eventId, normalized == null ? 'guest_remove' : 'guest_edit', time, '{}'],
    );
  });
}
