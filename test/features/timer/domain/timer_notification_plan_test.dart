import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/features/timer/domain/active_session_view.dart';
import 'package:studymates/features/timer/domain/notification_constants.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/timer_notification_plan.dart';

ActiveSessionView _running({
  String planName = 'BCS',
  String? subjectName = 'English',
  int startedAt = 0,
}) {
  final Segment open = Segment(id: 's1', startAt: startedAt, endAt: null);
  return ActiveSessionView(
    status: SessionStatus.running,
    planName: planName,
    subjectName: subjectName,
    segments: [open],
  );
}

ActiveSessionView _paused() {
  return ActiveSessionView(
    status: SessionStatus.paused,
    planName: 'BCS',
    subjectName: 'English',
    segments: [
      Segment(id: 's1', startAt: 0, endAt: 40 * 60 * 1000),
      Segment(id: 's2', startAt: 50 * 60 * 1000, endAt: 80 * 60 * 1000),
    ],
  );
}

void main() {
  group('plan', () {
    test('no session → cancel', () {
      final r = plan(
        session: null,
        settingEnabled: true,
        permissionGranted: true,
        nowMs: 0,
      );
      expect(r, isA<CancelNotification>());
    });

    test('setting off with running session → cancel', () {
      final r = plan(
        session: _running(),
        settingEnabled: false,
        permissionGranted: true,
        nowMs: 0,
      );
      expect(r, isA<CancelNotification>());
    });

    test('permission denied with running session → cancel', () {
      final r = plan(
        session: _running(),
        settingEnabled: true,
        permissionGranted: false,
        nowMs: 0,
      );
      expect(r, isA<CancelNotification>());
    });

    test('RUNNING one open segment → ShowRunning with Pause+Stop', () {
      final r = plan(
        session: _running(startedAt: 0),
        settingEnabled: true,
        permissionGranted: true,
        nowMs: 70 * 60 * 1000,
      );
      expect(r, isA<ShowRunning>());
      final s = r as ShowRunning;
      expect(s.title, 'Studying: BCS > English');
      expect(s.body, 'Running');
      // elapsed = 70 min → when = now - 70min = 0
      expect(s.whenMs, 0);
      final ids = s.actions.map((a) => a.id).toSet();
      expect(
        ids,
        containsAll([
          NotificationConstants.actionPause,
          NotificationConstants.actionStop,
        ]),
      );
    });

    test('no subject → title is Studying: BCS', () {
      final r = plan(
        session: _running(subjectName: null),
        settingEnabled: true,
        permissionGranted: true,
        nowMs: 0,
      );
      final s = r as ShowRunning;
      expect(s.title, 'Studying: BCS');
    });

    test('PAUSED → ShowPaused with Resume+Stop and body Paused · 01:10:00', () {
      final r = plan(
        session: _paused(),
        settingEnabled: true,
        permissionGranted: true,
        nowMs: 70 * 60 * 1000,
      );
      expect(r, isA<ShowPaused>());
      final s = r as ShowPaused;
      expect(s.title, 'Studying: BCS > English');
      expect(s.body, 'Paused · 01:10:00');
      final ids = s.actions.map((a) => a.id).toSet();
      expect(
        ids,
        containsAll([
          NotificationConstants.actionResume,
          NotificationConstants.actionStop,
        ]),
      );
    });

    test(
      'dry run: segments [8:00→8:40],[9:00→open], now=9:30 → whenMs = 8:20',
      () {
        final now = 9 * 60 * 60 * 1000 + 30 * 60 * 1000; // 9:30
        final session = ActiveSessionView(
          status: SessionStatus.running,
          planName: 'BCS',
          subjectName: 'English',
          segments: [
            Segment(
              id: 's1',
              startAt: 8 * 60 * 60 * 1000,
              endAt: 8 * 60 * 60 * 1000 + 40 * 60 * 1000,
            ),
            Segment(id: 's2', startAt: 9 * 60 * 60 * 1000, endAt: null),
          ],
        );
        final r = plan(
          session: session,
          settingEnabled: true,
          permissionGranted: true,
          nowMs: now,
        );
        expect(r, isA<ShowRunning>());
        final s = r as ShowRunning;
        // elapsed = 40 + 30 = 70 min → when = 9:30 - 70m = 8:20
        expect(s.whenMs, 8 * 60 * 60 * 1000 + 20 * 60 * 1000);
      },
    );

    test('dry run: pause at 9:30 → body Paused · 01:10:00, no chronometer', () {
      final now = 9 * 60 * 60 * 1000 + 30 * 60 * 1000; // 9:30
      final session = ActiveSessionView(
        status: SessionStatus.paused,
        planName: 'BCS',
        subjectName: 'English',
        segments: [
          Segment(
            id: 's1',
            startAt: 8 * 60 * 60 * 1000,
            endAt: 8 * 60 * 60 * 1000 + 40 * 60 * 1000,
          ),
          Segment(
            id: 's2',
            startAt: 9 * 60 * 60 * 1000,
            endAt: 9 * 60 * 60 * 1000 + 30 * 60 * 1000,
          ),
        ],
      );
      final r = plan(
        session: session,
        settingEnabled: true,
        permissionGranted: true,
        nowMs: now,
      );
      expect(r, isA<ShowPaused>());
      final s = r as ShowPaused;
      expect(s.body, 'Paused · 01:10:00');
    });
  });

  group('buildTitle', () {
    test('with subject', () {
      expect(buildTitle('BCS', 'English'), 'Studying: BCS > English');
    });
    test('without subject', () {
      expect(buildTitle('BCS'), 'Studying: BCS');
    });
    test('empty subject treated as none', () {
      expect(buildTitle('BCS', ''), 'Studying: BCS');
    });
  });
}
