import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:studymates/core/domain/time/duration_format.dart';

/// Shown while a total is loading or failed (ticket T-32).
///
/// Never `0m`: a placeholder zero would be a lie that looks like real data.
const String kUnknownTotal = '–';

/// Formats a lifetime total for display, with [kUnknownTotal] while there is
/// no value yet.
String formatTotalMs(AsyncValue<int> total) {
  final int? milliseconds = total.value;
  if (milliseconds == null) return kUnknownTotal;
  return formatDurationShort(Duration(milliseconds: milliseconds));
}
