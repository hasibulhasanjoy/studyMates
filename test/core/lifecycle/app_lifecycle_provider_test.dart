import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/lifecycle/app_lifecycle_provider.dart';

void main() {
  group('appLifecycleProvider', () {
    testWidgets(
      'initial state is resumed when the binding reports null or resumed',
      (WidgetTester tester) async {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        expect(container.read(appLifecycleProvider), AppLifecycleState.resumed);
      },
    );

    testWidgets('tracks paused and resumed lifecycle changes', (
      WidgetTester tester,
    ) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final binding = tester.binding;

      binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      expect(container.read(appLifecycleProvider), AppLifecycleState.paused);

      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(container.read(appLifecycleProvider), AppLifecycleState.resumed);
    });

    testWidgets('observer is removed when the container is disposed', (
      WidgetTester tester,
    ) async {
      final container = ProviderContainer();
      final binding = tester.binding;

      binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      expect(container.read(appLifecycleProvider), AppLifecycleState.paused);

      container.dispose();

      // No exception when further lifecycle events arrive after disposal:
      // the observer was removed in ref.onDispose.
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    });
  });
}
