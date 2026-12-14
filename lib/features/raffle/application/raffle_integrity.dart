import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../../data/database/drift_connection.dart';
import '../../events/domain/ticket_ranges.dart';

/// Check the frozen eligibility and the complete durable ticket partition.
/// Called inside the same transaction that reads or changes raffle state.
Future<bool> raffleIntegrityValid(DriftTransaction tx, String runId) async {
  final rows = await tx.select(
    'SELECT event_id,eligible_count,prize_count,snapshot_json,eligibility_hash FROM raffle_runs WHERE id=?',
    [runId],
  );
  if (rows.length != 1) return false;
  final run = rows.single;
  final eventId = run['event_id'];
  try {
    final snapshot =
        jsonDecode(run['snapshot_json'] as String) as Map<String, dynamic>;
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
      return false;
    }
  } catch (_) {
    return false;
  }
  final matching = await tx.select(
    'SELECT COALESCE(SUM((SELECT COUNT(*) FROM remaining_tickets t WHERE t.run_id=? AND t.ticket_number BETWEEN r.start_number AND r.end_number) + (SELECT COUNT(*) FROM draws d WHERE d.run_id=? AND d.ticket_number BETWEEN r.start_number AND r.end_number)),0) AS n FROM ticket_ranges r WHERE r.event_id=?',
    [runId, runId, eventId],
  );
  if (matching.single['n'] != run['eligible_count']) return false;
  final duplicate = await tx.select(
    'SELECT d.id FROM draws d JOIN remaining_tickets t ON t.run_id=d.run_id AND t.ticket_number=d.ticket_number WHERE d.run_id=? LIMIT 1',
    [runId],
  );
  return duplicate.isEmpty;
}
