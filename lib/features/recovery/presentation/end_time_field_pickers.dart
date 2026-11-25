import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Opens the end-time date picker with the session's allowed range.
typedef EndTimeDatePicker =
    Future<DateTime?> Function(
      BuildContext context,
      DateTime initial,
      DateTime firstDate,
      DateTime lastDate,
    );

/// The end-time date picker, overridable in widget tests.
final endTimeDatePickerProvider = Provider<EndTimeDatePicker>(
  (Ref ref) => showEndTimeDatePicker,
);

/// Shows a Material date picker bounded to the session's date range.
Future<DateTime?> showEndTimeDatePicker(
  BuildContext context,
  DateTime initial,
  DateTime firstDate,
  DateTime lastDate,
) {
  return showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: firstDate,
    lastDate: lastDate,
  );
}

/// The end-time clock picker, overridable in widget tests.
final endTimeTimePickerProvider = Provider<TimePicker>(
  (Ref ref) => _showEndTimePicker,
);

/// Opens the Material time picker for [initial].
typedef TimePicker = Future<TimeOfDay?> Function(
  BuildContext context,
  TimeOfDay initial,
);

Future<TimeOfDay?> _showEndTimePicker(
  BuildContext context,
  TimeOfDay initial,
) {
  return showTimePicker(context: context, initialTime: initial);
}