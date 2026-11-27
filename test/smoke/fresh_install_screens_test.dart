@Timeout(Duration(seconds: 30))
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/widgets/empty_state_copy.dart';
import 'package:studymates/core/widgets/settings_action.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/presentation/providers/notification_permission_provider.dart';
import 'package:studymates/main.dart';

import '../helpers/fake_clock.dart';
import '../support/onboarding_test_support.dart';
import '../utils/fake_notification_gateway.dart';

/// A fresh install with onboarding already completed and no sessions.
///
/// Every tab is opened once and must show its designed empty state, never a
/// blank body, a raw exception or a leftover placeholder.
void main() {
  testWidgets('fresh install tabs and Library render their empty states', (
    WidgetTester tester,
  ) async {
    final AppDatabase db = AppDatabase(NativeDatabase.memory());
    await markOnboardingDone(db);

    final FakeClock clock = FakeClock(
      DateTime.utc(2026, 11, 12, 8).millisecondsSinceEpoch,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(clock.call),
          notificationGatewayProvider.overrideWithValue(
            FakeNotificationGateway(),
          ),
        ],
        child: const StudyMatesApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(EmptyStateCopy.todayIdle), findsOneWidget);
    expect(find.text(EmptyStateCopy.addPastSession), findsOneWidget);
    expect(tester.takeException(), isNull);

    Finder navTab(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );

    await tester.tap(navTab('Log'));
    await tester.pumpAndSettle();
    expect(find.text(EmptyStateCopy.logEmpty), findsOneWidget);
    expect(find.text(EmptyStateCopy.addSession), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.tap(navTab('Stats'));
    await tester.pumpAndSettle();
    expect(find.text(EmptyStateCopy.statsDayToday), findsOneWidget);
    expect(find.text(EmptyStateCopy.startStudying), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byType(SettingsAction));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsWidgets);

    await tester.drag(
      find.byKey(const Key('settings_list')),
      const Offset(0, -800),
    );
    await tester.pump();
    await tester.tap(find.text('Manage Plans and Subjects'));
    await tester.pumpAndSettle();

    // A fresh database always has the General plan, so Library shows its card
    // rather than the no-plans empty state.
    expect(find.text('General'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 1));
    await db.close();
  });
}