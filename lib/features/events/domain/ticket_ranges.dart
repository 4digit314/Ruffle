/// An inclusive range of eligible ticket numbers.
final class TicketRange {
  const TicketRange(this.start, this.end);

  final int start;
  final int end;

  int get count => end - start + 1;
}

/// Validates and sorts ticket ranges without silently filling gaps.
final class TicketRanges {
  TicketRanges._(this.ranges, this.count);

  static const maxNumber = 999999999;
  static const maxTickets = 100000;
  static const maxRanges = 1000;

  final List<TicketRange> ranges;
  final int count;

  factory TicketRanges.fromCount(int start, int count) {
    if (start < 1 ||
        start > maxNumber ||
        count < 1 ||
        count > maxTickets ||
        count - 1 > maxNumber - start) {
      throw const FormatException('Invalid ticket count or start number');
    }
    return TicketRanges.fromRanges([TicketRange(start, start + count - 1)]);
  }

  factory TicketRanges.fromRanges(Iterable<TicketRange> input) {
    final ranges = input.toList();
    if (ranges.isEmpty || ranges.length > maxRanges) {
      throw const FormatException('Enter between 1 and 1000 ticket ranges');
    }
    ranges.sort((a, b) => a.start.compareTo(b.start));
    var count = 0;
    var previousEnd = 0;
    for (final range in ranges) {
      if (range.start < 1 ||
          range.end < range.start ||
          range.end > maxNumber ||
          range.start <= previousEnd) {
        throw const FormatException('Invalid or overlapping ticket ranges');
      }
      count += range.count;
      if (count > maxTickets) {
        throw const FormatException('At most 100000 tickets are allowed');
      }
      previousEnd = range.end;
    }
    return TicketRanges._(List.unmodifiable(ranges), count);
  }
}
