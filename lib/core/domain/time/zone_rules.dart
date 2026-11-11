import 'date_only.dart';

/// Local-time conversion rules for one time zone (spec §11, A3).
///
/// Dart has no timezone database: it only offers "device local" and UTC. All
/// local-time conversion in the domain therefore goes through this interface
/// so that non-UTC zones and daylight-saving days stay testable with pure
/// Dart. The app uses [DeviceZone]; tests may use a tz-database-backed
/// implementation.
abstract interface class ZoneRules {
  /// Wall-clock fields (year..millisecond) of [utcMs] in this zone, carried
  /// in a [DateTime] with `isUtc == true`. The instant it represents is
  /// meaningless; only its calendar fields are used.
  DateTime toWallClock(int utcMs);

  /// The instant (UTC epoch milliseconds) for local [date] at
  /// [minuteOfDay] (0-1439) in this zone.
  ///
  /// Nonexistent local times (a daylight-saving gap) resolve forward.
  int fromWallClock(DateOnly date, int minuteOfDay);
}

/// The device's current local zone, used by the app at runtime.
final class DeviceZone implements ZoneRules {
  const DeviceZone();

  @override
  DateTime toWallClock(int utcMs) {
    final DateTime local = DateTime.fromMillisecondsSinceEpoch(
      utcMs,
    ); // local wall clock
    // Rebuild the same fields in a UTC carrier so downstream code can do
    // plain Duration arithmetic on them without DST surprises.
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
    // Interpreted in the device local zone; a DST gap resolves forward.
    return DateTime(
      date.year,
      date.month,
      date.day,
      minuteOfDay ~/ 60,
      minuteOfDay % 60,
    ).millisecondsSinceEpoch;
  }
}
