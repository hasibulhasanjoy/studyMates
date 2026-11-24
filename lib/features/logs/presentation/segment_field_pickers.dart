import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Opens a date-only picker for one segment field.
typedef DateFieldPicker =
    Future<DateTime?> Function(BuildContext context, DateTime initial);

/// Opens a time-only picker for one segment field.
typedef TimeFieldPicker =
    Future<TimeOfDay?> Function(BuildContext context, TimeOfDay initial);

/// The date picker used by the segment edit sheet (decision D19).
///
/// Tests override this provider to return a fixed date without driving the
/// real dialog; the production value is [showDateFieldPicker].
final dateFieldPickerProvider = Provider<DateFieldPicker>(
  (Ref ref) => showDateFieldPicker,
);

/// The time picker used by the segment edit sheet (decision D19).
final timeFieldPickerProvider = Provider<TimeFieldPicker>(
  (Ref ref) => showTimeFieldPicker,
);

/// Shows the Material date picker with the app's testable date bounds.
Future<DateTime?> showDateFieldPicker(
  BuildContext context,
  DateTime initial,
) {
  return showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(2000),
    lastDate: DateTime(2100, 12, 31),
  );
}

/// Shows the Material time picker for [initial].
Future<TimeOfDay?> showTimeFieldPicker(
  BuildContext context,
  TimeOfDay initial,
) {
  return showTimePicker(context: context, initialTime: initial);
}
