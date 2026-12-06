import 'package:flutter/material.dart';

import '../../../domain/format.dart';
import '../../../domain/plan.dart';
import '../../../theme.dart';
import 'activity_style.dart';

class NextActivityDetails {
  const NextActivityDetails({
    required this.heading,
    required this.subText,
    required this.icon,
    required this.type,
  });

  final String heading;
  final String subText;
  final IconData icon;

  /// `null` for the "last one" card.
  final ActivityType? type;
}

NextActivityDetails nextActivityDetails(Activity? next) {
  if (next == null) {
    return const NextActivityDetails(
      heading: 'Last one',
      subText: 'Finish this and the session is done.',
      icon: Icons.flag_outlined,
      type: null,
    );
  }
  final load = next.type == ActivityType.exercise
      ? [
          if (next.sets != null && next.sets! > 0) '${next.sets} sets',
          if (next.reps != null && next.reps!.isNotEmpty) '${next.reps} reps',
          if (next.weight != null && next.weight!.isNotEmpty) next.weight!,
        ]
      : const <String>[];
  // A rest block is usually just named "Rest", repeating the type adds nothing.
  final sameAsName =
      next.name.trim().toLowerCase() == activityLabel(next.type).toLowerCase();
  return NextActivityDetails(
    heading: next.name,
    subText: load.isNotEmpty
        ? load.join(' · ')
        : sameAsName
        ? ''
        : activityLabel(next.type),
    icon: activityIcon(next.type),
    type: next.type,
  );
}

class NextActivityCard extends StatelessWidget {
  const NextActivityCard({
    super.key,
    required this.nextActivity,
    required this.isCompleted,
  });

  final Activity? nextActivity;
  final bool isCompleted;

  @override
  Widget build(BuildContext context) {
    if (isCompleted) return const SizedBox.shrink();
    final apex = context.apexColors;
    final scheme = Theme.of(context).colorScheme;
    final details = nextActivityDetails(nextActivity);
    final tone = details.type == null
        ? apex.inkSoft
        : activityColor(context, details.type);
    final next = nextActivity;
    return Semantics(
      container: true,
      label: 'Next up: ${details.heading}',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          border: Border.all(color: apex.line),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: details.type == null
                      ? apex.chip
                      : tone.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(details.icon, size: 20, color: tone),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'NEXT UP',
                      style: TextStyle(
                        color: apex.inkSoft,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                      ),
                    ),
                    Text(
                      details.heading,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (details.subText.isNotEmpty)
                      Text(
                        details.subText,
                        style: TextStyle(color: apex.inkSoft, fontSize: 12),
                      ),
                  ],
                ),
              ),
              if (next != null) ...[
                const SizedBox(width: 8),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: apex.chip.withValues(alpha: 0.6),
                    border: Border.all(color: apex.line),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    child: Text(
                      formatTime(next.duration),
                      style: TextStyle(
                        color: apex.inkSoft,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        fontFeatures: tabularFigures,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
