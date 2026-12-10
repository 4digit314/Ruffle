import 'package:characters/characters.dart';

import 'event_time.dart';
import 'ticket_ranges.dart';

/// A fully validated event configuration. The wall time is represented by UTC
/// fields to avoid normalization by the device's own time zone.
final class EventDraft {
  EventDraft({
    required String name,
    required String organiser,
    required String description,
    required this.wallTime,
    required this.zoneId,
    required this.selectedOffset,
    required String countryCode,
    required String city,
    required this.guestCapacity,
    required this.prizeCount,
    required this.tickets,
    required EventTimeZones zones,
  }) : name = name.trim(),
       organiser = organiser.trim(),
       description = description.trim(),
       countryCode = countryCode.trim().toUpperCase(),
       city = city.trim() {
    if (!wallTime.isUtc ||
        wallTime.second != 0 ||
        wallTime.millisecond != 0 ||
        wallTime.microsecond != 0) {
      throw const FormatException('Enter a valid date and time');
    }
    if (this.name.isEmpty ||
        this.name.characters.length > 128 ||
        this.organiser.isEmpty ||
        this.organiser.characters.length > 128 ||
        this.description.characters.length > 128) {
      throw const FormatException(
        'Check event name, organiser and description',
      );
    }
    if (!RegExp(r'^[A-Z]{2}$').hasMatch(this.countryCode) ||
        this.city.isEmpty ||
        this.city.characters.length > 128) {
      throw const FormatException('Enter a country code and city');
    }
    if (guestCapacity < 0 ||
        guestCapacity > 1000 ||
        prizeCount < 1 ||
        prizeCount > 1000 ||
        prizeCount > tickets.count) {
      throw const FormatException('Check guest capacity and prize count');
    }
    final offsets = zones.offsets(zoneId, wallTime);
    if (!offsets.contains(selectedOffset)) {
      throw const FormatException('Select a valid time and UTC offset');
    }
  }

  final String name;
  final String organiser;
  final String description;
  final DateTime wallTime;
  final String zoneId;
  final int selectedOffset;
  final String countryCode;
  final String city;
  final int guestCapacity;
  final int prizeCount;
  final TicketRanges tickets;
}
