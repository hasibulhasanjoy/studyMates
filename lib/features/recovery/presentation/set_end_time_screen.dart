import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/domain/time/date_only.dart';
import '../../../core/domain/time/duration_format.dart';
import '../../../core/domain/time/zone_rules.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/text_styles.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/time/clock.dart';
import '../../logs/presentation/log_formatters.dart';
import '../../logs/presentation/session_detail_formatters.dart';
import '../../plans/domain/subject_color.dart';
import '../../settings/presentation/settings_providers.dart';
import '../../timer/data/timer_providers.dart';
import '../domain/recovery_repository.dart';
import '../../timer/domain/session.dart';
import '../../timer/domain/session_duration.dart';
import '../../timer/presentation/providers/today_providers.dart';
import 'end_time_field_pickers.dart';
import 'providers/recovery_providers.dart';

/// Screen title (UI spec §2.2).
const String kSetEndTimeTitle = 'Set end time';

/// Explanation shown for a forgotten RUNNING session.
const String kRunningEndExplanation =
    'This session was never stopped. When did you actually finish?';

/// Explanation shown for a forgotten PAUSED session.
const String kPausedEndExplanation =
    'You paused this session and never finished it.';

/// One-tap action for a PAUSED session.
const String kFinishSessionLabel = 'Finish session';

/// Primary action label.
const String kSaveEndTimeLabel = 'Save';

/// Label used while a save or discard is running.
const String kSavingEndTimeLabel = 'Saving…';

/// Destructive action label.
const String kDiscardSessionLabel = 'Discard session';

/// Discard confirmation title.
const String kDiscardSessionTitle = 'Discard this session?';

/// Discard confirmation body.
const String kDiscardSessionMessage = 'Its time will not be counted.';

/// Discard confirmation action.
const String kDiscardConfirmLabel = 'Discard';

/// Confirmation cancel action.
const String kDiscardCancelLabel = 'Cancel';

/// Calm warning when the previewed session is unusually long.
const String kLongSessionHint = "That's a long session. Check the end time.";

/// Success snackbar prefix.
const String kSessionFinishedMessage = 'Session finished';

/// Discard snackbar.
const String kSessionDiscardedMessage = 'Session discarded';

/// Retry action for a failed session stream.
const String kSetEndTimeRetryLabel = 'Try again';

/// Back action on the unavailable and error states.
const String kSetEndTimeBackLabel = 'Back';

/// Separator between the success prefix and the duration.
const String kEndTimeSeparator = '\u00B7';

/// Key of the date picker row.
const Key kSetEndTimeDateKey = ValueKey<String>('end-time-date');

/// Key of the time picker row.
const Key kSetEndTimeTimeKey = ValueKey<String>('end-time-time');

/// Key of the Save action.
const Key kSetEndTimeSaveKey = ValueKey<String>('end-time-save');

/// Key of the Discard action.
const Key kSetEndTimeDiscardKey = ValueKey<String>('end-time-discard');

/// Key of the one-tap Finish action.
const Key kSetEndTimeFinishKey = ValueKey<String>('end-time-finish');

/// Key of the unavailable Back action.
const Key kSetEndTimeBackKey = ValueKey<String>('end-time-back');

/// Key of the error retry action.
const Key kSetEndTimeRetryKey = ValueKey<String>('end-time-retry');

final DateFormat _endDateTimeFormat = DateFormat('EEE d MMM, h:mm a');
final DateFormat _fieldTimeFormat = DateFormat('h:mm a');

String _formatMinuteOfDay(int minuteOfDay) {
  return _fieldTimeFormat.format(
    DateTime.utc(2000, 1, 1, minuteOfDay ~/ 60, minuteOfDay % 60),
  );
}

/// The Set end time screen for one forgotten session (ticket T-25).
///
/// Pushed by the pending banner, the Log row warning and Session Detail.
/// The screen watches the session live, previews the recovered duration and
/// study day, and recovers or discards in one transaction.
class SetEndTimeScreen extends ConsumerStatefulWidget {
  /// Creates the screen for [sessionId].
  const SetEndTimeScreen({super.key, required this.sessionId});

  /// The session UUID from the route.
  final String sessionId;

  @override
  ConsumerState<SetEndTimeScreen> createState() => _SetEndTimeScreenState();
}

class _SetEndTimeScreenState extends ConsumerState<SetEndTimeScreen> {
  bool _closed = false;
  String? _lastFailure;

  SetEndTimeController get _controller =>
      ref.read(setEndTimeControllerProvider(widget.sessionId).notifier);

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final provider = setEndTimeControllerProvider(widget.sessionId);
    ref.listen<SetEndTimeState>(provider, _onStateChanged);
    final SetEndTimeState state = ref.watch(provider);

    return Scaffold(
      appBar: AppBar(
        title: Text(kSetEndTimeTitle, style: theme.textTheme.headlineSmall),
        centerTitle: false,
      ),
      body: SafeArea(child: _body(state)),
    );
  }

  Widget _body(SetEndTimeState state) {
    switch (state.status) {
      case SetEndTimeStatus.loading:
        return const Center(child: CircularProgressIndicator());
      case SetEndTimeStatus.error:
        return _ErrorState(
          message: state.errorMessage ?? kSetEndTimeLoadError,
          onRetry: _controller.retry,
        );
      case SetEndTimeStatus.unavailable:
        return _UnavailableState(onBack: _back);
      case SetEndTimeStatus.saved:
      case SetEndTimeStatus.discarded:
        // The post-frame callback pops; keep a stable frame until then.
        return const Center(child: CircularProgressIndicator());
      case SetEndTimeStatus.ready:
        break;
    }
    return _content(state);
  }

  Widget _content(SetEndTimeState state) {
    final ThemeData theme = Theme.of(context);
    final ZoneRules zone = ref.read(zoneRulesProvider);
    final int nowMs = ref.read(clockProvider)();
    final RecoverySessionDetails details = state.details!;
    final RecoveryPreview? preview = state.preview;
    final int thresholdHours = ref.watch(unfinishedThresholdHoursProvider);
    final bool longRunning =
        details.session.status == SessionStatus.running &&
        preview != null &&
        preview.isValid &&
        preview.durationMs > thresholdHours * Duration.millisecondsPerHour;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        kScreenPaddingH,
        kSpace16,
        kScreenPaddingH,
        kSpace32,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _SessionCard(details: details, zone: zone, nowMs: nowMs),
          const SizedBox(height: kSpace16),
          Text(
            details.session.status == SessionStatus.paused
                ? kPausedEndExplanation
                : kRunningEndExplanation,
            style: AppTextStyles.body.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (details.session.status == SessionStatus.paused) ...<Widget>[
            const SizedBox(height: kSpace16),
            FilledButton.tonal(
              key: kSetEndTimeFinishKey,
              onPressed: state.canSave ? _controller.finishNow : null,
              child: const Text(kFinishSessionLabel),
            ),
          ],
          const SizedBox(height: kSpace24),
          Text(
            'End time',
            style: AppTextStyles.label.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: kSpace8),
          Text(
            _endDateTimeFormat.format(zone.toWallClock(state.selectedEndAt!)),
            style: AppTextStyles.title.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: kSpace12),
          _PickerRow(
            rowKey: kSetEndTimeDateKey,
            icon: Icons.calendar_today_outlined,
            label: 'Date',
            value: formatFieldDate(
              DateOnly.fromWallClock(zone.toWallClock(state.selectedEndAt!)),
            ),
            onTap: () => _pickDate(state),
          ),
          const SizedBox(height: kSpace8),
          _PickerRow(
            rowKey: kSetEndTimeTimeKey,
            icon: Icons.schedule,
            label: 'Time',
            value: _formatMinuteOfDay(
              _selectedMinuteOfDay(state.selectedEndAt!),
            ),
            onTap: () => _pickTime(state),
          ),
          const SizedBox(height: kSpace16),
          _PreviewCard(preview: preview, longRunning: longRunning),
          const SizedBox(height: kSpace24),
          FilledButton(
            key: kSetEndTimeSaveKey,
            style: primaryActionButtonStyle(scheme: theme.colorScheme),
            onPressed: state.canSave ? _controller.save : null,
            child: Text(
              state.inFlight ? kSavingEndTimeLabel : kSaveEndTimeLabel,
            ),
          ),
          const SizedBox(height: kSpace8),
          TextButton(
            key: kSetEndTimeDiscardKey,
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
              minimumSize: const Size.fromHeight(kMinTouchTarget),
            ),
            onPressed: state.inFlight ? null : _confirmDiscard,
            child: const Text(kDiscardSessionLabel),
          ),
        ],
      ),
    );
  }

  int _selectedMinuteOfDay(int endAt) {
    final DateTime wall = ref.read(zoneRulesProvider).toWallClock(endAt);
    return wall.hour * 60 + wall.minute;
  }

  Future<void> _pickDate(SetEndTimeState state) async {
    final ZoneRules zone = ref.read(zoneRulesProvider);
    final Clock clock = ref.read(clockProvider);
    final DateTime startWall = zone.toWallClock(
      state.details!.session.startedAt,
    );
    final DateTime todayWall = zone.toWallClock(clock());
    final DateTime first = DateTime.utc(
      startWall.year,
      startWall.month,
      startWall.day,
    );
    DateTime last = DateTime.utc(
      todayWall.year,
      todayWall.month,
      todayWall.day,
    );
    if (last.isBefore(first)) last = first;
    final DateTime selectedWall = zone.toWallClock(state.selectedEndAt!);
    DateTime initial = DateTime.utc(
      selectedWall.year,
      selectedWall.month,
      selectedWall.day,
    );
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;

    final DateTime? picked = await ref.read(endTimeDatePickerProvider)(
      context,
      initial,
      first,
      last,
    );
    if (!mounted || picked == null) return;
    _controller.setDate(DateOnly.fromWallClock(picked));
  }

  Future<void> _pickTime(SetEndTimeState state) async {
    final DateTime wall = ref
        .read(zoneRulesProvider)
        .toWallClock(state.selectedEndAt!);
    final TimeOfDay? picked = await ref.read(endTimeTimePickerProvider)(
      context,
      TimeOfDay(hour: wall.hour, minute: wall.minute),
    );
    if (!mounted || picked == null) return;
    _controller.setTimeOfDay(picked.hour * 60 + picked.minute);
  }

  Future<void> _confirmDiscard() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        final ThemeData theme = Theme.of(dialogContext);
        return AlertDialog(
          title: const Text(kDiscardSessionTitle),
          content: const Text(kDiscardSessionMessage),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(kDiscardCancelLabel),
            ),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(kDiscardConfirmLabel),
            ),
          ],
        );
      },
    );
    if (!mounted || confirmed != true) return;
    await _controller.discard();
  }

  void _onStateChanged(SetEndTimeState? previous, SetEndTimeState next) {
    final String? failure = next.failureMessage;
    if (failure != null && failure != _lastFailure) {
      _lastFailure = failure;
      final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failure)));
    } else if (failure == null) {
      _lastFailure = null;
    }
    if (next.status == SetEndTimeStatus.saved ||
        next.status == SetEndTimeStatus.discarded) {
      _finish(next);
    }
  }

  void _finish(SetEndTimeState state) {
    if (_closed) return;
    _closed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
      final String message;
      if (state.status == SetEndTimeStatus.saved) {
        final RecoveryOutcome? outcome = state.outcome;
        message = outcome == null
            ? kSessionFinishedMessage
            : '$kSessionFinishedMessage $kEndTimeSeparator '
                  '${formatDurationShort(Duration(milliseconds: outcome.durationMs))}';
      } else {
        message = kSessionDiscardedMessage;
      }
      _back();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    });
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.today);
    }
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({
    required this.details,
    required this.zone,
    required this.nowMs,
  });

  final RecoverySessionDetails details;
  final ZoneRules zone;
  final int nowMs;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Session session = details.session;
    final String? subject = details.subjectName;
    final String title = subject == null || subject.isEmpty
        ? details.planName
        : '${details.planName} $kLogBreadcrumbSeparator $subject';
    final Color dot = Color(
      subjectDisplayColor(details.planColorArgb, details.subjectColorArgb),
    );
    final bool paused = session.status == SessionStatus.paused;
    final Duration studied = sessionDuration(session.segments, nowMs);

    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(kRadiusCard),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: kLogDotSize,
                  height: kLogDotSize,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
                const SizedBox(width: kSpace12),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.title.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: kSpace8),
                _StatusChip(paused: paused),
              ],
            ),
            const SizedBox(height: kSpace12),
            Text(
              'Started ${_endDateTimeFormat.format(zone.toWallClock(session.startedAt))}',
              style: AppTextStyles.label.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (paused) ...<Widget>[
              const SizedBox(height: kSpace4),
              Text(
                'Paused at ${_endTimeFormat.format(zone.toWallClock(session.segments.last.endAt!))}',
                style: AppTextStyles.label.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: kSpace4),
              Text(
                'Studied so far ${formatDurationShort(studied)}',
                style: AppTextStyles.label.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

final DateFormat _endTimeFormat = DateFormat('h:mm a');

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.paused});

  final bool paused;

  @override
  Widget build(BuildContext context) {
    final Color warning = context.appColors.warning;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kBadgePaddingH,
        vertical: kBadgePaddingV,
      ),
      decoration: ShapeDecoration(
        color: warning.withValues(alpha: kWarningBadgeBackgroundAlpha / 255),
        shape: const StadiumBorder(),
      ),
      child: Text(
        paused ? 'Paused' : 'Running',
        style: AppTextStyles.label.copyWith(color: warning),
      ),
    );
  }
}

class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.rowKey,
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final Key rowKey;
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(kRadiusCard),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: rowKey,
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: kSpace16),
        minVerticalPadding: kSpace12,
        leading: Icon(icon, color: theme.colorScheme.onSurfaceVariant),
        title: Text(
          label,
          style: AppTextStyles.body.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              value,
              style: AppTextStyles.body.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(width: kSpace4),
            Icon(
              Icons.chevron_right,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.preview, required this.longRunning});

  final RecoveryPreview? preview;
  final bool longRunning;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final RecoveryPreview? value = preview;
    if (value == null) return const SizedBox.shrink();
    final Color warning = context.appColors.warning;

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(kSpace16),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(kRadiusCard),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (!value.isValid)
              Text(
                value.errorMessage!,
                style: AppTextStyles.body.copyWith(
                  color: theme.colorScheme.error,
                ),
              )
            else ...<Widget>[
              Text(
                'Result: ${formatDurationShort(Duration(milliseconds: value.durationMs))}',
                style: AppTextStyles.title.copyWith(
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: kSpace4),
              Text(
                'Counts toward ${formatFieldDate(value.studyDay)}',
                style: AppTextStyles.label.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (longRunning) ...<Widget>[
                const SizedBox(height: kSpace8),
                Text(
                  kLongSessionHint,
                  style: AppTextStyles.body.copyWith(color: warning),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _UnavailableState extends StatelessWidget {
  const _UnavailableState({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(kSpace24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.event_busy,
              size: kSessionBannerIconSize,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: kSpace12),
            Text(
              kSetEndTimeUnavailableMessage,
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: kSpace16),
            OutlinedButton(
              key: kSetEndTimeBackKey,
              onPressed: onBack,
              child: const Text(kSetEndTimeBackLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(kSpace24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: kSpace16),
            OutlinedButton(
              key: kSetEndTimeRetryKey,
              onPressed: onRetry,
              child: const Text(kSetEndTimeRetryLabel),
            ),
          ],
        ),
      ),
    );
  }
}
