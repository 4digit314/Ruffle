import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/features/events/domain/ticket_ranges.dart';

void main() {
  test('count mode uses inclusive bounds', () {
    final tickets = TicketRanges.fromCount(101, 100);
    expect(tickets.ranges.single.end, 200);
    expect(tickets.count, 100);
  });

  test('sorts disjoint ranges without filling gaps', () {
    final tickets = TicketRanges.fromRanges([
      const TicketRange(301, 350),
      const TicketRange(101, 200),
    ]);
    expect(tickets.count, 150);
    expect(tickets.ranges.map((r) => r.start), [101, 301]);
  });

  test('rejects invalid bounds, overlaps and excess capacity', () {
    for (final ranges in [
      <TicketRange>[],
      [const TicketRange(0, 1)],
      [const TicketRange(3, 2)],
      [const TicketRange(1, 10), const TicketRange(10, 20)],
      [const TicketRange(1, 100001)],
      [const TicketRange(999999999, 1000000000)],
    ]) {
      expect(() => TicketRanges.fromRanges(ranges), throwsFormatException);
    }
    expect(() => TicketRanges.fromCount(999999999, 2), throwsFormatException);
    expect(() => TicketRanges.fromCount(1, 0), throwsFormatException);
  });
}
