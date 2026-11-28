@Timeout(Duration(seconds: 20))
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/widgets/empty_state_copy.dart';
import 'package:studymates/features/settings/data/csv_export_service.dart';
import 'package:studymates/features/settings/domain/app_settings.dart';
import 'package:studymates/features/settings/domain/app_theme_mode.dart';
import 'package:studymates/features/settings/domain/settings_repository.dart';
import 'package:studymates/features/settings/presentation/csv_export_providers.dart';
import 'package:studymates/features/settings/presentation/providers/package_info_provider.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/settings/presentation/settings_screen.dart';
import 'package:studymates/features/settings/presentation/widgets/day_start_tile.dart';
import 'package:studymates/features/settings/presentation/widgets/notification_switch_tile.dart';
import 'package:studymates/features/settings/presentation/widgets/restore_defaults_dialog.dart';
import 'package:studymates/features/timer/domain/notification_gateway.dart';
import 'package:studymates/features/timer/presentation/providers/notification_permission_provider.dart';

class MockSettingsRepository extends Mock implements SettingsRepository {}

final class FakeCsvExporter implements CsvExporter {
  int calls = 0;
  CsvExportResult next = const CsvExportNothingToExport();

  @override
  Future<CsvExportResult> export() async {
    calls += 1;
    return next;
  }
}

const NotificationPermissionStatus android12 = NotificationPermissionStatus(
  granted: true,
  runtimePermissionApplies: false,
);
const NotificationPermissionStatus granted = NotificationPermissionStatus(
  granted: true,
  runtimePermissionApplies: true,
);
const NotificationPermissionStatus denied = NotificationPermissionStatus(
  granted: false,
  runtimePermissionApplies: true,
);

final PackageInfo testPackageInfo = PackageInfo(
  appName: 'StudyMates',
  packageName: 'com.example.studymates',
  version: '1.0.0',
  buildNumber: '1',
);

void useSurface(WidgetTester tester, {Size size = const Size(800, 2000)}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

final class SettingsHarness {
  final MockSettingsRepository repo = MockSettingsRepository();
  final FakeCsvExporter exporter = FakeCsvExporter();
  late StreamController<AppSettings> controller;
  AppSettings current = AppSettings.defaults();

  Future<void> pump(
    WidgetTester tester, {
    AppSettings? initial,
    NotificationPermissionStatus initialPermission = android12,
    AsyncValue<PackageInfo>? packageInfo,
    DayStartTimePicker? pickTime,
    GoRouter? router,
    TransitionBuilder? builder,
    bool emitInitial = true,
  }) async {
    current = initial ?? AppSettings.defaults();
    exporter.calls = 0;
    exporter.next = const CsvExportNothingToExport();
    controller = StreamController<AppSettings>.broadcast();
    addTearDown(controller.close);
    _stubWrites();

    final Widget settings = SettingsScreen(pickDayStartTime: pickTime);
    final Widget app = router == null
        ? MaterialApp(theme: lightTheme, builder: builder, home: settings)
        : MaterialApp.router(theme: lightTheme, routerConfig: router);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(repo),
          appSettingsProvider.overrideWith((ref) => controller.stream),
          notificationPermissionProvider.overrideWith(
            (ref) =>
                Stream<NotificationPermissionStatus>.value(initialPermission),
          ),
          packageInfoProvider.overrideWithValue(
            packageInfo ?? AsyncData<PackageInfo>(testPackageInfo),
          ),
          csvExportServiceProvider.overrideWithValue(exporter),
        ],
        child: app,
      ),
    );

    if (emitInitial) {
      controller.add(current);
      await tester.pump();
      await tester.pump();
    }
  }

  void emit(AppSettings next) {
    current = next;
    controller.add(next);
  }

  void emitError() {
    controller.addError(StateError('settings unavailable'));
  }

  void _stubWrites() {
    when(() => repo.setDayStartMinutes(any())).thenAnswer((_) async {});
    when(() => repo.setUnfinishedThresholdHours(any()))
        .thenAnswer((_) async {});
    when(() => repo.setAutoStopHours(any())).thenAnswer((_) async {});
    when(() => repo.setMinSessionSeconds(any())).thenAnswer((_) async {});
    when(() => repo.setThemeMode(any())).thenAnswer((_) async {});
    when(() => repo.setKeepScreenOn(any())).thenAnswer((_) async {});
    when(() => repo.setShowTimerNotification(any())).thenAnswer((_) async {});
    when(() => repo.restoreDefaults()).thenAnswer((_) async {});
  }
}

Finder notificationTile() {
  return find.descendant(
    of: find.byKey(const Key('show_timer_notification_switch')),
    matching: find.byType(SwitchListTile),
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(AppThemeMode.system);
  });

  testWidgets('shows every row in order with the exact copy', (
    WidgetTester tester,
  ) async {
    useSurface(tester);
    final SettingsHarness harness = SettingsHarness();
    await harness.pump(tester);

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Day starts at'), findsOneWidget);
    expect(find.text('12:00 AM'), findsOneWidget);
    expect(
      find.text('Sessions count toward the day they start.'),
      findsOneWidget,
    );
    expect(find.text('Theme'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    expect(find.text('Keep screen on during focus'), findsOneWidget);
    expect(find.text('Show timer notification'), findsOneWidget);
    expect(find.text(NotificationSwitchTile.normalSubtitle), findsOneWidget);
    expect(find.text('Unfinished session threshold'), findsOneWidget);
    expect(
      find.text('Ask to set an end time after this long.'),
      findsOneWidget,
    );
    expect(find.text('8 hours'), findsOneWidget);
    expect(find.text('Auto-stop'), findsOneWidget);
    expect(
      find.text(
        'Automatically end a forgotten running session after this long.',
      ),
      findsOneWidget,
    );
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('Minimum session length'), findsOneWidget);
    expect(
      find.text('Shorter sessions ask to save or discard.'),
      findsOneWidget,
    );
    expect(find.text('1 minute'), findsOneWidget);
    expect(find.text('Manage Plans and Subjects'), findsOneWidget);
    expect(find.text('Export all logs (CSV)'), findsOneWidget);
    expect(
      find.text('Share your study logs as a spreadsheet file.'),
      findsOneWidget,
    );
    expect(find.text('About'), findsOneWidget);
    expect(find.text('StudyMates'), findsOneWidget);
    expect(find.text('Version 1.0.0 (1)'), findsOneWidget);
    expect(find.text('Defaults'), findsOneWidget);
    expect(find.text('Restore default settings'), findsOneWidget);
    expect(
      find.text('Reset preferences. Your study data is not affected.'),
      findsOneWidget,
    );

    const List<String> order = <String>[
      'Day starts at',
      'Theme',
      'Keep screen on during focus',
      'Show timer notification',
      'Unfinished session threshold',
      'Auto-stop',
      'Minimum session length',
      'Manage Plans and Subjects',
      'Export all logs (CSV)',
      'About',
      'Restore default settings',
    ];
    double previous = -1;
    for (final String label in order) {
      final double y = tester.getTopLeft(find.text(label)).dy;
      expect(
        y,
        greaterThan(previous),
        reason: '$label should be below the previous row',
      );
      previous = y;
    }
  });

  testWidgets(
    'at defaults the restore tile shows the already-default snackbar',
    (WidgetTester tester) async {
      useSurface(tester);
      final SettingsHarness harness = SettingsHarness();
      await harness.pump(tester);

      await tester.tap(find.byKey(const Key('restore_defaults_tile')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.text('Settings are already at their defaults'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('restore_defaults_dialog')), findsNothing);
      verifyNever(() => harness.repo.restoreDefaults());
    },
  );

  testWidgets('a changed day start confirms, cancels and then restores', (
    WidgetTester tester,
  ) async {
    useSurface(tester);
    final SettingsHarness harness = SettingsHarness();
    await harness.pump(
      tester,
      initial: AppSettings.defaults().copyWith(dayStartMinutes: 240),
    );

    await tester.tap(find.byKey(const Key('restore_defaults_tile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('restore_defaults_dialog')), findsOneWidget);
    expect(find.text(RestoreDefaultsDialog.regroupLine), findsOneWidget);

    await tester.tap(find.byKey(const Key('restore_defaults_cancel')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    verifyNever(() => harness.repo.restoreDefaults());
    expect(find.text('Settings restored to defaults'), findsNothing);

    await tester.tap(find.byKey(const Key('restore_defaults_tile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('restore_defaults_dialog')), findsOneWidget);

    await tester.tap(find.byKey(const Key('restore_defaults_confirm')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    verify(() => harness.repo.restoreDefaults()).called(1);
    expect(find.text('Settings restored to defaults'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);

    // No other preference was written by the restore row.
    verifyNever(() => harness.repo.setDayStartMinutes(any()));
    verifyNever(() => harness.repo.setThemeMode(any()));
    verifyNever(() => harness.repo.setKeepScreenOn(any()));
    verifyNever(() => harness.repo.setShowTimerNotification(any()));
    verifyNever(() => harness.repo.setUnfinishedThresholdHours(any()));
    verifyNever(() => harness.repo.setAutoStopHours(any()));
    verifyNever(() => harness.repo.setMinSessionSeconds(any()));

    harness.emit(AppSettings.defaults());
    await tester.pump();
    expect(find.text('12:00 AM'), findsOneWidget);
  });

  testWidgets('a failing restore shows the failure snackbar', (
    WidgetTester tester,
  ) async {
    useSurface(tester);
    final SettingsHarness harness = SettingsHarness();
    await harness.pump(
      tester,
      initial: AppSettings.defaults().copyWith(themeMode: AppThemeMode.dark),
    );
    when(() => harness.repo.restoreDefaults())
        .thenThrow(StateError('database is locked'));

    await tester.tap(find.byKey(const Key('restore_defaults_tile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('restore_defaults_confirm')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text("Couldn't restore settings. Try again."), findsOneWidget);
    expect(find.text('Settings restored to defaults'), findsNothing);
  });
  testWidgets('changing the day start confirms, saves and rebuilds', (
    WidgetTester tester,
  ) async {
    useSurface(tester);
    final SettingsHarness harness = SettingsHarness();
    await harness.pump(
      tester,
      pickTime: ({required context, required initialTime}) async =>
          const TimeOfDay(hour: 4, minute: 0),
    );

    await tester.tap(find.text('Day starts at'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.text('This will regroup your existing history.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Change'));
    await tester.pump();
    verify(() => harness.repo.setDayStartMinutes(240)).called(1);

    harness.emit(harness.current.copyWith(dayStartMinutes: 240));
    await tester.pump();
    expect(find.text('4:00 AM'), findsOneWidget);
  });

  testWidgets('cancelling the day-start warning saves nothing', (
    WidgetTester tester,
  ) async {
    useSurface(tester);
    final SettingsHarness harness = SettingsHarness();
    await harness.pump(
      tester,
      pickTime: ({required context, required initialTime}) async =>
          const TimeOfDay(hour: 4, minute: 0),
    );

    await tester.tap(find.text('Day starts at'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    verifyNever(() => harness.repo.setDayStartMinutes(any()));
    expect(find.text('12:00 AM'), findsOneWidget);
  });

  testWidgets('changing the theme saves and updates the selection', (
    WidgetTester tester,
  ) async {
    useSurface(tester);
    final SettingsHarness harness = SettingsHarness();
    await harness.pump(tester);

    await tester.tap(find.text('Dark'));
    await tester.pump();
    verify(() => harness.repo.setThemeMode(AppThemeMode.dark)).called(1);

    harness.emit(harness.current.copyWith(themeMode: AppThemeMode.dark));
    await tester.pump();
    final SegmentedButton<ThemeMode> button = tester
        .widget<SegmentedButton<ThemeMode>>(
          find.byType(SegmentedButton<ThemeMode>),
        );
    expect(button.selected, <ThemeMode>{ThemeMode.dark});
  });

  testWidgets('Keep screen on saves and updates the switch', (
    WidgetTester tester,
  ) async {
    useSurface(tester);
    final SettingsHarness harness = SettingsHarness();
    await harness.pump(tester);

    await tester.tap(find.text('Keep screen on during focus'));
    await tester.pump();
    verify(() => harness.repo.setKeepScreenOn(false)).called(1);

    harness.emit(harness.current.copyWith(keepScreenOn: false));
    await tester.pump();
    final SwitchListTile tile = tester.widget<SwitchListTile>(
      find.byKey(const Key('keep_screen_on_switch')),
    );
    expect(tile.value, isFalse);
  });

  testWidgets('Show timer notification saves and updates the switch', (
    WidgetTester tester,
  ) async {
    useSurface(tester);
    final SettingsHarness harness = SettingsHarness();
    await harness.pump(tester, initialPermission: granted);

    await tester.tap(find.text('Show timer notification'));
    await tester.pump();
    verify(() => harness.repo.setShowTimerNotification(false)).called(1);

    harness.emit(harness.current.copyWith(showTimerNotification: false));
    await tester.pump();
    expect(tester.widget<SwitchListTile>(notificationTile()).value, isFalse);
  });

  testWidgets(
    'denied permission keeps the stored value and disables the switch',
    (WidgetTester tester) async {
      useSurface(tester);
      final SettingsHarness harness = SettingsHarness();
      await harness.pump(tester, initialPermission: denied);

      final SwitchListTile tile = tester.widget<SwitchListTile>(
        notificationTile(),
      );
      expect(tile.value, isTrue);
      expect(tile.onChanged, isNull);
      expect(find.text(NotificationSwitchTile.deniedSubtitle), findsOneWidget);
      expect(find.text(NotificationSwitchTile.normalSubtitle), findsNothing);

      await tester.tap(find.text('Show timer notification'));
      await tester.pump();
      verifyNever(() => harness.repo.setShowTimerNotification(any()));
    },
  );

  testWidgets('Android 12 permission does not disable the switch', (
    WidgetTester tester,
  ) async {
    useSurface(tester);
    final SettingsHarness harness = SettingsHarness();
    await harness.pump(tester, initialPermission: android12);

    expect(
      tester.widget<SwitchListTile>(notificationTile()).onChanged,
      isNotNull,
    );
    expect(find.text(NotificationSwitchTile.deniedSubtitle), findsNothing);
  });

  testWidgets('unfinished threshold saves a preset and rebuilds', (
    WidgetTester tester,
  ) async {
    useSurface(tester);
    final SettingsHarness harness = SettingsHarness();
    await harness.pump(tester);

    await tester.tap(find.text('Unfinished session threshold'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey<int>(12)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    verify(() => harness.repo.setUnfinishedThresholdHours(12)).called(1);

    harness.emit(harness.current.copyWith(unfinishedThresholdHours: 12));
    await tester.pump();
    expect(find.text('12 hours'), findsOneWidget);
  });

  testWidgets('auto-stop can be turned off from a non-default value', (
    WidgetTester tester,
  ) async {
    useSurface(tester);
    final SettingsHarness harness = SettingsHarness();
    await harness.pump(
      tester,
      initial: AppSettings.defaults().copyWith(autoStopHours: 8),
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('auto_stop_tile')),
        matching: find.text('8 hours'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Auto-stop'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey<int>(0)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    verify(() => harness.repo.setAutoStopHours(0)).called(1);

    harness.emit(harness.current.copyWith(autoStopHours: 0));
    await tester.pump();
    expect(find.text('Off'), findsOneWidget);
  });

  testWidgets('minimum session length saves seconds and formats minutes', (
    WidgetTester tester,
  ) async {
    useSurface(tester);
    final SettingsHarness harness = SettingsHarness();
    await harness.pump(tester);

    await tester.tap(find.text('Minimum session length'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey<int>(30)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    verify(() => harness.repo.setMinSessionSeconds(30)).called(1);

    harness.emit(harness.current.copyWith(minSessionSeconds: 30));
    await tester.pump();
    expect(find.text('30 seconds'), findsOneWidget);

    await tester.tap(find.text('Minimum session length'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey<int>(120)));
    await tester.pump();
    verify(() => harness.repo.setMinSessionSeconds(120)).called(1);
  });

  testWidgets('Manage Plans and Subjects opens the Library', (
    WidgetTester tester,
  ) async {
    useSurface(tester);
    final SettingsHarness harness = SettingsHarness();
    final GoRouter router = GoRouter(
      initialLocation: '/settings',
      routes: <RouteBase>[
        GoRoute(
          path: '/settings',
          builder: (BuildContext context, GoRouterState state) =>
              const SettingsScreen(),
        ),
        GoRoute(
          path: '/library',
          builder: (BuildContext context, GoRouterState state) =>
              const Scaffold(body: Text('Library destination')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await harness.pump(tester, router: router);

    await tester.tap(find.text('Manage Plans and Subjects'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Library destination'), findsOneWidget);
  });

  testWidgets(
    'Export all logs (CSV) runs the export and reports an empty one',
    (WidgetTester tester) async {
      useSurface(tester);
      final SettingsHarness harness = SettingsHarness();
      await harness.pump(tester);

      await tester.tap(find.text('Export all logs (CSV)'));
      await tester.pump();
      await tester.pump();

      expect(harness.exporter.calls, 1);
      expect(find.text(EmptyStateCopy.exportNoLogs), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 400));
    },
  );

  testWidgets('About shows no version while package info is loading', (
    WidgetTester tester,
  ) async {
    useSurface(tester);
    final SettingsHarness harness = SettingsHarness();
    await harness.pump(tester, packageInfo: const AsyncLoading<PackageInfo>());

    expect(find.text('About'), findsOneWidget);
    expect(find.text('StudyMates'), findsOneWidget);
    expect(find.textContaining('Version'), findsNothing);
  });

  testWidgets('shows a loading indicator before settings arrive', (
    WidgetTester tester,
  ) async {
    useSurface(tester);
    final SettingsHarness harness = SettingsHarness();
    await harness.pump(tester, emitInitial: false);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Day starts at'), findsNothing);
  });

  testWidgets('a settings read error offers Retry', (
    WidgetTester tester,
  ) async {
    useSurface(tester);
    final SettingsHarness harness = SettingsHarness();
    await harness.pump(tester);
    harness.emitError();
    await tester.pump();
    await tester.pump();

    expect(find.text('Could not load settings.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('lays out at 1.3x text scale without overflow', (
    WidgetTester tester,
  ) async {
    useSurface(tester, size: const Size(360, 2000));
    final SettingsHarness harness = SettingsHarness();
    await harness.pump(
      tester,
      builder: (BuildContext context, Widget? child) {
        return MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        );
      },
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Settings'), findsOneWidget);
  });
}
