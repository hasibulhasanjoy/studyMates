import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/router/app_destinations.dart';
import 'package:studymates/core/widgets/mini_timer_bar_slot.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/presentation/providers/active_session_label_provider.dart';
import 'package:studymates/features/timer/presentation/timer_providers.dart';
import 'package:studymates/features/timer/presentation/widgets/mini_timer_bar_view.dart';

Session _session({String? subjectId}) => Session(
  id: 'session',
  planId: 'p1',
  subjectId: subjectId,
  startedAt: 1000,
  endedAt: null,
  status: SessionStatus.running,
  source: SessionSource.timer,
  note: null,
  needsReview: false,
  createdAt: 1000,
  updatedAt: 1000,
  segments: const [],
);

Future<void> pumpSlot(WidgetTester tester,
    {required Stream<Session?> sessionStream}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        activeSessionProvider.overrideWith((_) => sessionStream),
        elapsedProvider.overrideWithValue(const Duration(minutes: 5)),
        activeSessionLabelProvider.overrideWithValue(
          const ActiveSessionLabel(planName: 'BCS', subjectName: 'English'),
        ),
      ],
      child: const MaterialApp(home: Scaffold(body: MiniTimerBarSlot())),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> unmountSlot(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
}

void main() {
  group('destination showsMiniTimerBar flags', () {
    test('Today does not show the bar', () {
      expect(appDestinations[0].showsMiniTimerBar, isFalse);
    });

    test('Log shows the bar', () {
      expect(appDestinations[1].showsMiniTimerBar, isTrue);
    });

    test('Stats shows the bar', () {
      expect(appDestinations[2].showsMiniTimerBar, isTrue);
    });
  });

  group('MiniTimerBarSlot', () {
    testWidgets('renders nothing when there is no active session', (
      WidgetTester tester,
    ) async {
      await pumpSlot(tester, sessionStream: Stream.value(null));

      expect(find.byType(MiniTimerBarView), findsNothing);
      expect(tester.takeException(), isNull);

      await unmountSlot(tester);
    });

    testWidgets('renders the connected bar while a session is active', (
      WidgetTester tester,
    ) async {
      await pumpSlot(tester, sessionStream: Stream.value(_session()));

      expect(find.byType(MiniTimerBarView), findsOneWidget);
      expect(find.text('BCS › English'), findsOneWidget);
      expect(find.text('00:05:00'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await unmountSlot(tester);
    });
  });
}
