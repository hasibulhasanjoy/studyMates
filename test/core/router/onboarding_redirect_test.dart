@Timeout(Duration(seconds: 20))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/router/app_router.dart';
import 'package:studymates/core/router/app_routes.dart';

void main() {
  group('onboarding not loaded yet', () {
    test('holds on the launch route from Today', () {
      expect(
        onboardingRedirect(onboardingDone: null, location: AppRoutes.today),
        AppRoutes.launch,
      );
    });

    test('holds on the launch route from onboarding', () {
      expect(
        onboardingRedirect(
          onboardingDone: null,
          location: AppRoutes.onboarding,
        ),
        AppRoutes.launch,
      );
    });

    test('holds on the launch route from a deep link', () {
      expect(
        onboardingRedirect(onboardingDone: null, location: AppRoutes.focus),
        AppRoutes.launch,
      );
    });

    test('does not redirect the launch route to itself', () {
      expect(
        onboardingRedirect(onboardingDone: null, location: AppRoutes.launch),
        isNull,
      );
    });
  });

  group('onboarding not done', () {
    test('sends Today to onboarding', () {
      expect(
        onboardingRedirect(onboardingDone: false, location: AppRoutes.today),
        AppRoutes.onboarding,
      );
    });

    test('sends a T-17 deep link to onboarding first', () {
      expect(
        onboardingRedirect(onboardingDone: false, location: AppRoutes.focus),
        AppRoutes.onboarding,
      );
    });

    test('sends the launch route to onboarding', () {
      expect(
        onboardingRedirect(onboardingDone: false, location: AppRoutes.launch),
        AppRoutes.onboarding,
      );
    });

    test('does not redirect onboarding to itself', () {
      expect(
        onboardingRedirect(
          onboardingDone: false,
          location: AppRoutes.onboarding,
        ),
        isNull,
      );
    });
  });

  group('onboarding done', () {
    test('sends onboarding to Today', () {
      expect(
        onboardingRedirect(
          onboardingDone: true,
          location: AppRoutes.onboarding,
        ),
        AppRoutes.today,
      );
    });

    test('sends the launch route to Today', () {
      expect(
        onboardingRedirect(onboardingDone: true, location: AppRoutes.launch),
        AppRoutes.today,
      );
    });

    for (final String location in <String>[
      AppRoutes.today,
      AppRoutes.log,
      AppRoutes.stats,
      AppRoutes.settings,
      AppRoutes.library,
      AppRoutes.focus,
      AppRoutes.sessionNew,
      AppRoutes.dayDetailPath('2026-11-12'),
    ]) {
      test('leaves $location alone', () {
        expect(
          onboardingRedirect(onboardingDone: true, location: location),
          isNull,
        );
      });
    }
  });
}
