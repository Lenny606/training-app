import 'package:flutter/material.dart';

import '../../../domain/plan.dart';
import '../../../theme.dart';
import '../../../widgets/auth_image.dart';
import 'media_gallery.dart';

/// Sets, reps and weight of an exercise as short labels.
List<String> exerciseChips(Activity activity) => [
  if (activity.sets != null && activity.sets! > 0) '${activity.sets} Sets',
  if (activity.reps != null && activity.reps!.isNotEmpty)
    '${activity.reps} Reps',
  if (activity.weight != null && activity.weight!.isNotEmpty) activity.weight!,
];

class CurrentActivityInfo extends StatelessWidget {
  const CurrentActivityInfo({
    super.key,
    required this.isCompleted,
    required this.planName,
    required this.currentActivity,
    required this.access,
  });

  final bool isCompleted;
  final String planName;
  final Activity? currentActivity;
  final MediaAccess access;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final apex = context.apexColors;
    if (isCompleted) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: apex.success.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Icon(
                Icons.check_circle_outline,
                size: 28,
                color: apex.success,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Session complete',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Nice work finishing $planName.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(color: apex.inkSoft),
          ),
        ],
      );
    }

    final activity = currentActivity;
    if (activity == null) return const SizedBox.shrink();
    final media = activity.media ?? const <Media>[];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'NOW',
          style: TextStyle(
            color: apex.inkSoft,
            fontSize: 10,
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
          ),
        ),
        const SizedBox(height: 4),
        Semantics(
          header: true,
          child: Text(
            activity.name,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.2,
            ),
          ),
        ),
        _Metadata(activity: activity),
        if (media.isNotEmpty) ...[
          const SizedBox(height: 16),
          MediaGallery(media: media, access: access),
        ],
      ],
    );
  }
}

class _Metadata extends StatelessWidget {
  const _Metadata({required this.activity});

  final Activity activity;

  @override
  Widget build(BuildContext context) {
    final apex = context.apexColors;
    if (activity.type == ActivityType.learning) {
      final description = activity.description;
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: apex.learning.withValues(alpha: 0.05),
          border: Border.all(color: apex.learning.withValues(alpha: 0.15)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          description == null || description.isEmpty
              ? 'No instruction description provided.'
              : description,
          textAlign: TextAlign.center,
          style: TextStyle(color: apex.inkSoft, height: 1.5),
        ),
      );
    }
    if (activity.type != ActivityType.exercise) return const SizedBox.shrink();
    final chips = exerciseChips(activity);
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [for (final text in chips) InfoChip(text)],
      ),
    );
  }
}

class InfoChip extends StatelessWidget {
  const InfoChip(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final apex = context.apexColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: apex.chip,
        border: Border.all(color: apex.line),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Text(
          text,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
