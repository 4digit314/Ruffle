import '../../../data/database/storage.dart';
import 'draw_service.dart';
import 'raffle_integrity.dart';

/// Public results contain ticket numbers only, including for closed/archived
/// events. Reading this projection never acknowledges a pending reveal.
final class RaffleResults {
  const RaffleResults({
    required this.eventId,
    required this.eventName,
    required this.prizeCount,
    required this.draws,
    required this.canResume,
  });
  final String eventId, eventName;
  final int prizeCount;
  final List<DrawResult> draws;
  final bool canResume;
  int get remainingPrizes => prizeCount - draws.length;
}

final class RaffleResultsService {
  const RaffleResultsService(this._database);
  final EncryptedDatabase _database;

  Future<RaffleResults?> read(String runId) => _database.write((tx) async {
    final rows = await tx.select(
      'SELECT e.id,e.name,e.lifecycle,e.archived,e.locked_at,r.eligible_count,r.prize_count,r.draw_count,r.pending_draw_id FROM raffle_runs r JOIN events e ON e.id=r.event_id WHERE r.id=?',
      [runId],
    );
    if (rows.isEmpty) return null;
    final run = rows.single;
    if (run['locked_at'] == null || !await raffleIntegrityValid(tx, runId)) {
      return null;
    }
    final count = run['draw_count'] as int;
    final prizes = run['prize_count'] as int;
    final remaining = (run['eligible_count'] as int) - count;
    if (count < 0 || count > prizes || remaining < 0) return null;
    final pool = (await tx.select(
      'SELECT COUNT(*) AS n,MIN(position) AS lo,MAX(position) AS hi FROM remaining_tickets WHERE run_id=?',
      [runId],
    )).single;
    if (pool['n'] != remaining ||
        (remaining > 0 && (pool['lo'] != 0 || pool['hi'] != remaining - 1))) {
      return null;
    }
    final history = await tx.select(
      'SELECT d.id,d.ordinal,d.ticket_number,d.reveal_ack_at,i.expected_version FROM draws d LEFT JOIN draw_intents i ON i.request_id=d.request_id WHERE d.run_id=? ORDER BY d.ordinal LIMIT 1001',
      [runId],
    );
    if (history.length != count) return null;
    String? pending;
    final draws = <DrawResult>[];
    for (var index = 0; index < history.length; index++) {
      final row = history[index];
      if (row['ordinal'] != index || row['expected_version'] == null) {
        return null;
      }
      final acknowledged = row['reveal_ack_at'] != null;
      if (!acknowledged) {
        if (pending != null || index != count - 1) return null;
        pending = row['id'] as String;
      }
      draws.add(
        DrawResult(
          id: row['id'] as String,
          runId: runId,
          ordinal: index,
          ticket: row['ticket_number'] as int,
          acknowledged: acknowledged,
        ),
      );
    }
    if (pending != run['pending_draw_id']) return null;
    return RaffleResults(
      eventId: run['id'] as String,
      eventName: run['name'] as String,
      prizeCount: prizes,
      draws: List.unmodifiable(draws),
      canResume:
          run['lifecycle'] == 'Open' &&
          run['archived'] == 0 &&
          (count < prizes || pending != null),
    );
  });
}
