import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/domain/time/duration_format.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/stats_breakdown.dart';

/// The Stats Plan → Subject breakdown (functional spec FR-DSH-12).
///
/// Plans are rows with their share of the range; tapping one expands its
/// subjects, whose percentages are shares of that plan. No subject is always
/// last in its plan and uses a neutral colour. Expansion is local UI state, so
/// a reactive data refresh keeps whichever plans the user opened.
class StatsBreakdownList extends StatefulWidget {
  /// Creates the list for [plans].
  const StatsBreakdownList({super.key, required this.plans});

  /// Ranked plan rows with their ranked subjects.
  final List<PlanBreakdown> plans;

  @override
  State<StatsBreakdownList> createState() => _StatsBreakdownListState();
}

class _StatsBreakdownListState extends State<StatsBreakdownList> {
  final Set<String> _expandedPlanIds = <String>{};

  void _toggle(String planId) {
    setState(() {
      if (!_expandedPlanIds.remove(planId)) _expandedPlanIds.add(planId);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.plans.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final PlanBreakdown plan in widget.plans) ...[
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _BreakdownRowTile(
                  row: plan.row,
                  isPlan: true,
                  isExpanded: _expandedPlanIds.contains(plan.row.id),
                  onTap: () => _toggle(plan.row.id),
                ),
                if (_expandedPlanIds.contains(plan.row.id))
                  for (final BreakdownRow subject in plan.subjects)
                    _BreakdownRowTile(row: subject, isPlan: false),
              ],
            ),
          ),
          const SizedBox(height: kSpace8),
        ],
      ],
    );
  }
}

class _BreakdownRowTile extends StatelessWidget {
  const _BreakdownRowTile({
    required this.row,
    required this.isPlan,
    this.isExpanded,
    this.onTap,
  });

  final BreakdownRow row;
  final bool isPlan;
  final bool? isExpanded;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color color = row.isNoSubject
        ? scheme.onSurfaceVariant
        : Color(row.colorValue);

    final Widget content = Padding(
      padding: EdgeInsets.fromLTRB(
        isPlan ? kSpace16 : kSpace16 + kStatsSubjectIndent,
        kStatsBreakdownRowPaddingV,
        kSpace16,
        kStatsBreakdownRowPaddingV,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                key: ValueKey<String>('stats-row-dot-${row.id}'),
                width: kStatsBreakdownDotSize,
                height: kStatsBreakdownDotSize,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: kSpace8),
              Expanded(
                child: Text(
                  row.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: isPlan
                      ? AppTextStyles.body.copyWith(fontWeight: FontWeight.w600)
                      : AppTextStyles.body,
                ),
              ),
              const SizedBox(width: kSpace8),
              Text(
                formatDurationShort(row.duration),
                style: AppTextStyles.label.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: kSpace8),
              SizedBox(
                width: kStatsPercentLabelWidth,
                child: Text(
                  row.percentLabel,
                  textAlign: TextAlign.right,
                  style: AppTextStyles.label.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (isPlan) ...[
                const SizedBox(width: kSpace4),
                Icon(
                  (isExpanded ?? false)
                      ? Symbols.expand_less
                      : Symbols.expand_more,
                  size: kStatsArrowIconSize,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ],
          ),
          const SizedBox(height: kSpace8),
          ExcludeSemantics(
            child: _PercentBar(
              rowId: row.id,
              fraction: row.fraction,
              color: color,
            ),
          ),
        ],
      ),
    );

    if (!isPlan) return content;
    return Semantics(
      button: true,
      expanded: isExpanded,
      child: InkWell(onTap: onTap, child: content),
    );
  }
}

class _PercentBar extends StatelessWidget {
  const _PercentBar({
    required this.rowId,
    required this.fraction,
    required this.color,
  });

  final String rowId;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double widthFactor = fraction.isFinite
        ? fraction.clamp(0.0, 1.0)
        : 0.0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(kStatsPercentBarHeight / 2),
      child: SizedBox(
        height: kStatsPercentBarHeight,
        child: ColoredBox(
          color: scheme.surfaceContainerHighest,
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              key: ValueKey<String>('stats-percent-bar-$rowId'),
              widthFactor: widthFactor,
              // Without a height factor the childless ColoredBox gets a loose
              // height and collapses to 0px, leaving only the empty track.
              heightFactor: 1,
              child: ColoredBox(color: color),
            ),
          ),
        ),
      ),
    );
  }
}
