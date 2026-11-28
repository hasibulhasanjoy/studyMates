import 'package:flutter/material.dart';

import '../../../../core/theme/tokens.dart';
import '../../../plans/presentation/widgets/color_swatch_picker.dart';

/// Step 2 of onboarding: the plan name, its color and an optional first
/// subject. The widget is dumb: it holds only the text controllers and
/// forwards every edit to the callbacks.
class PlanStep extends StatefulWidget {
  const PlanStep({
    super.key,
    required this.planName,
    required this.planColorArgb,
    required this.subjectName,
    required this.onPlanNameChanged,
    required this.onSubjectNameChanged,
    required this.onColorChanged,
    this.planNameError,
    this.subjectNameError,
  });

  final String planName;
  final int planColorArgb;
  final String subjectName;
  final String? planNameError;
  final String? subjectNameError;
  final ValueChanged<String> onPlanNameChanged;
  final ValueChanged<String> onSubjectNameChanged;
  final ValueChanged<int> onColorChanged;

  @override
  State<PlanStep> createState() => _PlanStepState();
}

class _PlanStepState extends State<PlanStep> {
  late final TextEditingController _planController;
  late final TextEditingController _subjectController;

  bool get _hasPlan => _planController.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _planController = TextEditingController(text: widget.planName);
    _subjectController = TextEditingController(text: widget.subjectName);
  }

  @override
  void didUpdateWidget(PlanStep oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Keep the controllers in sync when the flow resets the draft (for
    // example Skip on this step). While the user types, the parent echoes
    // the same string and this is a no-op.
    if (widget.planName != _planController.text) {
      _planController.text = widget.planName;
    }
    if (widget.subjectName != _subjectController.text) {
      _subjectController.text = widget.subjectName;
    }
  }

  @override
  void dispose() {
    _planController.dispose();
    _subjectController.dispose();
    super.dispose();
  }

  void _handlePlanChanged(String value) {
    widget.onPlanNameChanged(value);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('What are you studying?', style: theme.textTheme.headlineSmall),
        const SizedBox(height: kOnboardingTextGap),
        Text(
          'Create a plan (like Final exam) and its first subject (like Math). '
          'You can add more later in Library.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: kSpace24),
        TextField(
          key: const Key('onboarding_plan_name'),
          controller: _planController,
          textInputAction: TextInputAction.next,
          onChanged: _handlePlanChanged,
          decoration: InputDecoration(
            labelText: 'Plan name',
            errorText: widget.planNameError,
          ),
        ),
        const SizedBox(height: kSpace16),
        TextField(
          key: const Key('onboarding_subject_name'),
          controller: _subjectController,
          enabled: _hasPlan,
          textInputAction: TextInputAction.done,
          onChanged: widget.onSubjectNameChanged,
          decoration: InputDecoration(
            labelText: 'First subject (optional)',
            errorText: widget.subjectNameError,
          ),
        ),
        const SizedBox(height: kSpace24),
        Text('Plan color', style: theme.textTheme.labelLarge),
        const SizedBox(height: kSpace12),
        ColorSwatchPicker(
          selectedColor: Color(widget.planColorArgb),
          onChange: (Color color) => widget.onColorChanged(color.toARGB32()),
        ),
      ],
    );
  }
}
