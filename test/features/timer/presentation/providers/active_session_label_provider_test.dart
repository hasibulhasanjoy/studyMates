import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/presentation/providers/active_session_label_provider.dart';
import 'package:studymates/features/timer/presentation/subject_picker_providers.dart';
import 'package:studymates/features/timer/presentation/timer_providers.dart';

Plan _plan({String id = 'p1', String name = 'BCS'}) => Plan(
  id: id,
  name: name,
  color: 0xFF5B5BD6,
  icon: 'book',
  isArchived: false,
  isDefault: false,
  createdAt: 0,
  updatedAt: 0,
);

Subject _subject({
  String id = 's1',
  String name = 'English',
  String planId = 'p1',
}) =>
    Subject(
      id: id,
      planId: planId,
      name: name,
      color: null,
      isArchived: false,
      createdAt: 0,
      updatedAt: 0,
    );

Session _session({
  String planId = 'p1',
  String? subjectId,
  SessionStatus status = SessionStatus.running,
}) =>
    Session(
      id: 'session',
      planId: planId,
      subjectId: subjectId,
      startedAt: 1000,
      endedAt: null,
      status: status,
      source: SessionSource.timer,
      note: null,
      needsReview: false,
      createdAt: 1000,
      updatedAt: 1000,
      segments: const [],
    );

/// Lets the overridden streams emit once so the derived provider settles.
Future<void> _settle(ProviderContainer container) async {
  container.listen(activeSessionProvider, (_, __) {});
  container.listen(pickerPlansProvider, (_, __) {});
  container.listen(pickerSubjectsProvider, (_, __) {});
  await container.read(activeSessionProvider.future);
  await container.read(pickerPlansProvider.future);
  await container.read(pickerSubjectsProvider.future);
}

void main() {
  group('activeSessionLabelProvider', () {
    late ProviderContainer container;

    tearDown(() => container.dispose());

    testWidgets('plan only when there is no subject', (tester) async {
      container = ProviderContainer(
        overrides: [
          activeSessionProvider.overrideWith((_) => Stream.value(_session())),
          pickerPlansProvider.overrideWith((_) => Stream.value([_plan()])),
          pickerSubjectsProvider.overrideWith((_) => Stream.value([])),
        ],
      );
      await _settle(container);

      final label = container.read(activeSessionLabelProvider);
      expect(label, isNotNull);
      expect(label!.planName, 'BCS');
      expect(label.subjectName, isNull);
    });

    testWidgets('plan › subject when a subject is set', (tester) async {
      container = ProviderContainer(
        overrides: [
          activeSessionProvider.overrideWith(
            (_) => Stream.value(_session(subjectId: 's1')),
          ),
          pickerPlansProvider.overrideWith((_) => Stream.value([_plan()])),
          pickerSubjectsProvider.overrideWith((_) => Stream.value([_subject()])),
        ],
      );
      await _settle(container);

      final label = container.read(activeSessionLabelProvider);
      expect(label, isNotNull);
      expect(label!.planName, 'BCS');
      expect(label.subjectName, 'English');
    });

    testWidgets('null when there is no active session', (tester) async {
      container = ProviderContainer(
        overrides: [
          activeSessionProvider.overrideWith((_) => Stream.value(null)),
          pickerPlansProvider.overrideWith((_) => Stream.value([_plan()])),
          pickerSubjectsProvider.overrideWith((_) => Stream.value([])),
        ],
      );

      expect(container.read(activeSessionLabelProvider), isNull);
    });

    testWidgets('null while plans are loading', (tester) async {
      container = ProviderContainer(
        overrides: [
          activeSessionProvider.overrideWith((_) => Stream.value(_session())),
          pickerPlansProvider.overrideWith((_) => const Stream.empty()),
          pickerSubjectsProvider.overrideWith((_) => Stream.value([])),
        ],
      );

      expect(container.read(activeSessionLabelProvider), isNull);
    });

    testWidgets('reacts to plan and subject renames', (tester) async {
      final plansController = StreamController<List<Plan>>();
      final subjectsController = StreamController<List<Subject>>();

      container = ProviderContainer(
        overrides: [
          activeSessionProvider.overrideWith(
            (_) => Stream.value(_session(subjectId: 's1')),
          ),
          pickerPlansProvider.overrideWith((_) => plansController.stream),
          pickerSubjectsProvider.overrideWith((_) => subjectsController.stream),
        ],
      );

      plansController.add([_plan(name: 'BCS')]);
      subjectsController.add([_subject(name: 'English')]);
      await _settle(container);

      expect(container.read(activeSessionLabelProvider), equals(
        ActiveSessionLabel(planName: 'BCS', subjectName: 'English'),
      ));

      plansController.add([_plan(name: 'Renamed')]);
      subjectsController.add([_subject(name: 'Renamed subject')]);
      await Future<void>.value();

      expect(container.read(activeSessionLabelProvider), equals(
        ActiveSessionLabel(planName: 'Renamed', subjectName: 'Renamed subject'),
      ));

      await plansController.close();
      await subjectsController.close();
    });

    testWidgets('null when the plans stream errors', (tester) async {
      container = ProviderContainer(
        overrides: [
          activeSessionProvider.overrideWith((_) => Stream.value(_session())),
          pickerPlansProvider.overrideWith((_) => Stream<List<Plan>>.error(Exception('boom'))),
          pickerSubjectsProvider.overrideWith((_) => Stream.value([])),
        ],
      );

      expect(container.read(activeSessionLabelProvider), isNull);
    });
  });
}
