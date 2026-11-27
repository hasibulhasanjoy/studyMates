import 'package:flutter/material.dart';

import '../../../../core/theme/tokens.dart';
import '../../domain/settings_options.dart';
import 'settings_choice_dialog.dart';

/// A settings row whose value is picked from a fixed list of presets.
///
/// Used by the three session-handling rows (unfinished threshold, auto-stop
/// and minimum session length). Shows the stored value even when it is not one
/// of [presets] by adding it to the dialog's list.
class ValueChoiceTile extends StatelessWidget {
  const ValueChoiceTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.presets,
    required this.formatValue,
    required this.onChanged,
  });

  /// Row label (for example `Unfinished session threshold`).
  final String title;

  /// Supporting copy under the label.
  final String subtitle;

  /// The stored value, in the setting's unit.
  final int value;

  /// The values offered in the dialog.
  final List<int> presets;

  /// Formats both the trailing value and the dialog labels.
  final String Function(int value) formatValue;

  /// Called with the picked value (never with the current one).
  final ValueChanged<int> onChanged;

  Future<void> _choose(BuildContext context) async {
    final List<int> options = buildOptionList(presets, value);
    final int? chosen = await showSettingsChoiceDialog<int>(
      context: context,
      title: title,
      options: options,
      labelFor: formatValue,
      selected: value,
    );
    if (chosen != null && chosen != value) onChanged(chosen);
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      minTileHeight: kMinTouchTarget,
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: Text(formatValue(value)),
      onTap: () => _choose(context),
    );
  }
}
