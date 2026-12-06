import 'package:flutter/material.dart';

import '../../../domain/plan.dart';
import '../../../theme.dart';
import 'current_activity_info.dart';

List<String> planSummary(TrainingPlan plan) {
  final exercises = plan.activities
      .where((a) => a.type == ActivityType.exercise)
      .length;
  final minutes = (plan.totalDuration / 60).round();
  return [
    '$exercises ${exercises == 1 ? 'exercise' : 'exercises'}',
    '$minutes min',
    '${plan.daysPerWeek}× per week',
  ];
}

class PlanSelector extends StatelessWidget {
  const PlanSelector({
    super.key,
    required this.plans,
    required this.selectedPlanId,
    required this.onPlanChange,
    required this.onConfigure,
  });

  final List<TrainingPlan> plans;
  final String? selectedPlanId;
  final ValueChanged<String> onPlanChange;
  final VoidCallback onConfigure;

  @override
  Widget build(BuildContext context) {
    final apex = context.apexColors;
    final scheme = Theme.of(context).colorScheme;
    final selected = plans.where((p) => p.id == selectedPlanId).firstOrNull;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border.all(color: apex.line),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.fitness_center, size: 16, color: scheme.primary),
                const SizedBox(width: 6),
                Text(
                  'TRAINING PLAN',
                  style: TextStyle(
                    color: apex.inkSoft,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    label: 'Training Plan',
                    child: InputDecorator(
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          key: const ValueKey('plan-select'),
                          value: selected?.id,
                          isExpanded: true,
                          itemHeight: 56,
                          borderRadius: BorderRadius.circular(12),
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurface,
                              ),
                          items: [
                            for (final plan in plans)
                              DropdownMenuItem(
                                value: plan.id,
                                child: Text(
                                  plan.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (id) {
                            if (id != null) onPlanChange(id);
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: 'Configure Plans',
                  onPressed: onConfigure,
                  style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
                  icon: const Icon(Icons.settings_outlined),
                ),
              ],
            ),
            if (selected != null && selected.activities.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final item in planSummary(selected)) InfoChip(item),
                ],
              ),
              if (selected.description.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  selected.description,
                  style: TextStyle(
                    color: apex.inkSoft,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
