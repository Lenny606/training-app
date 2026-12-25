import 'package:flutter/material.dart';

import '../../domain/admin_rules.dart';
import '../../domain/plan.dart';
import '../../theme.dart';
import 'fields.dart';

String activityTypeLabel(ActivityType type) => switch (type) {
  ActivityType.exercise => 'Exercise',
  ActivityType.rest => 'Rest',
  ActivityType.learning => 'Learning',
};

class ActivityTypeDropdown extends StatelessWidget {
  const ActivityTypeDropdown({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final ActivityType value;
  final ValueChanged<ActivityType> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<ActivityType>(
      key: ValueKey(value),
      initialValue: value,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Type',
        border: OutlineInputBorder(),
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      ),
      items: [
        for (final type in ActivityType.values)
          DropdownMenuItem(value: type, child: Text(activityTypeLabel(type))),
      ],
      onChanged: (type) {
        if (type != null) onChanged(type);
      },
    );
  }
}

/// One editable row of the plan. [mediaBuilder] is only called for exercises
/// once the media section is opened.
class ActivityTile extends StatefulWidget {
  const ActivityTile({
    super.key,
    required this.activity,
    required this.index,
    required this.isFirst,
    required this.isLast,
    required this.onChanged,
    required this.onMove,
    required this.onDelete,
    required this.mediaBuilder,
  });

  final Activity activity;
  final int index;
  final bool isFirst;
  final bool isLast;
  final void Function(ActivityField field, Object value) onChanged;
  final void Function({required bool up}) onMove;
  final VoidCallback onDelete;
  final WidgetBuilder mediaBuilder;

  @override
  State<ActivityTile> createState() => _ActivityTileState();
}

class _ActivityTileState extends State<ActivityTile> {
  bool _mediaOpen = false;

  @override
  Widget build(BuildContext context) {
    final activity = widget.activity;
    final apex = context.apexColors;
    final scheme = Theme.of(context).colorScheme;
    final isExercise = activity.type == ActivityType.exercise;
    final isLearning = activity.type == ActivityType.learning;
    final label = activity.name.isEmpty ? 'Unnamed Activity' : activity.name;
    final mediaCount = activity.media?.length ?? 0;
    final accent = switch (activity.type) {
      ActivityType.exercise => scheme.primary,
      ActivityType.rest => apex.rest,
      ActivityType.learning => apex.learning,
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: accent.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ReorderableDragStartListener(
                  index: widget.index,
                  child: Semantics(
                    label: 'Drag to reorder $label',
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.grab,
                        child: Icon(Icons.drag_indicator, color: apex.inkSoft),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 24,
                  child: Text(
                    '${widget.index + 1}',
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      color: apex.inkSoft,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SyncedTextField(
                    value: activity.name,
                    label: 'Name',
                    onChanged: (v) => widget.onChanged(ActivityField.name, v),
                  ),
                ),
                IconButton(
                  tooltip: 'Delete activity: $label',
                  constraints: const BoxConstraints.tightFor(
                    width: 48,
                    height: 48,
                  ),
                  color: apex.inkSoft,
                  onPressed: widget.onDelete,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 10,
                children: [
                  SizedBox(
                    width: 136,
                    child: ActivityTypeDropdown(
                      value: activity.type,
                      onChanged: (t) => widget.onChanged(ActivityField.type, t),
                    ),
                  ),
                  SizedBox(
                    width: 104,
                    child: NumericField(
                      value: activity.duration,
                      fallback: defaultActivityDuration,
                      label: 'Seconds',
                      onCommit: (v) =>
                          widget.onChanged(ActivityField.duration, v),
                    ),
                  ),
                  if (isExercise) ...[
                    SizedBox(
                      width: 84,
                      child: NumericField(
                        value: activity.sets,
                        fallback: null,
                        label: 'Sets',
                        onCommit: (v) =>
                            widget.onChanged(ActivityField.sets, v),
                      ),
                    ),
                    SizedBox(
                      width: 104,
                      child: SyncedTextField(
                        value: activity.reps ?? '',
                        label: 'Reps',
                        textAlign: TextAlign.center,
                        onChanged: (v) =>
                            widget.onChanged(ActivityField.reps, v),
                      ),
                    ),
                    SizedBox(
                      width: 120,
                      child: SyncedTextField(
                        value: activity.weight ?? '',
                        label: 'Weight',
                        textAlign: TextAlign.center,
                        onChanged: (v) =>
                            widget.onChanged(ActivityField.weight, v),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (isLearning)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 10, 0, 0),
                child: SyncedTextField(
                  value: activity.description ?? '',
                  label: 'Details',
                  onChanged: (v) =>
                      widget.onChanged(ActivityField.description, v),
                ),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Move up: $label',
                    constraints: const BoxConstraints.tightFor(
                      width: 48,
                      height: 48,
                    ),
                    onPressed: widget.isFirst
                        ? null
                        : () => widget.onMove(up: true),
                    icon: const Icon(Icons.arrow_upward),
                  ),
                  IconButton(
                    tooltip: 'Move down: $label',
                    constraints: const BoxConstraints.tightFor(
                      width: 48,
                      height: 48,
                    ),
                    onPressed: widget.isLast
                        ? null
                        : () => widget.onMove(up: false),
                    icon: const Icon(Icons.arrow_downward),
                  ),
                  if (isExercise)
                    TextButton.icon(
                      onPressed: () => setState(() => _mediaOpen = !_mediaOpen),
                      icon: const Icon(Icons.image_outlined, size: 18),
                      label: Text(
                        mediaCount > 0 ? 'Media ($mediaCount)' : 'Media',
                      ),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                    ),
                ],
              ),
            ),
            if (isExercise && _mediaOpen)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 0, 4),
                child: widget.mediaBuilder(context),
              ),
          ],
        ),
      ),
    );
  }
}
