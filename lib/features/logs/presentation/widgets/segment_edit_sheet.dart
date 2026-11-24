import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/time/date_only.dart';
import '../../../../core/domain/time/zone_rules.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../../timer/domain/validation_error.dart';
import '../../../timer/presentation/providers/today_providers.dart';
import '../../domain/session_draft.dart';
import '../segment_field_pickers.dart';
import '../session_detail_formatters.dart';

/// Key of the start-date field.
const Key kSegmentStartDateKey = ValueKey<String>('segment-start-date');

/// Key of the start-time field.
const Key kSegmentStartTimeKey = ValueKey<String>('segment-start-time');

/// Key of the end-date field.
const Key kSegmentEndDateKey = ValueKey<String>('segment-end-date');

/// Key of the end-time field.
const Key kSegmentEndTimeKey = ValueKey<String>('segment-end-time');

/// Key of the Done action.
const Key kSegmentDoneKey = ValueKey<String>('segment-done');

/// Key of the Cancel action.
const Key kSegmentCancelKey = ValueKey<String>('segment-cancel');

/// Opens the segment editor and returns the edited segment, or null.
Future<DraftSegment?> showSegmentEditSheet(
  BuildContext context, {
  required DraftSegment segment,
}) {
  return showModalBottomSheet<DraftSegment>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(kRadiusBottomSheet),
      ),
    ),
    builder: (BuildContext context) => SegmentEditSheet(segment: segment),
  );
}

/// Edits one segment's start and end with date and time pickers.
///
/// Every change is minute precision: the pickers only choose a date or a
/// time, and [ZoneRules.fromWallClock] rebuilds the instant, so seconds and
/// milliseconds are always zero (decision D4).
class SegmentEditSheet extends ConsumerStatefulWidget {
  /// Creates the sheet for [segment].
  const SegmentEditSheet({super.key, required this.segment});

  /// The segment being edited.
  final DraftSegment segment;

  @override
  ConsumerState<SegmentEditSheet> createState() =>
      _SegmentEditSheetState();
}

class _SegmentEditSheetState extends ConsumerState<SegmentEditSheet> {
  late final ZoneRules _zone = ref.read(zoneRulesProvider);
  late DateOnly _startDate;
  late DateOnly _endDate;
  late int _startMinute;
  late int _endMinute;

  @override
  void initState() {
    super.initState();
    final DateTime start = _zone.toWallClock(widget.segment.startMs);
    final DateTime end = _zone.toWallClock(widget.segment.endMs);
    _startDate = DateOnly.fromWallClock(start);
    _endDate = DateOnly.fromWallClock(end);
    _startMinute = start.hour * 60 + start.minute;
    _endMinute = end.hour * 60 + end.minute;
  }

  int get _startMs => _zone.fromWallClock(_startDate, _startMinute);

  int get _endMs => _zone.fromWallClock(_endDate, _endMinute);

  bool get _isValid => _endMs > _startMs;

  Future<void> _pickStartDate() async {
    final DateTime? picked = await ref.read(dateFieldPickerProvider)(
      context,
      DateTime.utc(_startDate.year, _startDate.month, _startDate.day),
    );
    if (!mounted || picked == null) return;
    setState(() => _startDate = DateOnly.fromWallClock(picked));
  }

  Future<void> _pickEndDate() async {
    final DateTime? picked = await ref.read(dateFieldPickerProvider)(
      context,
      DateTime.utc(_endDate.year, _endDate.month, _endDate.day),
    );
    if (!mounted || picked == null) return;
    setState(() => _endDate = DateOnly.fromWallClock(picked));
  }

  Future<void> _pickStartTime() async {
    final TimeOfDay? picked = await ref.read(timeFieldPickerProvider)(
      context,
      TimeOfDay(hour: _startMinute ~/ 60, minute: _startMinute % 60),
    );
    if (!mounted || picked == null) return;
    setState(() => _startMinute = picked.hour * 60 + picked.minute);
  }

  Future<void> _pickEndTime() async {
    final TimeOfDay? picked = await ref.read(timeFieldPickerProvider)(
      context,
      TimeOfDay(hour: _endMinute ~/ 60, minute: _endMinute % 60),
    );
    if (!mounted || picked == null) return;
    setState(() => _endMinute = picked.hour * 60 + picked.minute);
  }

  void _submit() {
    if (!_isValid) return;
    Navigator.of(context).pop(
      widget.segment.copyWith(startMs: _startMs, endMs: _endMs),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String endError = ValidationCode.eEndBeforeStart.template;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          kScreenPaddingH,
          kSpace8,
          kScreenPaddingH,
          kSpace24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'Edit segment',
              style: AppTextStyles.title.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: kSessionSheetFieldGap),
            Text(
              'Start',
              style: AppTextStyles.label.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: kSpace8),
            Row(
              children: <Widget>[
                Expanded(
                  child: _PickerField(
                    fieldKey: kSegmentStartDateKey,
                    icon: Icons.calendar_today_outlined,
                    label: 'Date',
                    value: formatFieldDate(_startDate),
                    onTap: _pickStartDate,
                  ),
                ),
                const SizedBox(width: kSpace8),
                Expanded(
                  child: _PickerField(
                    fieldKey: kSegmentStartTimeKey,
                    icon: Icons.schedule,
                    label: 'Time',
                    value: formatFieldTime(_startMinute),
                    onTap: _pickStartTime,
                  ),
                ),
              ],
            ),
            const SizedBox(height: kSessionSheetFieldGap),
            Text(
              'End',
              style: AppTextStyles.label.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: kSpace8),
            Row(
              children: <Widget>[
                Expanded(
                  child: _PickerField(
                    fieldKey: kSegmentEndDateKey,
                    icon: Icons.calendar_today_outlined,
                    label: 'Date',
                    value: formatFieldDate(_endDate),
                    onTap: _pickEndDate,
                  ),
                ),
                const SizedBox(width: kSpace8),
                Expanded(
                  child: _PickerField(
                    fieldKey: kSegmentEndTimeKey,
                    icon: Icons.schedule,
                    label: 'Time',
                    value: formatFieldTime(_endMinute),
                    onTap: _pickEndTime,
                  ),
                ),
              ],
            ),
            if (!_isValid) ...<Widget>[
              const SizedBox(height: kSpace8),
              Text(
                endError,
                style: AppTextStyles.label.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: kSpace24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: kMinTouchTarget,
                  ),
                  child: TextButton(
                    key: kSegmentCancelKey,
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: kSpace8),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: kMinTouchTarget,
                  ),
                  child: FilledButton(
                    key: kSegmentDoneKey,
                    onPressed: _isValid ? _submit : null,
                    child: const Text('Done'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.fieldKey,
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final Key fieldKey;
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Material(
      key: fieldKey,
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(kRadiusButton),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: kMinTouchTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: kSpace12,
              vertical: kSpace8,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        label,
                        style: AppTextStyles.label.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.body.copyWith(
                          color: theme.colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  icon,
                  size: kSpace16,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
