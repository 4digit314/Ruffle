import 'package:characters/characters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/features/events/domain/event_draft.dart';
import 'package:ruffle/features/events/domain/event_time.dart';
import 'package:ruffle/features/events/domain/ticket_ranges.dart';

void main() {
  final zones = EventTimeZones();
  EventDraft draft({
    String name = ' Event ',
    int capacity = 0,
    int prizes = 1,
    int offset = 0,
  }) => EventDraft(
    name: name,
    organiser: ' Org ',
    description: '',
    wallTime: DateTime.utc(2026, 10, 25, 1, 30),
    zoneId: 'Europe/London',
    selectedOffset: offset,
    countryCode: 'gb',
    city: ' London ',
    guestCapacity: capacity,
    prizeCount: prizes,
    tickets: TicketRanges.fromCount(101, 100),
    zones: zones,
  );
  test('normalizes text and permits zero capacity', () {
    final value = draft();
    expect(value.name, 'Event');
    expect(value.city, 'London');
    expect(value.countryCode, 'GB');
  });
  test('rejects invalid limits and time-zone choices', () {
    expect(() => draft(name: ' '), throwsFormatException);
    expect(() => draft(capacity: 1001), throwsFormatException);
    expect(() => draft(prizes: 101), throwsFormatException);
    expect(() => draft(offset: 123), throwsFormatException);
  });
  test('counts grapheme clusters rather than code units', () {
    expect(draft(name: '👨‍👩‍👧‍👦' * 128).name.characters.length, 128);
    expect(() => draft(name: '👨‍👩‍👧‍👦' * 129), throwsFormatException);
  });
}
