import 'package:flutter/material.dart';

import '../../../../core/theme/tokens.dart';

/// Opens a single-choice settings dialog and returns the chosen value.
///
/// The dialog shows [options] in the given order, marks [selected] with a
/// check and a highlighted row, saves on tap (the returned future completes
/// with the option) and returns `null` when the user cancels, presses back or
/// taps outside. Every row keeps a 48 dp touch target even when the platform
/// font scale grows the label.
Future<T?> showSettingsChoiceDialog<T>({
  required BuildContext context,
  required String title,
  required List<T> options,
  required String Function(T value) labelFor,
  required T selected,
}) {
  return showDialog<T>(
    context: context,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: Text(title),
        contentPadding: const EdgeInsets.symmetric(vertical: kSpace8),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final T option in options)
                ListTile(
                  key: ValueKey<T>(option),
                  minTileHeight: kMinTouchTarget,
                  selected: option == selected,
                  leading: option == selected
                      ? const Icon(Icons.check_rounded)
                      : const SizedBox(width: kSpace24),
                  title: Text(labelFor(option)),
                  onTap: () => Navigator.of(dialogContext).pop(option),
                ),
            ],
          ),
        ),
      );
    },
  );
}
