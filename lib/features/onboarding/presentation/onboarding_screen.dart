import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import 'onboarding_controller.dart';
import 'widgets/day_start_step.dart';
import 'widgets/onboarding_step_indicator.dart';
import 'widgets/plan_step.dart';
import 'widgets/welcome_step.dart';

/// The full-screen, three-step onboarding flow (ticket T-36).
///
/// It lives outside the tab shell, so there is no bottom navigation bar.
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  static const String saveErrorMessage =
      "Couldn't save. Please try again.";

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final OnboardingFlowState state = ref.watch(onboardingControllerProvider);
    final OnboardingController controller = ref.read(
      onboardingControllerProvider.notifier,
    );
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return PopScope(
      // D13: step 1 uses the normal system back (exit the app); steps 2 and
      // 3 go back one step. Back never skips or finishes.
      canPop: state.step == 0,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        if (state.step > 0) controller.back();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  kScreenPaddingH,
                  kSpace16,
                  kScreenPaddingH,
                  kSpace8,
                ),
                child: OnboardingStepIndicator(currentStep: state.step),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: kDurationNormal,
                  switchInCurve: kCurveDefault,
                  switchOutCurve: kCurveDefault,
                  child: SingleChildScrollView(
                    key: ValueKey<int>(state.step),
                    padding: const EdgeInsets.fromLTRB(
                      kScreenPaddingH,
                      kSpace24,
                      kScreenPaddingH,
                      kSpace24,
                    ),
                    child: _stepContent(state, controller),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  kScreenPaddingH,
                  kOnboardingBottomBarGap,
                  kScreenPaddingH,
                  kSpace16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton(
                      key: const Key('onboarding_primary_button'),
                      style: primaryActionButtonStyle(scheme: scheme),
                      onPressed: state.isSaving
                          ? null
                          : () => _handlePrimary(context, controller, state),
                      child: Text(_primaryLabel(state.step)),
                    ),
                    TextButton(
                      key: const Key('onboarding_skip_button'),
                      onPressed: state.isSaving
                          ? null
                          : () => _handleSkip(context, controller, state),
                      child: const Text('Skip'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _primaryLabel(int step) {
    return switch (step) {
      0 => 'Get started',
      1 => 'Next',
      _ => 'Finish',
    };
  }

  Widget _stepContent(
    OnboardingFlowState state,
    OnboardingController controller,
  ) {
    return switch (state.step) {
      0 => const WelcomeStep(),
      1 => PlanStep(
        planName: state.draft.planName,
        planColorArgb: state.draft.planColorArgb,
        subjectName: state.draft.subjectName,
        planNameError: state.planNameError,
        subjectNameError: state.subjectNameError,
        onPlanNameChanged: controller.setPlanName,
        onSubjectNameChanged: controller.setSubjectName,
        onColorChanged: controller.setPlanColor,
      ),
      _ => DayStartStep(
        minutes: state.draft.dayStartMinutes,
        onChanged: controller.setDayStart,
      ),
    };
  }

  Future<void> _handlePrimary(
    BuildContext context,
    OnboardingController controller,
    OnboardingFlowState state,
  ) async {
    if (state.step == 0) {
      await controller.next();
      return;
    }
    if (state.step == 1) {
      await controller.next();
      return;
    }

    final OnboardingOutcome outcome = await controller.finish();
    if (!context.mounted) return;
    if (outcome == OnboardingOutcome.done) {
      context.go(AppRoutes.today);
    } else if (outcome == OnboardingOutcome.failed) {
      _showSaveError(context);
    }
  }

  Future<void> _handleSkip(
    BuildContext context,
    OnboardingController controller,
    OnboardingFlowState state,
  ) async {
    if (state.step == 1) {
      await controller.skip();
      return;
    }

    final OnboardingOutcome outcome = await controller.skip();
    if (!context.mounted) return;
    if (outcome == OnboardingOutcome.done) {
      context.go(AppRoutes.today);
    } else if (outcome == OnboardingOutcome.failed) {
      _showSaveError(context);
    }
  }

  void _showSaveError(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text(saveErrorMessage)),
      );
  }
}