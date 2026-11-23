import 'package:flutter/material.dart';

import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../../plans/domain/plan.dart';
import '../../../plans/domain/subject.dart';
import '../../../plans/domain/subject_color.dart';

/// The idle Start card: a target chip plus a Start pill.
///
/// Tapping the chip opens the Subject Picker; tapping Start calls [onStart].
/// While [isStarting] is true, the Start button is disabled.
class StartCard extends StatelessWidget {
  const StartCard({
    super.key,
    required this.plan,
    required this.subject,
    required this.onTapChip,
    required this.onStart,
    required this.isStarting,
  });

  final Plan plan;
  final Subject? subject;
  final VoidCallback onTapChip;
  final VoidCallback onStart;
  final bool isStarting;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = Color(subjectDisplayColor(plan.color, subject?.color));
    final subj = subject;
    final label = subj == null ? plan.name : '${plan.name} › ${subj.name}';

    return Container(
      padding: const EdgeInsets.all(kSpace16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(kRadiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Target chip
          InkWell(
            key: const Key('start_card_chip'),
            onTap: onTapChip,
            borderRadius: BorderRadius.circular(kMinTouchTarget / 2),
            child: Container(
              height: kMinTouchTarget,
              padding: const EdgeInsets.symmetric(horizontal: kSpace12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(kMinTouchTarget / 2),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: kSpace12,
                    height: kSpace12,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: kSpace8),
                  Text(
                    label,
                    style: AppTextStyles.label.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(width: kSpace8),
                  Icon(
                    Icons.arrow_drop_down,
                    color: theme.colorScheme.onSurfaceVariant,
                    size: kSpace24,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: kSpace16),
          // Start pill
          SizedBox(
            height: kPrimaryButtonMinHeight,
            width: double.infinity,
            child: ElevatedButton(
              onPressed: isStarting ? null : onStart,
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: theme.colorScheme.onPrimary,
                shape: const StadiumBorder(),
                elevation: 0,
              ),
              child: Text(
                'Start',
                style: AppTextStyles.label.copyWith(
                  color: theme.colorScheme.onPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
