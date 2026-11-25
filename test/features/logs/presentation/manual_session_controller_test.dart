@Timeout(Duration(seconds: 30))
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:studymates/features/logs/data/session_edit_providers.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/logs/domain/manual_session_draft.dart';
import 'package:studymates/features/logs/domain/session_edit_repository.dart';
import 'package:studymates/features/logs/presentation/manual_session_providers.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/plan_repository.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/plans/domain/subject_repository.dart';
import 'package:studymates/features/plans/presentation/providers/library_providers.dart';
import 'package:studymates/features/settings/domain/app_settings.dart';
import 'package:studymates/features/settings/domain/app_theme_mode.dart';
import 'package:studymates/features/settings/domain/settings_repository.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/subject_selection.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../helpers/fake_clock.dart';
import '../../../support/tz_zone_rules.dart';

class MockSessionEditRepository extends Mock implements SessionEditRepository {}

class MockPlanRepository extends Mock implements PlanRepository {}

class MockSubjectRepository extends Mock implements SubjectRepository {}

class MockSettingsRepository extends Mock implements SettingsRepository {}

int ms(int hour, int minute) =>
    DateTime.utc(2026, 11, 10, hour, minute).millisecondsSinceEpoch;

Plan plan({
  String id = 'p1',
  String name = 'General',
  bool isDefault = true,
  bool isArchived = false,
}) => Plan(
  id: id,
  name: name,
  color: 0xFF5B5BD6,
  icon: 'book',
  isArchived: isArchived,
  isDefault: isDefault,
  createdAt: 0,
  updatedAt: 0,
);

Subject subject({
  String id = 'sub1',
  String planId = 'p1',
  String name = 'English',
  bool isArchived = false,
}) => Subject(
  id: id,
  planId: planId,
  name: name,
  color: null,
  isArchived: isArchived,
  createdAt: 0,
  updatedAt: 0,
);

AppSettings settingsValue({String? lastPlanId, String? lastSubjectId}) {
  return AppSettings(
    dayStartMinutes: 4 * 60,
    unfinishedThresholdHours: 12,
    autoStopHours: 12,
    minSessionSeconds: 60,
    lastPlanId: lastPlanId,
    lastSubjectId: lastSubjectId,
    themeMode: AppThemeMode.system,
    keepScreenOn: true,
    onboardingDone: true,
  );
}

Session createdSession(ManualSessionDraft draft, int now) {
  return Session(
    id: 'new-session',
    planId: draft.planId,
    subjectId: draft.subjectId,
    startedAt: draft.startMs,
    endedAt: draft.endMs,
    status: SessionStatus.completed,
    source: SessionSource.manual,
    note: draft.note,
    needsReview: false,
    createdAt: now,
    updatedAt: now,
    segments: <Segment>[
      Segment(id: 'new-segment', startAt: draft.startMs, endAt: draft.endMs),
    ],
  );
}

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    registerFallbackValue(
      const ManualSessionDraft(planId: 'fallback', startMs: 0, endMs: 1),
    );
  });

  late MockSessionEditRepository edits;
  late MockPlanRepository plans;
  late MockSubjectRepository subjects;
  late MockSettingsRepository settings;
  late FakeClock clock;
  late ProviderContainer container;

  setUp(() {
    edits = MockSessionEditRepository();
    plans = MockPlanRepository();
    subjects = MockSubjectRepository();
    settings = MockSettingsRepository();
    clock = FakeClock(ms(22, 0));
    container = ProviderContainer(
      overrides: [
        sessionEditRepositoryProvider.overrideWithValue(edits),
        planRepositoryProvider.overrideWithValue(plans),
        subjectRepositoryProvider.overrideWithValue(subjects),
        settingsRepositoryProvider.overrideWithValue(settings),
        clockProvider.overrideWithValue(clock.call),
        zoneRulesProvider.overrideWithValue(TzZoneRules(tz.UTC)),
      ],
    );
    addTearDown(container.dispose);
    when(
      () => edits.createManualSession(any()),
    ).thenAnswer((Invocation call) async {
      final ManualSessionDraft draft =
          call.positionalArguments.single as ManualSessionDraft;
      return createdSession(draft, clock.now);
    });
  });

  void hold() {
    final ProviderSubscription<ManualSessionState> subscription = container
        .listen<ManualSessionState>(
          manualSessionControllerProvider,
          (ManualSessionState? previous, ManualSessionState next) {},
        );
    addTearDown(subscription.close);
  }

  ManualSessionController controllerOf() =>
      container.read(manualSessionControllerProvider.notifier);

  ManualSessionState stateOf() =>
      container.read(manualSessionControllerProvider);

  Future<ManualSessionController> load({
    AppSettings? appSettings,
    List<Plan>? planList,
    Map<String, Plan> planById = const <String, Plan>{},
    Map<String, Subject> subjectById = const <String, Subject>{},
  }) async {
    when(
      () => settings.read(),
    ).thenAnswer((_) async => appSettings ?? settingsValue());
    when(
      () => plans.listPlans(),
    ).thenAnswer((_) async => planList ?? <Plan>[plan()]);
    when(() => plans.getPlan(any())).thenAnswer((Invocation call) async {
      return planById[call.positionalArguments.single as String];
    });
    when(() => subjects.getSubject(any())).thenAnswer((
      Invocation call,
    ) async {
      return subjectById[call.positionalArguments.single as String];
    });

    hold();
    final ManualSessionController controller = controllerOf();
    await controller.load();
    return controller;
  }

  group('load defaults (decision 6)', () {
    test('last plan and matching subject are used', () async {
      final Plan last = plan(id: 'p2', name: 'BCS', isDefault: false);
      final Subject lastSubject = subject(id: 'sub2', planId: 'p2');
      await load(
        appSettings: settingsValue(lastPlanId: 'p2', lastSubjectId: 'sub2'),
        planList: <Plan>[plan(), last],
        planById: <String, Plan>{'p2': last},
        subjectById: <String, Subject>{'sub2': lastSubject},
      );

      final ManualSessionState state = stateOf();
      expect(state.status, ManualSessionStatus.ready);
      expect(state.draft!.planId, 'p2');
      expect(state.draft!.subjectId, 'sub2');
      expect(state.plan?.id, 'p2');
      expect(state.subject?.id, 'sub2');
      expect(state.draft!.endMs, ms(22, 0));
      expect(state.draft!.startMs, ms(21, 30));
      expect(state.canSave, isTrue);
      expect(state.issues, isEmpty);
    });

    test('a stale last plan falls back to the default plan', () async {
      await load(
        appSettings: settingsValue(lastPlanId: 'gone'),
        planById: const <String, Plan>{},
      );

      expect(stateOf().draft!.planId, 'p1');
      expect(stateOf().plan?.id, 'p1');
    });

    test('an archived last plan falls back to the default plan', () async {
      await load(
        appSettings: settingsValue(lastPlanId: 'p2'),
        planList: <Plan>[plan(), plan(id: 'p2', isDefault: false)],
        planById: <String, Plan>{
          'p2': plan(id: 'p2', isDefault: false, isArchived: true),
        },
      );

      expect(stateOf().draft!.planId, 'p1');
    });

    test('a last subject from another plan is dropped', () async {
      await load(
        appSettings: settingsValue(lastPlanId: 'p1', lastSubjectId: 'sub2'),
        planById: <String, Plan>{'p1': plan()},
        subjectById: <String, Subject>{
          'sub2': subject(id: 'sub2', planId: 'p2'),
        },
      );

      expect(stateOf().draft!.subjectId, isNull);
      expect(stateOf().subject, isNull);
    });

    test('seconds are floored out of the default range', () async {
      clock.now = ms(22, 0) + 42 * 1000 + 999;
      await load();

      expect(stateOf().draft!.endMs, ms(22, 0));
      expect(stateOf().draft!.startMs, ms(21, 30));
    });

    test('no plans is an error state', () async {
      await load(planList: const <Plan>[]);

      expect(stateOf().status, ManualSessionStatus.error);
      expect(stateOf().errorMessage, isNotNull);
      expect(stateOf().canSave, isFalse);
    });

    test('a read failure is an error state', () async {
      when(() => settings.read()).thenThrow(Exception('boom'));
      hold();
      final ManualSessionController controller = controllerOf();
      await controller.load();

      expect(stateOf().status, ManualSessionStatus.error);
      expect(stateOf().errorMessage, 'Could not open the add form. Try again.');
    });
  });

  group('live validation', () {
    test('an end before the start is E_END_BEFORE_START and blocks save',
        () async {
      final ManualSessionController controller = await load();

      controller.updateSegment(startMs: ms(21, 0), endMs: ms(20, 0));

      final ManualSessionState state = stateOf();
      expect(state.draft!.startMs, ms(21, 0));
      expect(state.issues.single.code, ValidationCode.eEndBeforeStart.code);
      expect(state.issues.single.message, 'End time must be after start time.');
      expect(state.canSave, isFalse);
    });

    test('fixing the range clears the issue', () async {
      final ManualSessionController controller = await load();
      controller.updateSegment(startMs: ms(21, 0), endMs: ms(20, 0));

      controller.updateSegment(startMs: ms(20, 0), endMs: ms(21, 0));

      expect(stateOf().issues, isEmpty);
      expect(stateOf().canSave, isTrue);
    });

    test('an end after now is E_FUTURE and blocks save', () async {
      final ManualSessionController controller = await load();

      controller.updateSegment(startMs: ms(21, 30), endMs: ms(22, 30));

      expect(stateOf().issues.single.code, ValidationCode.eFuture.code);
      expect(stateOf().canSave, isFalse);
    });

    test('a note over 280 runes blocks save', () async {
      final ManualSessionController controller = await load();

      controller.setNote('a' * 281);

      expect(stateOf().issues.single.code, ValidationCode.eNoteTooLong.code);
      expect(stateOf().canSave, isFalse);
    });
  });

  group('save', () {
    test('normalizes the draft and passes it to the repository once',
        () async {
      clock.now = ms(22, 0) + 12 * 1000;
      final ManualSessionController controller = await load();
      controller.updateSegment(
        startMs: ms(20, 0) + 42 * 1000 + 999,
        endMs: ms(21, 0) + 59 * 1000 + 321,
      );
      controller.setNote('  read  ');
      late ManualSessionDraft sent;
      when(
        () => edits.createManualSession(any()),
      ).thenAnswer((Invocation call) async {
        sent = call.positionalArguments.single as ManualSessionDraft;
        return createdSession(sent, clock.now);
      });

      await controller.save();

      expect(sent.startMs, ms(20, 0));
      expect(sent.endMs, ms(21, 0));
      expect(sent.note, 'read');
      expect(stateOf().status, ManualSessionStatus.saved);
      expect(stateOf().isSaving, isFalse);
      verify(() => edits.createManualSession(any())).called(1);
    });

    test('double tap calls the repository only once', () async {
      final ManualSessionController controller = await load();
      final Completer<Session> pending = Completer<Session>();
      int calls = 0;
      when(() => edits.createManualSession(any())).thenAnswer((
        Invocation call,
      ) {
        calls += 1;
        return pending.future;
      });

      final Future<void> first = controller.save();
      final Future<void> second = controller.save();
      pending.complete(
        createdSession(stateOf().draft!, clock.now),
      );
      await Future.wait(<Future<void>>[first, second]);

      expect(calls, 1);
      expect(stateOf().status, ManualSessionStatus.saved);
    });

    test('an overlap rejection shows the spec message and stays', () async {
      final ManualSessionController controller = await load();
      when(() => edits.createManualSession(any())).thenThrow(
        const SessionEditException(
          ValidationCode.eOverlap,
          conflict: OccupiedRange(
            sessionId: 'other',
            startedAt: 0,
            endedAt: 0,
          ),
        ),
      );

      await controller.save();

      expect(stateOf().status, ManualSessionStatus.ready);
      expect(stateOf().isSaving, isFalse);
      expect(stateOf().issues.single.code, ValidationCode.eOverlap.code);
      expect(stateOf().canSave, isFalse);
    });

    test('the overlap message uses the conflict wall clock', () async {
      final ManualSessionController controller = await load();
      when(() => edits.createManualSession(any())).thenThrow(
        SessionEditException(
          ValidationCode.eOverlap,
          conflict: OccupiedRange(
            sessionId: 'other',
            startedAt: ms(9, 0),
            endedAt: ms(10, 0),
          ),
        ),
      );

      await controller.save();

      expect(
        stateOf().issues.single.message,
        'This overlaps your session on Tue 10 Nov, 9:00 AM-10:00 AM.',
      );
    });

    test('changing the range clears a stale overlap issue', () async {
      final ManualSessionController controller = await load();
      when(() => edits.createManualSession(any())).thenThrow(
        const SessionEditException(ValidationCode.eOverlap),
      );
      await controller.save();

      controller.updateSegment(startMs: ms(20, 0), endMs: ms(21, 0));

      expect(stateOf().issues, isEmpty);
      expect(stateOf().canSave, isTrue);
    });

    test('a generic failure shows an error and keeps the form', () async {
      final ManualSessionController controller = await load();
      when(
        () => edits.createManualSession(any()),
      ).thenThrow(Exception('disk'));

      await controller.save();

      expect(
        stateOf().errorMessage,
        'Could not save this session. Try again.',
      );
      expect(stateOf().status, ManualSessionStatus.ready);
      expect(stateOf().isSaving, isFalse);
    });
  });

  group('plan and subject changes', () {
    test('picking a plan with a subject from another plan clears it', () async {
      final ManualSessionController controller = await load(
        appSettings: settingsValue(lastPlanId: 'p1', lastSubjectId: 'sub1'),
        planById: <String, Plan>{
          'p1': plan(),
          'p2': plan(id: 'p2', name: 'BCS', isDefault: false),
        },
        subjectById: <String, Subject>{'sub1': subject(planId: 'p1')},
      );

      await controller.setSubjectSelection(
        const SubjectSelection(planId: 'p2', subjectId: 'sub1'),
      );

      expect(stateOf().draft!.planId, 'p2');
      expect(stateOf().draft!.subjectId, isNull);
      expect(stateOf().plan?.id, 'p2');
      expect(stateOf().subject, isNull);
    });

    test('setPlan clears a subject that belongs to the old plan', () async {
      final ManualSessionController controller = await load(
        appSettings: settingsValue(lastPlanId: 'p1', lastSubjectId: 'sub1'),
        planById: <String, Plan>{
          'p1': plan(),
          'p2': plan(id: 'p2', name: 'BCS', isDefault: false),
        },
        subjectById: <String, Subject>{'sub1': subject(planId: 'p1')},
      );
      expect(stateOf().subject?.id, 'sub1');

      await controller.setPlan('p2');

      expect(stateOf().draft!.planId, 'p2');
      expect(stateOf().draft!.subjectId, isNull);
      expect(stateOf().subject, isNull);
    });

    test('picking No subject clears the subject', () async {
      final ManualSessionController controller = await load(
        appSettings: settingsValue(lastPlanId: 'p1', lastSubjectId: 'sub1'),
        planById: <String, Plan>{'p1': plan()},
        subjectById: <String, Subject>{'sub1': subject()},
      );

      await controller.setSubjectSelection(
        const SubjectSelection(planId: 'p1'),
      );

      expect(stateOf().draft!.subjectId, isNull);
      expect(stateOf().subject, isNull);
    });
  });
}
