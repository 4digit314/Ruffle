import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Offline time-zone resolution. Offsets are measured in milliseconds.
final class EventTimeZones {
  EventTimeZones() {
    tzdata.initializeTimeZones();
  }

  /// Finds every instant matching the local wall time. Zero matches indicate
  /// a DST gap; two or more require an explicit offset choice. [local] must
  /// be constructed with DateTime.utc so the host zone cannot normalize it.
  List<int> offsets(String zoneId, DateTime local) {
    if (!local.isUtc) {
      throw ArgumentError('Wall time must use UTC fields');
    }
    final zone = tz.getLocation(zoneId);
    final wall = DateTime.utc(
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
      local.second,
      local.millisecond,
      local.microsecond,
    );
    final millis = wall.millisecondsSinceEpoch;
    final matches = <int>{};
    for (final candidate in zone.zones) {
      final offset = candidate.offset.inMilliseconds;
      if (zone.timeZone(millis - offset).offset.inMilliseconds == offset) {
        matches.add(offset);
      }
    }
    return matches.toList()..sort();
  }

  /// True only on the event's calendar day in its own time zone.
  bool isCurrentDate(String zoneId, DateTime date, DateTime now) {
    final localNow = tz.TZDateTime.from(now.toUtc(), tz.getLocation(zoneId));
    return date.year == localNow.year &&
        date.month == localNow.month &&
        date.day == localNow.day;
  }

  /// Eligibility is by calendar date in the event's zone, ignoring start time.
  bool isCurrentOrFutureDate(String zoneId, DateTime date, DateTime now) {
    final localNow = tz.TZDateTime.from(now.toUtc(), tz.getLocation(zoneId));
    final eventDay = DateTime.utc(date.year, date.month, date.day);
    final today = DateTime.utc(localNow.year, localNow.month, localNow.day);
    return !eventDay.isBefore(today);
  }
}
