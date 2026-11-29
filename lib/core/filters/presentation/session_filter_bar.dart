import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/tokens.dart';
import '../../../features/timer/data/timer_providers.dart';
import '../../../features/timer/presentation/providers/today_providers.dart';
import '../domain/session_filter.dart';
import 'filter_picker_sheets.dart';
import 'resolved_filter_provider.dart';
import 'session_filter_notifier.dart';

/// Opens the Log date-range picker.
///
/// Tests override this provider so they never drive the Material dialog
/// (mirrors the D19 date-field picker seam).
typedef DateRangeFilterPicker =
    Future<DateTimeRange?> Function(
      BuildContext context,
      DateTimeRange? initial,
      DateTime currentDay,
    );

/// The production date-range picker with the app's testable bounds.
Future<DateTimeRange?> showDateRangeFilterPicker(
  BuildContext context,
  DateTimeRange? initial,
  DateTime currentDay,
) {
  return showDateRangePicker(
    context: context,
    initialDateRange: initial,
    currentDate: currentDay,
    firstDate: DateTime(2000),
    lastDate: DateTime(2100, 12, 31),
    helpText: 'Filter by date',
    saveText: 'Apply',
  );
}

/// Provides [DateRangeFilterPicker]; tests replace it with a fake.
final dateRangeFilterPickerProvider = Provider<DateRangeFilterPicker>(
  (Ref ref) => showDateRangeFilterPicker,
);

/// The All / Plan / Subject (and, on the Log, Date) filter chips.
///
/// Reads the resolved filter so a stale id never shows as active and never
/// reaches the repositories. Business decisions stay in the notifier; this
/// widget only translates taps into notifier calls.
class SessionFilterBar extends ConsumerWidget {
  /// Creates the bar; [target] selects the independent Log or Stats state.
  const SessionFilterBar({
    super.key,
    required this.target,
    this.showDateRange = false,
  });

  /// Which screen's filter this bar edits.
  final FilterTarget target;

  /// Whether the Date chip is shown (Log only; Stats has no date filter).
  final bool showDateRange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ResolvedFilter resolved = ref.watch(
      resolvedFilterProvider(target),
    );
    final SessionFilter filter = resolved.effective;
    final bool planSelected = resolved.subject == null && resolved.plan != null;
    final bool subjectSelected = resolved.subject != null;
    final bool hasDates = filter.hasDateRange;

    return SingleChildScrollView(
      key: Key('filter_bar_${target.name}'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: kScreenPaddingH,
        vertical: kSpace8,
      ),
      child: Row(
        children: <Widget>[
          FilterChip(
            key: const Key('filter_chip_all'),
            label: const Text('All'),
            selected: !resolved.isFiltered,
            showCheckmark: false,
            onSelected: (_) => ref
                .read(filterProviderFor(target).notifier)
                .clearAll(),
          ),
          const SizedBox(width: kSpace8),
          _valueChip(
            context,
            key: const Key('filter_chip_plan'),
            label: planSelected ? resolved.plan!.name : 'Plan',
            selected: planSelected,
            onTap: () => _openPlanSheet(context, ref, resolved),
          ),
          const SizedBox(width: kSpace8),
          _valueChip(
            context,
            key: const Key('filter_chip_subject'),
            label: subjectSelected ? resolved.subject!.name : 'Subject',
            selected: subjectSelected,
            onTap: () => _openSubjectSheet(context, ref, resolved),
          ),
          if (showDateRange) ...[
            const SizedBox(width: kSpace8),
            _valueChip(
              context,
              key: const Key('filter_chip_date'),
              label: hasDates ? _dateLabel(filter) : 'Date',
              selected: hasDates,
              onTap: () => _openDateRangePicker(context, ref, resolved),
              onDeleted: hasDates
                  ? () => ref
                        .read(filterProviderFor(target).notifier)
                        .clearDateRange()
                  : null,
              deleteButtonTooltipMessage: 'Clear date range',
              deleteIcon: const Icon(Icons.close),
            ),
          ],
        ],
      ),
    );
  }

  /// Builds a chip that can carry a filter value (Plan, Subject or Date).
  ///
  /// When it has a value, the light theme uses the tonal "active with value"
  /// style so the filtered list is obvious. Dark mode keeps the old look.
  Widget _valueChip(
    BuildContext context, {
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
    VoidCallback? onDeleted,
    Widget? deleteIcon,
    String? deleteButtonTooltipMessage,
  }) {
    final ThemeData theme = Theme.of(context);
    final AppColors appColors = context.appColors;
    final bool tonal = selected && theme.brightness == Brightness.light;
    return FilterChip(
      key: key,
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      backgroundColor: tonal ? appColors.chipTonalFill : null,
      selectedColor: tonal ? appColors.chipTonalFill : null,
      side: tonal ? BorderSide(color: theme.colorScheme.primary) : null,
      labelStyle: tonal
          ? theme.chipTheme.labelStyle?.copyWith(
              color: appColors.chipTonalLabel,
            )
          : null,
      deleteIconColor: tonal ? appColors.chipTonalLabel : null,
      deleteIcon: deleteIcon,
      deleteButtonTooltipMessage: deleteButtonTooltipMessage,
      onDeleted: onDeleted,
      onSelected: (_) => onTap(),
    );
  }

  Future<void> _openPlanSheet(
    BuildContext context,
    WidgetRef ref,
    ResolvedFilter resolved,
  ) async {
    final FilterScopeChoice? choice = await showPlanFilterSheet(
      context,
      selectedPlanId: resolved.plan?.id,
    );
    if (!context.mounted || choice == null) return;
    _applyChoice(ref, choice);
  }

  Future<void> _openSubjectSheet(
    BuildContext context,
    WidgetRef ref,
    ResolvedFilter resolved,
  ) async {
    final FilterScopeChoice? choice = await showSubjectFilterSheet(
      context,
      selectedPlanId: resolved.plan?.id,
      selectedSubjectId: resolved.subject?.id,
    );
    if (!context.mounted || choice == null) return;
    _applyChoice(ref, choice);
  }

  void _applyChoice(WidgetRef ref, FilterScopeChoice choice) {
    final SessionFilterNotifier notifier = ref.read(
      filterProviderFor(target).notifier,
    );
    switch (choice) {
      case ClearScopeChoice():
        notifier.clearScope();
      case PlanScopeChoice(:final String planId):
        notifier.selectPlan(planId);
      case SubjectScopeChoice(:final String subjectId):
        notifier.selectSubject(subjectId);
    }
  }

  Future<void> _openDateRangePicker(
    BuildContext context,
    WidgetRef ref,
    ResolvedFilter resolved,
  ) async {
    final SessionFilter filter = resolved.effective;
    final DateTimeRange? initial = filter.hasDateRange
        ? DateTimeRange(start: filter.fromDay!, end: filter.toDay!)
        : null;
    final DateTime currentDay = ref
        .read(zoneRulesProvider)
        .toWallClock(ref.read(clockProvider)());
    final DateTimeRange? picked = await ref
        .read(dateRangeFilterPickerProvider)
        .call(context, initial, currentDay);
    if (!context.mounted || picked == null) return;
    ref
        .read(filterProviderFor(target).notifier)
        .setDateRange(picked.start, picked.end);
  }

  String _dateLabel(SessionFilter filter) {
    final DateFormat format = DateFormat('d MMM');
    final String from = format.format(filter.fromDay!);
    if (filter.fromDay == filter.toDay) return from;
    return '$from – ${format.format(filter.toDay!)}';
  }
}
