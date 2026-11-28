/// The action behind Settings > Restore default settings (FR-SET-10).
///
/// The controller owns the whole decision: it refuses to run while another
/// restore is in flight, reports "already default" without a dialog, asks for
/// confirmation, and runs the repository restore. Widgets only render the
/// dialog and map the result to a snackbar.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/app_settings.dart';
import '../domain/setting_keys.dart';
import '../domain/settings_repository.dart';
import 'settings_providers.dart';

/// What one restore attempt did.
enum RestoreDefaultsOutcome {
  /// Every resettable setting already equals its default; nothing ran.
  alreadyDefault,

  /// The database rows were deleted in one transaction.
  restored,

  /// The repository threw; nothing was changed outside its transaction.
  failed,
}

/// Asks the user to confirm; receives whether the day start differs so the
/// dialog can show the extra regroup line.
typedef RestoreDefaultsConfirmation = Future<bool?> Function({
  required bool dayStartDiffers,
});

/// Runs at most one restore at a time.
final class RestoreDefaultsController {
  RestoreDefaultsController(this._repository);

  final SettingsRepository _repository;
  bool _running = false;

  /// True while a dialog is open or the database transaction is running.
  bool get isRunning => _running;

  /// Returns the outcome, or null when the attempt was ignored because one is
  /// already running or the user cancelled the dialog.
  Future<RestoreDefaultsOutcome?> restore(
    AppSettings current, {
    required RestoreDefaultsConfirmation confirm,
  }) async {
    if (_running) return null;
    if (appSettingsAtDefaults(current)) {
      return RestoreDefaultsOutcome.alreadyDefault;
    }

    _running = true;
    try {
      final bool dayStartDiffers =
          current.dayStartMinutes != SettingDefaults.dayStartMinutes;
      final bool? confirmed = await confirm(dayStartDiffers: dayStartDiffers);
      if (confirmed != true) return null;

      await _repository.restoreDefaults();
      return RestoreDefaultsOutcome.restored;
    } catch (_) {
      return RestoreDefaultsOutcome.failed;
    } finally {
      _running = false;
    }
  }
}

/// The Settings restore controller.
final Provider<RestoreDefaultsController> restoreDefaultsControllerProvider =
    Provider<RestoreDefaultsController>((Ref ref) {
      return RestoreDefaultsController(ref.watch(settingsRepositoryProvider));
    });
