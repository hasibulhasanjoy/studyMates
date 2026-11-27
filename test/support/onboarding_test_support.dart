import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';

/// Marks onboarding done on [db] before pumping the app.
///
/// The real router sends a fresh install to onboarding, so every existing
/// full-app test that is about a later screen must opt out of the first-run
/// gate. Tests that exercise onboarding itself leave this call out.
Future<void> markOnboardingDone(AppDatabase db) {
  return SettingsRepositoryImpl(db).setOnboardingDone(true);
}
