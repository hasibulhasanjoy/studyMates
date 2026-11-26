import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/week_chart_data.dart';

/// Plan colour key under the week bar chart.
///
/// One dot-plus-name entry per plan, in stack order, wrapping onto extra
/// lines on narrow screens. Names are drawn with [RichText] so each entry can
/// use its own colour dot while still ellipsizing as a single line; the
/// semantics text is the plan name.
class WeekChartLegend extends StatelessWidget {
  /// Creates the legend for [plans].
  const WeekChartLegend({super.key, required this.plans});

  /// Plans with time this week, in stack order.
  final List<WeekChartPlan> plans;

  @override
  Widget build(BuildContext context) {
    if (plans.isEmpty) return const SizedBox.shrink();

    final Color labelColor = context.appColors.textSecondary;
    final TextScaler textScaler = MediaQuery.textScalerOf(context);

    return Wrap(
      spacing: kSpace16,
      runSpacing: kSpace8,
      children: <Widget>[
        for (final WeekChartPlan plan in plans)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                key: ValueKey<String>('week-chart-legend-dot-${plan.planId}'),
                width: kStatsBreakdownDotSize,
                height: kStatsBreakdownDotSize,
                decoration: BoxDecoration(
                  color: Color(plan.colorArgb),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: kSpace8),
              Flexible(
                child: RichText(
                  key: ValueKey<String>(
                    'week-chart-legend-name-${plan.planId}',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  softWrap: false,
                  textScaler: textScaler,
                  text: TextSpan(
                    text: plan.planName,
                    style: AppTextStyles.label.copyWith(color: labelColor),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
