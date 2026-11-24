/// Makes the UI react to timer changes made in the notification-action
/// background isolate (T-18).
///
/// Drift streams do not cross isolates. The background handler sends a message
/// on a well-known port after it commits; this widget listens for that message
/// and calls [GeneratedDatabase.notifyUpdates] for `sessions` and
/// `session_segments`. It also refreshes on `AppLifecycleState.resumed`, which
/// covers a missed signal (the app may have been killed) and is cheap because
/// Drift only re-runs queries when a table actually changed.
library;

import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/timer/data/timer_ui_signal.dart';

/// Refreshes every Drift stream that reads session tables.
typedef TimerRefresh = void Function();

/// The default refresh: notify the session tables on the app connection.
final timerExternalRefreshProvider = Provider<TimerRefresh>((ref) {
  final AppDatabase db = ref.watch(appDatabaseProvider);
  return () {
    db.notifyUpdates(<TableUpdate>{
      TableUpdate.onTable(db.sessions),
      TableUpdate.onTable(db.sessionSegments),
    });
  };
});

/// Listens for background timer changes and refreshes Drift streams.
///
/// [refresh] and [signalHostFactory] exist for tests; production uses the
/// provider above and a real [TimerUiSignalPort].
class TimerExternalChangeListener extends ConsumerStatefulWidget {
  const TimerExternalChangeListener({
    super.key,
    required this.child,
    this.refresh,
    this.signalHostFactory,
  });

  final Widget child;

  /// Overrides the refresh action. Defaults to [timerExternalRefreshProvider].
  final TimerRefresh? refresh;

  /// Overrides the signal host. Defaults to a real [TimerUiSignalPort].
  final TimerUiSignalHost Function()? signalHostFactory;

  @override
  ConsumerState<TimerExternalChangeListener> createState() =>
      _TimerExternalChangeListenerState();
}

class _TimerExternalChangeListenerState
    extends ConsumerState<TimerExternalChangeListener>
    with WidgetsBindingObserver {
  late final TimerRefresh _refresh;
  TimerUiSignalHost? _host;
  StreamSubscription<void>? _subscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh = widget.refresh ?? ref.read(timerExternalRefreshProvider);

    try {
      final host = (widget.signalHostFactory ?? () => TimerUiSignalPort())();
      _host = host;
      _subscription = host.changes.listen((_) => _refreshSafely());
    } catch (_) {
      // A missing name server must never break app startup; the resume
      // refresh still picks up changes.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshSafely();
  }

  void _refreshSafely() {
    try {
      _refresh();
    } catch (_) {
      // Refreshing is best effort; Drift will re-query on the next read.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_subscription?.cancel());
    _host?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
