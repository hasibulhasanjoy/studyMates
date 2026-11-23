import 'package:flutter_riverpod/flutter_riverpod.dart';

final focusNoteDraftProvider =
    NotifierProvider<FocusNoteDraftNotifier, String>(FocusNoteDraftNotifier.new);

class FocusNoteDraftNotifier extends Notifier<String> {
  @override
  String build() => '';

  void set(String value) {
    state = value.length <= 280 ? value : value.substring(0, 280);
  }

  void clear() {
    state = '';
  }
}
