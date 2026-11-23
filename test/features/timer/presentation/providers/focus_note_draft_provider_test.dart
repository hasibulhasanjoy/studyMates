import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/timer/presentation/providers/focus_note_draft_provider.dart';

void main() {
  test('stores, clamps and clears the in-memory note draft', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(focusNoteDraftProvider.notifier);

    notifier.set('study note');
    expect(container.read(focusNoteDraftProvider), 'study note');

    notifier.set('x' * 281);
    expect(container.read(focusNoteDraftProvider), 'x' * 280);

    notifier.clear();
    expect(container.read(focusNoteDraftProvider), isEmpty);
  });
}
