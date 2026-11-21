import 'package:flutter/material.dart';

import '../../../../core/domain/time/duration_format.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/subject.dart';
import '../../domain/subject_color.dart';

/// One subject row in Plan Detail (UI spec §5.10).
///
/// Shows the display color dot (inherited from the plan unless the subject
/// overrides it), the name, the archived label when archived, and a
/// placeholder time. The placeholder total is `0m` until T-32 wires real
/// totals.
class SubjectListTile extends StatelessWidget {
  const SubjectListTile({
    super.key,
    required this.subject,
    required this.planColor,
    this.onTap,
  });

  /// The subject this row represents.
  final Subject subject;

  /// The parent plan's ARGB color integer.
  final int planColor;

  /// Called when the row is tapped.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final displayColor = subjectDisplayColor(planColor, subject.color);

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: kMinTouchTarget),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          key: const Key('subject_color_dot'),
          width: kSpace12,
          height: kSpace12,
          decoration: BoxDecoration(
            color: Color(displayColor),
            shape: BoxShape.circle,
          ),
        ),
        title: Text(
          subject.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyMedium,
        ),
        subtitle: subject.isArchived
            ? Text(
                'Archived',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            : null,
        trailing: Text(
          formatDurationShort(Duration.zero),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
