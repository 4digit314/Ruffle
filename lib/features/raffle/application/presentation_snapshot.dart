import '../../../data/database/storage.dart';
import 'raffle_integrity.dart';

/// Public-safe durable state for presenting an existing raffle.
final class PresentationSnapshot {
  const PresentationSnapshot({
    required this.eventName,
    required this.drawCount,
    required this.prizeCount,
    required this.pendingTicket,
    required this.pendingDrawId,
    required this.version,
    required this.sessionId,
    required this.sessionMode,
    required this.backgroundVideoPosition,
  });
  final String eventName;
  final int drawCount;
  final int prizeCount;
  final int? pendingTicket;
  final String? pendingDrawId;
  final int version;
  final String? sessionId;
  final String? sessionMode;
  final int? backgroundVideoPosition;
}

final class PresentationSnapshotService {
  const PresentationSnapshotService(this._database);
  final EncryptedDatabase _database;

  Future<PresentationSnapshot?> read(String runId) => _database.write((
    tx,
  ) async {
    final rows = await tx.select(
      "SELECT e.id AS event_id,e.name,e.lifecycle,e.archived,e.locked_at,r.draw_count,r.prize_count,r.eligible_count,r.pending_draw_id,r.version,d.ticket_number,d.ordinal,d.reveal_ack_at FROM raffle_runs r JOIN events e ON e.id=r.event_id LEFT JOIN draws d ON d.id=r.pending_draw_id AND d.run_id=r.id WHERE r.id=?",
      [runId],
    );
    if (rows.isEmpty) return null;
    final row = rows.single;
    if (row['lifecycle'] != 'Open' ||
        row['archived'] != 0 ||
        row['locked_at'] == null) {
      return null;
    }
    final count = row['draw_count'] as int;
    final prizes = row['prize_count'] as int;
    if (count < 0 || count > prizes) return null;
    final remaining = (row['eligible_count'] as int) - count;
    if (remaining < 0) return null;
    final pool = await tx.select(
      'SELECT COUNT(*) AS n,MIN(position) AS lo,MAX(position) AS hi FROM remaining_tickets WHERE run_id=?',
      [runId],
    );
    if (pool.single['n'] != remaining ||
        (remaining > 0 &&
            (pool.single['lo'] != 0 || pool.single['hi'] != remaining - 1))) {
      return null;
    }
    final history = await tx.select(
      'SELECT COUNT(*) AS n,MIN(d.ordinal) AS lo,MAX(d.ordinal) AS hi,SUM(CASE WHEN d.reveal_ack_at IS NULL THEN 1 ELSE 0 END) AS pending,SUM(CASE WHEN i.request_id IS NULL THEN 1 ELSE 0 END) AS missing_intents FROM draws d LEFT JOIN draw_intents i ON i.request_id=d.request_id WHERE d.run_id=?',
      [runId],
    );
    if (history.single['n'] != count ||
        (count > 0 &&
            (history.single['lo'] != 0 ||
                history.single['hi'] != count - 1 ||
                history.single['missing_intents'] != 0))) {
      return null;
    }
    if (!await raffleIntegrityValid(tx, runId)) return null;
    final pendingId = row['pending_draw_id'];
    if (pendingId == null) {
      if (count > 0 && history.single['pending'] != 0) return null;
    } else if (count == 0 ||
        row['ticket_number'] == null ||
        row['ordinal'] != count - 1 ||
        row['reveal_ack_at'] != null ||
        history.single['pending'] != 1) {
      return null;
    }
    if (pendingId != null) {
      final eligible = await tx.select(
        'SELECT 1 AS valid FROM ticket_ranges WHERE event_id=? AND ? BETWEEN start_number AND end_number LIMIT 1',
        [row['event_id'], row['ticket_number']],
      );
      if (eligible.isEmpty) return null;
      final duplicate = await tx.select(
        'SELECT 1 AS duplicate FROM remaining_tickets WHERE run_id=? AND ticket_number=? LIMIT 1',
        [runId, row['ticket_number']],
      );
      if (duplicate.isNotEmpty) return null;
    }
    final sessions = await tx.select(
      "SELECT id,mode FROM presentation_sessions WHERE run_id=? AND mode!='Stopped'",
      [runId],
    );
    if (sessions.length > 1) return null;
    final background = await tx.select(
      "SELECT m.position FROM media_assignments m JOIN media_assets a ON a.id=m.asset_id WHERE m.owner_type='event' AND m.owner_id=? AND m.role='background' AND a.state='Ready' AND a.kind='video' AND a.mime='video/mp4' ORDER BY m.position LIMIT 1",
      [row['event_id']],
    );
    return PresentationSnapshot(
      eventName: row['name'] as String,
      drawCount: count,
      prizeCount: prizes,
      pendingTicket: row['ticket_number'] as int?,
      pendingDrawId: pendingId as String?,
      version: row['version'] as int,
      backgroundVideoPosition: background.isEmpty
          ? null
          : background.single['position'] as int,
      sessionId: sessions.isEmpty ? null : sessions.single['id'] as String,
      sessionMode: sessions.isEmpty ? null : sessions.single['mode'] as String,
    );
  });
}
