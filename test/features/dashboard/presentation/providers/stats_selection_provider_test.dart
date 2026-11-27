import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/domain/stats_range_selection.dart';
import 'package:studymates/features/dashboard/presentation/providers/stats_selection_provider.dart';
import 'package:studymates/features/settings/domain/app_settings.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';

/// 02:00 local on 10 Nov 2026: before a 04:00 day start, after midnight.
final int nowMs = DateTime(2026, 11, 10, 2).millisecondsSinceEpoch;

ProviderContainer buildContainer({
  Stream<AppSettings>? settings,
  int? clockMs,
}) {
  final ProviderContainer container = ProviderContainer(
    overrides: [
      clockProvider.overrideWithValue(() => clockMs ?? nowMs),
      appSettingsProvider.overrideWith(
        (ref) => settings ?? Stream<AppSettings>.value(AppSettings.defaults()),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('defaults to Day = today (A1, A2)', () {
    final ProviderContainer container = buildContainer();
    final StatsSelection selection = container.read(
      effectiveStatsSelectionProvider,
    );

    expect(selection.kind, StatsRangeKind.day);
    expect(selection.selectedDate, const DateOnly(2026, 11, 10));
  });

  test('next is a no-op when the range already reaches today', () {
    final ProviderContainer container = buildContainer();
    container.read(statsSelectionProvider.notifier).next();

    expect(
      container.read(statsSelectionProvider).selectedDate,
      const DateOnly(2026, 11, 10),
    );
  });

  test('previous then next returns to today', () {
    final ProviderContainer container = buildContainer();
    final StatsSelectionNotifier notifier = container.read(
      statsSelectionProvider.notifier,
    );

    notifier.previous();
    expect(
      container.read(statsSelectionProvider).selectedDate,
      const DateOnly(2026, 11, 9),
    );

    notifier.next();
    expect(
      container.read(statsSelectionProvider).selectedDate,
      const DateOnly(2026, 11, 10),
    );
  });

  test('goToToday keeps the mode and selects the current study day', () {
    final ProviderContainer container = buildContainer();
    final StatsSelectionNotifier notifier = container.read(
      statsSelectionProvider.notifier,
    );

    notifier.previous();
    notifier.previous();
    notifier.setMode(StatsRangeKind.week);
    notifier.goToToday();

    final StatsSelection selection = container.read(statsSelectionProvider);
    expect(selection.kind, StatsRangeKind.week);
    expect(selection.selectedDate, const DateOnly(2026, 11, 10));
  });

  test('switching mode keeps the selected date (A6)', () {
    final ProviderContainer container = buildContainer();
    final StatsSelectionNotifier notifier = container.read(
      statsSelectionProvider.notifier,
    );

    notifier.previous();
    notifier.setMode(StatsRangeKind.week);
    final StatsSelection selection = container.read(statsSelectionProvider);

    expect(selection.kind, StatsRangeKind.week);
    expect(selection.selectedDate, const DateOnly(2026, 11, 9));
  });

  test(
    'changing day start so today moves earlier clamps the effective selection',
    () async {
      final StreamController<AppSettings> settings =
          StreamController<AppSettings>();
      addTearDown(settings.close);
      final ProviderContainer container = buildContainer(
        settings: settings.stream,
      );
      // Keep the stream provider listened while it loads; a bare future read
      // is disposed before the first event on this Riverpod version.
      final ProviderSubscription<AsyncValue<AppSettings>> settingsSub =
          container.listen(
            appSettingsProvider,
            (_, __) {},
            fireImmediately: true,
          );
      addTearDown(settingsSub.close);
      settings.add(AppSettings.defaults());
      await container
          .read(appSettingsProvider.future)
          .timeout(const Duration(seconds: 5));
      expect(
        container.read(effectiveStatsSelectionProvider).selectedDate,
        const DateOnly(2026, 11, 10),
      );

      final Completer<StatsSelection> clamped = Completer<StatsSelection>();
      final ProviderSubscription<StatsSelection> sub = container.listen(
        effectiveStatsSelectionProvider,
        (StatsSelection? previous, StatsSelection next) {
          if (next.selectedDate == const DateOnly(2026, 11, 9) &&
              !clamped.isCompleted) {
            clamped.complete(next);
          }
        },
      );
      addTearDown(sub.close);

      settings.add(AppSettings.defaults().copyWith(dayStartMinutes: 4 * 60));
      final StatsSelection effective = await clamped.future.timeout(
        const Duration(seconds: 5),
      );

      expect(effective.kind, StatsRangeKind.day);
      expect(effective.selectedDate, const DateOnly(2026, 11, 9));
    },
    timeout: const Timeout(Duration(seconds: 20)),
  );

  test('a new container starts at today again (cold start)', () {
    final ProviderContainer first = buildContainer();
    first.read(statsSelectionProvider.notifier).previous();
    expect(
      first.read(statsSelectionProvider).selectedDate,
      const DateOnly(2026, 11, 9),
    );

    final ProviderContainer cold = buildContainer();
    expect(
      cold.read(effectiveStatsSelectionProvider).selectedDate,
      const DateOnly(2026, 11, 10),
    );
  });

  test('next moves forward from a past selection', () {
    final ProviderContainer container = buildContainer();
    final StatsSelectionNotifier notifier = container.read(
      statsSelectionProvider.notifier,
    );

    notifier.previous();
    notifier.previous();
    notifier.next();
    expect(
      container.read(statsSelectionProvider).selectedDate,
      const DateOnly(2026, 11, 9),
    );
  });
}
