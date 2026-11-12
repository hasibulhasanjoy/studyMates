import 'package:flutter/material.dart';

import 'package:studymates/core/theme/tokens.dart';

/// The display names of the ten subject colors, in the same order as
/// [kSubjectColors].
///
/// Used as the [Semantics.label] of every swatch so screen readers announce
/// "Teal", "Coral", and so on.
const List<String> kSubjectColorNames = [
  'Indigo',
  'Teal',
  'Coral',
  'Amber',
  'Sky',
  'Rose',
  'Lime',
  'Violet',
  'Slate',
  'Orange',
];

/// A palette of the ten fixed subject colors.
///
/// Renders the 10 swatches from [kSubjectColors] in a wrap. The selected
/// swatch shows a check icon and a ring drawn in theme colors only; every
/// swatch is a touch target of at least 48x48 and carries a [Semantics]
/// label naming the color.
///
/// When [allowUsePlanColor] is true an extra "Use plan color" chip is shown,
/// selected when [selectedColor] is null. Tapping it calls [onUsePlanColor].
class ColorSwatchPicker extends StatelessWidget {
  const ColorSwatchPicker({
    super.key,
    required this.selectedColor,
    required this.onChange,
    this.allowUsePlanColor = false,
    this.onUsePlanColor,
  });

  /// The currently selected color, or null when the plan color is used.
  final Color? selectedColor;

  /// Called with the swatch color when a swatch is tapped.
  final ValueChanged<Color> onChange;

  /// Whether to show the "Use plan color" chip.
  final bool allowUsePlanColor;

  /// Called when the "Use plan color" chip is tapped.
  ///
  /// The chip is only shown when [allowUsePlanColor] is true; this callback is
  /// then required so the selection can be cleared (color set to null).
  final VoidCallback? onUsePlanColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final swatches = List.generate(kSubjectColors.length, (index) {
      final color = kSubjectColors[index];
      final selected =
          selectedColor != null &&
          selectedColor!.toARGB32() == color.toARGB32();
      return _Swatch(
        key: Key('color_swatch_${kSubjectColorNames[index]}'),
        color: color,
        name: kSubjectColorNames[index],
        selected: selected,
        ringColor: selected ? colorScheme.primary : colorScheme.outline,
        checkColor: colorScheme.onPrimary,
        onTap: () => onChange(color),
      );
    });

    final children = <Widget>[...swatches];
    if (allowUsePlanColor) {
      children.add(
        _UsePlanColorChip(
          key: const Key('use_plan_color_chip'),
          selected: selectedColor == null,
          onTap: onUsePlanColor,
        ),
      );
    }

    return Wrap(spacing: kSpace12, runSpacing: kSpace12, children: children);
  }
}

/// A single color swatch: a 48x48 (minimum) tappable cell of [color].
class _Swatch extends StatelessWidget {
  const _Swatch({
    super.key,
    required this.color,
    required this.name,
    required this.selected,
    required this.ringColor,
    required this.checkColor,
    required this.onTap,
  });

  final Color color;
  final String name;
  final bool selected;
  final Color ringColor;
  final Color checkColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final body = ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: kMinTouchTarget,
        maxWidth: kMinTouchTarget,
        minHeight: kMinTouchTarget,
        maxHeight: kMinTouchTarget,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              color: color,
              borderRadius: const BorderRadius.all(
                Radius.circular(kRadiusButton),
              ),
              border: selected ? Border.all(color: ringColor, width: 3) : null,
            ),
          ),
          if (selected) Icon(Icons.check, color: checkColor, size: 20),
        ],
      ),
    );

    return Semantics(
      label: name,
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(onTap: onTap, child: body),
      ),
    );
  }
}

/// The "Use plan color" chip, shown when the subject inherits its plan color.
///
/// Built as a stadium chip rather than a [FilterChip] so it does not render
/// its own checkmark, which would collide with the swatch check markers in
/// the tests.
class _UsePlanColorChip extends StatelessWidget {
  const _UsePlanColorChip({
    super.key,
    required this.selected,
    required this.onTap,
  });

  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Semantics(
      label: 'Use plan color',
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: kMinTouchTarget),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: kSpace16,
                vertical: kSpace8,
              ),
              decoration: BoxDecoration(
                color: selected
                    ? colorScheme.primaryContainer
                    : colorScheme.surfaceContainerHighest,
                borderRadius: const BorderRadius.all(
                  Radius.circular(kRadiusButton),
                ),
                border: selected
                    ? Border.all(color: colorScheme.primary, width: 2)
                    : null,
              ),
              child: Text(
                'Use plan color',
                style: TextStyle(
                  color: selected
                      ? colorScheme.onPrimaryContainer
                      : colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
