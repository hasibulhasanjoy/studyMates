import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';

/// A [ZoneRules] backed by `package:timezone`, for tests only.
///
/// Call `tz.initializeTimeZones()` (or `initializeData`) once in `setUpAll`
/// before constructing instances.
final class TzZoneRules implements ZoneRules {
  const TzZoneRules(this.location);

  final tz.Location location;

  @override
  DateTime toWallClock(int utcMs) {
    final tz.TZDateTime local = tz.TZDateTime.fromMillisecondsSinceEpoch(
      location,
      utcMs,
    );
    // Carry the wall-clock fields in a UTC DateTime, like [DeviceZone].
    return DateTime.utc(
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
      local.second,
      local.millisecond,
    );
  }

  @override
  int fromWallClock(DateOnly date, int minuteOfDay) {
    assert(minuteOfDay >= 0 && minuteOfDay <= 1439, 'minuteOfDay out of range');
    // Nonexistent local times (DST gap) resolve forward per TZDateTime rules.
    return tz.TZDateTime(
      location,
      date.year,
      date.month,
      date.day,
      minuteOfDay ~/ 60,
      minuteOfDay % 60,
    ).millisecondsSinceEpoch;
  }
}
