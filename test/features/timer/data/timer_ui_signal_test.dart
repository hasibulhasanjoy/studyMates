import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/timer/data/timer_ui_signal.dart';

/// In-memory [TimerNameServer] so the tests never touch the engine's real name
/// server. `IsolateNameServer` is platform-backed; the real registration is
/// covered by the manual device checklist (docs/manual-tests/T-18.md).
class FakeTimerNameServer implements TimerNameServer {
  final Map<String, SendPort> ports = <String, SendPort>{};

  @override
  SendPort? lookupPort(String name) => ports[name];

  @override
  bool registerPort(SendPort port, String name) {
    if (ports.containsKey(name)) return false;
    ports[name] = port;
    return true;
  }

  @override
  bool removePort(String name) => ports.remove(name) != null;
}

void main() {
  group('IsolateTimerUiSignal', () {
    test('no registered UI isolate -> false, no throw', () async {
      final signal = IsolateTimerUiSignal(nameServer: FakeTimerNameServer());

      expect(await signal.notifyUiIsolate(), isFalse);
    });

    test('registered UI isolate -> message received', () async {
      final nameServer = FakeTimerNameServer();
      final host = TimerUiSignalPort(nameServer: nameServer);
      addTearDown(host.dispose);
      expect(host.isRegistered, isTrue);

      final signal = IsolateTimerUiSignal(nameServer: nameServer);
      final received = host.changes.first;

      expect(await signal.notifyUiIsolate(), isTrue);
      await received;
    });

    test('send failure is swallowed', () async {
      final nameServer = FakeTimerNameServer();
      final port = ReceivePort();
      addTearDown(port.close);
      nameServer.ports[timerUiSignalPortName] = port.sendPort;
      port.close();

      final signal = IsolateTimerUiSignal(nameServer: nameServer);
      expect(await signal.notifyUiIsolate(), isTrue);
    });
  });

  group('TimerUiSignalPort', () {
    test('re-registering replaces a stale mapping', () async {
      final nameServer = FakeTimerNameServer();
      final stale = ReceivePort();
      addTearDown(stale.close);
      nameServer.ports[timerUiSignalPortName] = stale.sendPort;

      final host = TimerUiSignalPort(nameServer: nameServer);
      addTearDown(host.dispose);

      expect(host.isRegistered, isTrue);
      expect(
        identical(nameServer.lookupPort(timerUiSignalPortName), stale.sendPort),
        isFalse,
      );
    });

    test('dispose removes the mapping and stops messages', () async {
      final nameServer = FakeTimerNameServer();
      final host = TimerUiSignalPort(nameServer: nameServer);
      expect(nameServer.lookupPort(timerUiSignalPortName), isNotNull);

      host.dispose();

      expect(nameServer.lookupPort(timerUiSignalPortName), isNull);
      expect(
        await IsolateTimerUiSignal(nameServer: nameServer).notifyUiIsolate(),
        isFalse,
      );
    });

    test('custom port name is used', () async {
      final nameServer = FakeTimerNameServer();
      final host = TimerUiSignalPort(
        nameServer: nameServer,
        name: 'other_timer_signal',
      );
      addTearDown(host.dispose);

      expect(nameServer.lookupPort('other_timer_signal'), isNotNull);
      expect(nameServer.lookupPort(timerUiSignalPortName), isNull);
    });
  });
}
