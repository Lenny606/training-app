import 'package:flutter/material.dart';

import '../../../domain/format.dart';
import '../../../domain/plan.dart';
import '../../../theme.dart';
import 'activity_style.dart';

double segmentFill(
  int index,
  int currentIndex,
  int secondsRemaining,
  int duration,
  bool isCompleted,
) {
  if (isCompleted || index < currentIndex) return 1;
  if (index > currentIndex) return 0;
  final total = duration == 0 ? 1 : duration;
  return (1 - secondsRemaining / total).clamp(0.0, 1.0);
}

/// Seconds left in the whole session.
int remainingSeconds(
  List<Activity> activities,
  int currentIndex,
  int secondsRemaining,
  bool isCompleted,
) {
  if (isCompleted) return 0;
  var upcoming = 0;
  for (var i = currentIndex + 1; i < activities.length; i++) {
    upcoming += activities[i].duration;
  }
  return upcoming + (secondsRemaining < 0 ? 0 : secondsRemaining);
}

/// Whole-workout position: one segment per activity, sized by its duration.
class WorkoutProgress extends StatelessWidget {
  const WorkoutProgress({
    super.key,
    required this.planName,
    required this.activities,
    required this.currentIndex,
    required this.secondsRemaining,
    required this.isCompleted,
  });

  final String planName;
  final List<Activity> activities;
  final int currentIndex;
  final int secondsRemaining;
  final bool isCompleted;

  @override
  Widget build(BuildContext context) {
    final apex = context.apexColors;
    final scheme = Theme.of(context).colorScheme;
    final total = activities.fold<int>(0, (sum, a) => sum + a.duration);
    final remaining = remainingSeconds(
      activities,
      currentIndex,
      secondsRemaining,
      isCompleted,
    );
    final percent = total > 0 ? ((total - remaining) / total * 100).round() : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                planName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              isCompleted ? 'Done' : '${formatTime(remaining)} left',
              style: TextStyle(
                color: apex.inkSoft,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                fontFeatures: tabularFigures,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Semantics(
          label: 'Workout progress',
          value: '$percent%',
          child: ExcludeSemantics(
            child: SizedBox(
              height: 6,
              child: Row(
                children: [
                  for (var i = 0; i < activities.length; i++) ...[
                    if (i > 0) const SizedBox(width: 2),
                    Expanded(
                      flex: activities[i].duration < 1
                          ? 1
                          : activities[i].duration,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: ColoredBox(
                          color: scheme.onSurface.withValues(alpha: 0.1),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: segmentFill(
                                i,
                                currentIndex,
                                secondsRemaining,
                                activities[i].duration,
                                isCompleted,
                              ),
                              heightFactor: 1,
                              child: ColoredBox(
                                color: activityColor(
                                  context,
                                  activities[i].type,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
