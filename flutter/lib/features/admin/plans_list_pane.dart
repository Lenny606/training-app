import 'package:flutter/material.dart';

import '../../domain/plan.dart';
import '../../theme.dart';
import '../../widgets/confirm_dialog.dart';
import '../../state/admin_plans_controller.dart';

Future<bool> confirmDeletePlan(BuildContext context) => confirmDialog(
  context,
  title: 'Are you sure you want to delete this entire training plan?',
  confirmLabel: 'Delete',
  destructive: true,
);

class PlansListPane extends StatelessWidget {
  const PlansListPane({
    super.key,
    required this.controller,
    required this.showSelection,
    required this.onSelect,
    required this.onCreate,
    required this.onDelete,
  });

  final AdminPlansController controller;

  /// The list highlights the open plan only when the editor is next to it.
  final bool showSelection;
  final ValueChanged<String> onSelect;
  final VoidCallback onCreate;
  final ValueChanged<TrainingPlan> onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final apex = context.apexColors;
    final plans = controller.plans;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text('Plans', style: theme.textTheme.titleLarge),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: onCreate,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('New'),
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              ),
            ],
          ),
        ),
        if (controller.actionError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                controller.actionError!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          ),
        Expanded(
          child: plans.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'No plans yet',
                      style: TextStyle(color: apex.inkSoft),
                    ),
                  ),
                )
              : ReorderableListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                  buildDefaultDragHandles: false,
                  itemCount: plans.length,
                  onReorderItem: (oldIndex, newIndex) =>
                      controller.reorder(oldIndex, newIndex),
                  itemBuilder: (context, index) {
                    final plan = plans[index];
                    return _PlanTile(
                      key: ValueKey(plan.id),
                      plan: plan,
                      index: index,
                      isFirst: index == 0,
                      isLast: index == plans.length - 1,
                      selected:
                          showSelection && plan.id == controller.selectedId,
                      onTap: () => onSelect(plan.id),
                      onMove: ({required up}) =>
                          controller.reorder(index, up ? index - 1 : index + 1),
                      onDelete: () => onDelete(plan),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({
    super.key,
    required this.plan,
    required this.index,
    required this.isFirst,
    required this.isLast,
    required this.selected,
    required this.onTap,
    required this.onMove,
    required this.onDelete,
  });

  final TrainingPlan plan;
  final int index;
  final bool isFirst;
  final bool isLast;
  final bool selected;
  final VoidCallback onTap;
  final void Function({required bool up}) onMove;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final apex = context.apexColors;
    final name = plan.name.isEmpty ? 'Unnamed' : plan.name;
    BoxConstraints box() =>
        const BoxConstraints.tightFor(width: 48, height: 48);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      color: selected ? scheme.primary.withValues(alpha: 0.08) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? scheme.primary : apex.line,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Row(
          children: [
            ReorderableDragStartListener(
              index: index,
              child: Semantics(
                label: 'Drag to reorder $name',
                child: SizedBox(
                  width: 48,
                  height: 56,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.grab,
                    child: Icon(Icons.drag_indicator, color: apex.inkSoft),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${plan.activities.length} activities',
                      style: TextStyle(color: apex.inkSoft, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: 'Move up: $name',
              constraints: box(),
              onPressed: isFirst ? null : () => onMove(up: true),
              icon: const Icon(Icons.arrow_upward, size: 20),
            ),
            IconButton(
              tooltip: 'Move down: $name',
              constraints: box(),
              onPressed: isLast ? null : () => onMove(up: false),
              icon: const Icon(Icons.arrow_downward, size: 20),
            ),
            IconButton(
              tooltip: 'Delete plan: $name',
              constraints: box(),
              color: apex.inkSoft,
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}
