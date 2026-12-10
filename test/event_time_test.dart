import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/features/events/domain/event_time.dart';

void main() {
  final zones = EventTimeZones();
  test('detects DST gaps and both offsets of repeated local times', () {
    expect(
      zones.offsets('Europe/London', DateTime.utc(2026, 3, 29, 1, 30)),
      isEmpty,
    );
    expect(zones.offsets('Europe/London', DateTime.utc(2026, 10, 25, 1, 30)), [
      0,
      const Duration(hours: 1).inMilliseconds,
    ]);
  });
  test('compares the date in the event zone and ignores start time', () {
    final now = DateTime.utc(2026, 1, 2, 1);
    expect(
      zones.isCurrentOrFutureDate(
        'America/Los_Angeles',
        DateTime(2026, 1, 1),
        now,
      ),
      isTrue,
    );
    expect(
      zones.isCurrentOrFutureDate('Asia/Tokyo', DateTime(2026, 1, 1), now),
      isFalse,
    );
  });
}
