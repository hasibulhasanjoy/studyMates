/// Cross-isolate "timer changed" signal (T-18).
///
/// Drift streams do not cross isolates, so the background notification-action
/// isolate cannot push a table update into the UI isolate. Instead it sends a
/// message on a well-known `IsolateNameServer` port; the UI-side
/// `TimerExternalChangeListener` receives it and calls
/// `AppDatabase.notifyUpdates` for the session tables.
///
/// Everything here is best effort: a missing port, an unavailable name server
/// or a send failure must never break the background handler.
library;

import 'dart:async';
import 'dart:isolate' show ReceivePort, SendPort;
import 'dart:ui' show IsolateNameServer;

/// Name of the process-wide port the UI isolate registers.
const String timerUiSignalPortName = 'studymates_timer_changed';

/// The (ignored) payload of a change message.
const String timerUiSignalMessage = 'timer_changed';

/// Thin, fake-friendly wrapper around [IsolateNameServer].
abstract interface class TimerNameServer {
  /// Returns the port registered under [name], or null.
  SendPort? lookupPort(String name);

  /// Registers [port] under [name]. Returns false when the name is taken.
  bool registerPort(SendPort port, String name);

  /// Removes the mapping for [name]. Returns false when there was none.
  bool removePort(String name);
}

/// Production [TimerNameServer] backed by `dart:ui`.
final class FlutterTimerNameServer implements TimerNameServer {
  const FlutterTimerNameServer();

  @override
  SendPort? lookupPort(String name) => IsolateNameServer.lookupPortByName(name);

  @override
  bool registerPort(SendPort port, String name) =>
      IsolateNameServer.registerPortWithName(port, name);

  @override
  bool removePort(String name) => IsolateNameServer.removePortNameMapping(name);
}

/// The background side of the signal.
abstract interface class TimerUiSignal {
  /// Sends one change message to the UI isolate.
  ///
  /// Returns false when no UI isolate is registered. Never throws.
  Future<bool> notifyUiIsolate();
}

/// [TimerUiSignal] backed by [TimerNameServer].
final class IsolateTimerUiSignal implements TimerUiSignal {
  const IsolateTimerUiSignal({
    this.nameServer = const FlutterTimerNameServer(),
    this.name = timerUiSignalPortName,
  });

  final TimerNameServer nameServer;
  final String name;

  @override
  Future<bool> notifyUiIsolate() async {
    try {
      final SendPort? port = nameServer.lookupPort(name);
      if (port == null) return false;
      port.send(timerUiSignalMessage);
      return true;
    } catch (_) {
      // A dead or already-closed port must never propagate to the caller.
      return false;
    }
  }
}

/// The UI side of the signal: an open [ReceivePort] registered under [name].
abstract interface class TimerUiSignalHost {
  /// Emits once for every message from the background isolate.
  Stream<void> get changes;

  /// Removes the port mapping and closes the port.
  void dispose();
}

/// Registers a [ReceivePort] for [name] and exposes its messages.
///
/// Any stale mapping is removed first: `registerPortWithName` fails when the
/// name already exists, which happens after a hot restart or when a previous
/// widget was not disposed.
final class TimerUiSignalPort implements TimerUiSignalHost {
  TimerUiSignalPort({
    this.nameServer = const FlutterTimerNameServer(),
    this.name = timerUiSignalPortName,
  }) {
    _subscription = _port.listen((Object? _) {
      if (!_controller.isClosed) _controller.add(null);
    });
    try {
      nameServer.removePort(name);
      isRegistered = nameServer.registerPort(_port.sendPort, name);
    } catch (_) {
      // No usable name server in this environment (e.g. some host tests).
      isRegistered = false;
    }
  }

  final TimerNameServer nameServer;
  final String name;
  final ReceivePort _port = ReceivePort();
  final StreamController<void> _controller = StreamController<void>.broadcast();
  late final StreamSubscription<Object?> _subscription;

  /// Whether the underlying name registration succeeded.
  bool isRegistered = false;

  @override
  Stream<void> get changes => _controller.stream;

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    _port.close();
    unawaited(_controller.close());
    try {
      nameServer.removePort(name);
    } catch (_) {
      // Best effort.
    }
  }
}
