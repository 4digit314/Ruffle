import 'dart:convert';
import 'dart:math';

import '../../../data/database/storage.dart';
import 'raffle_integrity.dart';

/// Failure classes are deliberately independent of guest or media data.
enum DrawFailure {
  missing,
  unavailable,
  stale,
  pending,
  complete,
  conflict,
  corrupt,
}

/// Fault-injection boundaries for synthetic recovery tests. Production callers
/// leave the checkpoint unset. A throw inside the transaction rolls it back.
enum DrawCheckpoint {
  beforeTransaction,
  afterPoolChange,
  beforeCommit,
  afterCommit,
}

final class DrawException implements Exception {
  const DrawException(this.failure);
  final DrawFailure failure;
}

final class DrawResult {
  const DrawResult({
    required this.id,
    required this.runId,
    required this.ordinal,
    required this.ticket,
    required this.acknowledged,
  });
  final String id;
  final String runId;
  final int ordinal;
  final int ticket;
  final bool acknowledged;
}

abstract interface class DrawCommandPort {
  Future<DrawResult> draw({
    required String runId,
    required String sessionId,
    required int expectedVersion,
    required String requestId,
  });
  Future<void> acknowledge({
    required String runId,
    required String sessionId,
    required String drawId,
  });
}

/// Durable draw commands. Presentation integration must supply a live
/// foreground guard and hold a matching Running presentation lease.
final class DrawService implements DrawCommandPort {
  DrawService(
    this._database, {
    required this.now,
    required this.foreground,
    int Function(int)? sample,
    this.checkpoint,
  }) : _sample = sample ?? _secureSample;
  final EncryptedDatabase _database;
  final DateTime Function() now;
  final bool Function() foreground;
  final int Function(int) _sample;
  final void Function(DrawCheckpoint)? checkpoint;
  static int _secureSample(int maximum) => Random.secure().nextInt(maximum);
  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  @override
  Future<DrawResult> draw({
    required String runId,
    required String sessionId,
    required int expectedVersion,
    required String requestId,
  }) {
    if (!_uuid.hasMatch(requestId) || expectedVersion < 0) {
      throw ArgumentError('Invalid draw request');
    }
    checkpoint?.call(DrawCheckpoint.beforeTransaction);
    return _database
        .write((tx) async {
          final receipts = await tx.select(
            'SELECT d.id,d.run_id,d.ordinal,d.ticket_number,d.reveal_ack_at,i.expected_version FROM draws d LEFT JOIN draw_intents i ON i.request_id=d.request_id WHERE d.request_id=?',
            [requestId],
          );
          if (receipts.isNotEmpty) {
            final saved = receipts.single;
            if (saved['expected_version'] == null) {
              throw const DrawException(DrawFailure.corrupt);
            }
            if (saved['run_id'] != runId ||
                saved['expected_version'] != expectedVersion) {
              throw const DrawException(DrawFailure.conflict);
            }
            return DrawResult(
              id: saved['id'] as String,
              runId: saved['run_id'] as String,
              ordinal: saved['ordinal'] as int,
              ticket: saved['ticket_number'] as int,
              acknowledged: saved['reveal_ack_at'] != null,
            );
          }
          if (!foreground()) throw const DrawException(DrawFailure.unavailable);
          final runs = await tx.select(
            "SELECT r.id,r.event_id,r.eligible_count,r.prize_count,r.draw_count,r.pending_draw_id,r.version,e.lifecycle,e.archived,e.locked_at FROM raffle_runs r JOIN events e ON e.id=r.event_id WHERE r.id=?",
            [runId],
          );
          if (runs.isEmpty) throw const DrawException(DrawFailure.missing);
          final run = runs.single;
          if (run['locked_at'] == null) {
            throw const DrawException(DrawFailure.corrupt);
          }
          final lease = await tx.select(
            "SELECT id FROM presentation_sessions WHERE id=? AND run_id=? AND mode='Running' AND is_foreground=1",
            [sessionId, runId],
          );
          if (!foreground() ||
              run['lifecycle'] != 'Open' ||
              run['archived'] != 0 ||
              lease.isEmpty) {
            throw const DrawException(DrawFailure.unavailable);
          }
          if (run['pending_draw_id'] != null) {
            throw const DrawException(DrawFailure.pending);
          }
          if (run['version'] != expectedVersion) {
            throw const DrawException(DrawFailure.stale);
          }
          final count = run['draw_count'] as int;
          final eligible = run['eligible_count'] as int;
          final remaining = eligible - count;
          if (count >= (run['prize_count'] as int) || remaining <= 0) {
            throw const DrawException(DrawFailure.complete);
          }
          final shape = await tx.select(
            'SELECT COUNT(*) AS n,MIN(position) AS lo,MAX(position) AS hi FROM remaining_tickets WHERE run_id=?',
            [runId],
          );
          final history = await tx.select(
            'SELECT COUNT(*) AS n,MIN(d.ordinal) AS lo,MAX(d.ordinal) AS hi,SUM(CASE WHEN d.reveal_ack_at IS NULL THEN 1 ELSE 0 END) AS unacknowledged,SUM(CASE WHEN i.request_id IS NULL THEN 1 ELSE 0 END) AS missing_intents FROM draws d LEFT JOIN draw_intents i ON i.request_id=d.request_id WHERE d.run_id=?',
            [runId],
          );
          if (shape.single['n'] != remaining ||
              shape.single['lo'] != 0 ||
              shape.single['hi'] != remaining - 1 ||
              history.single['n'] != count ||
              (count > 0 &&
                  (history.single['lo'] != 0 ||
                      history.single['hi'] != count - 1 ||
                      history.single['unacknowledged'] != 0 ||
                      history.single['missing_intents'] != 0))) {
            throw const DrawException(DrawFailure.corrupt);
          }
          if (!await raffleIntegrityValid(tx, runId)) {
            throw const DrawException(DrawFailure.corrupt);
          }
          final index = _sample(remaining);
          if (index < 0 || index >= remaining) {
            throw StateError('Random sample is out of range');
          }
          final chosen = await tx.select(
            'SELECT ticket_number FROM remaining_tickets WHERE run_id=? AND position=?',
            [runId, index],
          );
          final last = await tx.select(
            'SELECT ticket_number FROM remaining_tickets WHERE run_id=? AND position=?',
            [runId, remaining - 1],
          );
          if (chosen.length != 1 || last.length != 1) {
            throw const DrawException(DrawFailure.corrupt);
          }
          final ticket = chosen.single['ticket_number'] as int;
          final eligibleTicket = await tx.select(
            'SELECT 1 AS valid FROM ticket_ranges WHERE event_id=? AND ? BETWEEN start_number AND end_number LIMIT 1',
            [run['event_id'], ticket],
          );
          final previousWinner = await tx.select(
            'SELECT id FROM draws WHERE run_id=? AND ticket_number=? LIMIT 1',
            [runId, ticket],
          );
          if (eligibleTicket.isEmpty || previousWinner.isNotEmpty) {
            throw const DrawException(DrawFailure.corrupt);
          }
          await tx.execute(
            'DELETE FROM remaining_tickets WHERE run_id=? AND position=?',
            [runId, remaining - 1],
          );
          if (index != remaining - 1) {
            await tx.execute(
              'UPDATE remaining_tickets SET ticket_number=? WHERE run_id=? AND position=?',
              [last.single['ticket_number'], runId, index],
            );
          }
          checkpoint?.call(DrawCheckpoint.afterPoolChange);
          final instant = now().toUtc().millisecondsSinceEpoch;
          await tx.execute(
            'INSERT INTO draws(id,run_id,ordinal,ticket_number,request_id,committed_at,reveal_ack_at) VALUES(?,?,?,?,?,?,NULL)',
            [requestId, runId, count, ticket, requestId, instant],
          );
          await tx.execute(
            'INSERT INTO draw_intents(request_id,expected_version) VALUES(?,?)',
            [requestId, expectedVersion],
          );
          await tx.execute(
            'UPDATE raffle_runs SET draw_count=draw_count+1,pending_draw_id=?,version=version+1 WHERE id=?',
            [requestId, runId],
          );
          await tx.execute(
            "INSERT INTO audit_entries(event_id,action,actor_mode,utc_ms,payload_json) VALUES(?,'draw_commit','operator',?,?)",
            [
              run['event_id'],
              instant,
              jsonEncode({'drawId': requestId, 'ordinal': count}),
            ],
          );
          checkpoint?.call(DrawCheckpoint.beforeCommit);
          return DrawResult(
            id: requestId,
            runId: runId,
            ordinal: count,
            ticket: ticket,
            acknowledged: false,
          );
        })
        .then((result) {
          checkpoint?.call(DrawCheckpoint.afterCommit);
          return result;
        });
  }

  @override
  Future<void> acknowledge({
    required String runId,
    required String sessionId,
    required String drawId,
  }) => _database.write((tx) async {
    if (!foreground()) throw const DrawException(DrawFailure.unavailable);
    final rows = await tx.select(
      "SELECT d.reveal_ack_at,r.pending_draw_id,r.event_id,e.lifecycle,e.archived FROM draws d JOIN raffle_runs r ON r.id=d.run_id JOIN events e ON e.id=r.event_id JOIN presentation_sessions s ON s.run_id=r.id WHERE d.id=? AND r.id=? AND s.id=? AND s.mode='Running' AND s.is_foreground=1",
      [drawId, runId, sessionId],
    );
    if (!foreground() ||
        rows.isEmpty ||
        rows.single['lifecycle'] != 'Open' ||
        rows.single['archived'] != 0) {
      throw const DrawException(DrawFailure.unavailable);
    }
    final row = rows.single;
    if (row['reveal_ack_at'] != null) return;
    if (row['pending_draw_id'] != drawId) {
      throw const DrawException(DrawFailure.corrupt);
    }
    if (!await raffleIntegrityValid(tx, runId)) {
      throw const DrawException(DrawFailure.corrupt);
    }
    final instant = now().toUtc().millisecondsSinceEpoch;
    await tx.execute(
      'UPDATE draws SET reveal_ack_at=? WHERE id=? AND reveal_ack_at IS NULL',
      [instant, drawId],
    );
    await tx.execute(
      'UPDATE raffle_runs SET pending_draw_id=NULL,version=version+1 WHERE id=?',
      [runId],
    );
    await tx.execute(
      "INSERT INTO audit_entries(event_id,action,actor_mode,utc_ms,payload_json) VALUES(?,'draw_ack','operator',?,?)",
      [
        row['event_id'],
        instant,
        jsonEncode({'drawId': drawId}),
      ],
    );
  });
}
