import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';

import '../../../core/router/app_routes.dart';
import 'plan_subject_edit_sheet.dart';

/// [T-10] Placeholder.
class PlanDetailScreen extends StatelessWidget {
  const PlanDetailScreen({super.key, required this.planId});

  final String planId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Plan $planId',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Placeholder · built in T-10',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              icon: const Icon(Symbols.add_rounded, fill: 0),
              label: const Text('Add subject'),
              onPressed: () => showPlanSubjectEditSheet(context, planId),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Symbols.school_rounded, fill: 0),
              label: const Text('Open subject'),
              onPressed: () => context.push(
                AppRoutes.subjectDetailPath(planId, 'placeholder'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
