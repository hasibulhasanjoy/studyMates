import 'package:intl/intl.dart';

import '../../../core/domain/time/zone_rules.dart';

/// Prefix of the pending-session banner (D5).
const String kPendingBannerPrefix = 'Unfinished session from';

/// Explicit 12-hour pattern: `EEE d MMM, h:mm a`
/// (`Tue 10 Nov, 8:00 PM`). Never use `DateFormat.jm()`, which can insert a
/// narrow no-break space in some locales and break the copy in the spec.
final DateFormat _bannerDateFormat = DateFormat('EEE d MMM, h:mm a');

/// The banner title for a session that started at [startedAtMs].
///
/// The instant is converted with the injected [zone] (never
/// `DateTime.now()`), then formatted as `Unfinished session from
/// Tue 10 Nov, 8:00 PM` (D5).
String pendingBannerTitle(int startedAtMs, ZoneRules zone) {
  final String when = _bannerDateFormat.format(zone.toWallClock(startedAtMs));
  return '$kPendingBannerPrefix $when';
}
