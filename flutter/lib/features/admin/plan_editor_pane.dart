import 'package:flutter/material.dart';

import '../../data/media_api.dart';
import '../../domain/admin_rules.dart';
import '../../domain/format.dart';
import '../../domain/plan.dart';
import '../../theme.dart';
import '../../widgets/auth_image.dart';
import '../../widgets/confirm_dialog.dart';
import 'activity_tile.dart';
import 'add_activity_form.dart';
import 'fields.dart';
import 'media_editor.dart';
import 'media_picker.dart';
import '../../state/plan_editor_controller.dart';

/// Asks before throwing edits away. Shared by every place that can leave an
/// editor with unsaved changes.
Future<bool> confirmDiscardChanges(BuildContext context) => confirmDialog(
  context,
  title: 'Discard unsaved changes?',
  message: 'Your edits to this plan have not been saved.',
  confirmLabel: 'Discard',
  destructive: true,
);

class PlanEditorPane extends StatelessWidget {
  const PlanEditorPane({
    super.key,
    required this.editor,
    required this.mediaApi,
    required this.mediaPicker,
    required this.mediaAccess,
  });

  final PlanEditorController editor;
  final MediaApi mediaApi;
  final MediaPicker mediaPicker;
  final MediaAccess mediaAccess;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: editor,
      builder: (context, _) {
        final draft = editor.draft;
        return CustomScrollView(
          // A new plan starts at the top rather than inheriting the offset.
          key: PageStorageKey<String>('plan-editor-${editor.planId}'),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverList.list(
                children: [
                  _Header(editor: editor),
                  if (editor.justSaved) const _SavedBanner(),
                  if (editor.error != null) _ErrorBanner(editor.error!),
                  const SizedBox(height: 16),
                  _MetaForm(editor: editor),
                  const SizedBox(height: 20),
                  Semantics(
                    header: true,
                    child: Text(
                      'Activities · ${draft.activities.length} · '
                      '${formatTotal(draft.activities)}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverReorderableList(
                itemCount: draft.activities.length,
                onReorderItem: (oldIndex, newIndex) {
                  editor.reorderActivity(oldIndex, newIndex);
                },
                itemBuilder: (context, index) {
                  final activity = draft.activities[index];
                  return ActivityTile(
                    key: ValueKey(activity.id),
                    activity: activity,
                    index: index,
                    isFirst: index == 0,
                    isLast: index == draft.activities.length - 1,
                    onChanged: (field, value) =>
                        editor.updateActivity(index, field, value),
                    onMove: ({required up}) =>
                        editor.moveActivity(index, up: up),
                    onDelete: () => _confirmDelete(context, index, activity),
                    mediaBuilder: (context) => MediaEditor(
                      media: activity.media ?? const [],
                      activityName: activity.name,
                      activityDescription: activity.description,
                      api: mediaApi,
                      picker: mediaPicker,
                      access: mediaAccess,
                      onChanged: (media) => editor.updateActivity(
                        index,
                        ActivityField.media,
                        media,
                      ),
                    ),
                  );
                },
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              sliver: SliverToBoxAdapter(
                child: AddActivityForm(
                  key: ValueKey('add-${editor.planId}'),
                  onAdd: editor.addActivity,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    int index,
    Activity activity,
  ) async {
    final name = activity.name.isEmpty ? 'Unnamed Activity' : activity.name;
    final confirmed = await confirmDialog(
      context,
      title: 'Delete "$name"?',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (confirmed) editor.deleteActivity(index);
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.editor});

  final PlanEditorController editor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final draft = editor.draft;
    final dirty = editor.hasUnsavedChanges;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Semantics(
                header: true,
                child: Text(
                  draft.name.trim().isEmpty ? 'Unnamed Plan' : draft.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            if (dirty) ...[
              const SizedBox(width: 8),
              Semantics(
                label: 'Unsaved changes',
                liveRegion: true,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0xFFF59E0B),
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox(width: 10, height: 10),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (dirty)
              OutlinedButton.icon(
                onPressed: editor.isSaving
                    ? null
                    : () async {
                        if (await confirmDiscardChanges(context)) {
                          editor.discard();
                        }
                      },
                icon: const Icon(Icons.restart_alt, size: 18),
                label: const Text('Discard'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
              ),
            FilledButton.icon(
              onPressed: editor.canSave ? editor.save : null,
              icon: editor.isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined, size: 18),
              label: const Text('Save'),
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            ),
          ],
        ),
      ],
    );
  }
}

class _SavedBanner extends StatelessWidget {
  const _SavedBanner();

  @override
  Widget build(BuildContext context) {
    final success = context.apexColors.success;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Semantics(
        liveRegion: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: success.withValues(alpha: 0.1),
            border: Border.all(color: success.withValues(alpha: 0.3)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Icon(Icons.check_circle_outline, size: 18, color: success),
                const SizedBox(width: 8),
                Text('Saved', style: TextStyle(color: success)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Semantics(
        liveRegion: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.error.withValues(alpha: 0.1),
            border: Border.all(color: scheme.error.withValues(alpha: 0.3)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Icon(Icons.error_outline, size: 18, color: scheme.error),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(message, style: TextStyle(color: scheme.error)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaForm extends StatelessWidget {
  const _MetaForm({required this.editor});

  final PlanEditorController editor;

  @override
  Widget build(BuildContext context) {
    final draft = editor.draft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SyncedTextField(
          value: draft.name,
          label: 'Name',
          hint: 'e.g. Strength A',
          errorText: draft.name.trim().isEmpty ? 'Name is required' : null,
          onChanged: (v) => editor.updateMeta(name: v),
        ),
        const SizedBox(height: 12),
        SyncedTextField(
          value: draft.description,
          label: 'Description',
          hint: 'Optional',
          maxLines: 3,
          onChanged: (v) => editor.updateMeta(description: v),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: 200,
            child: DropdownButtonFormField<int>(
              key: ValueKey('days-${draft.daysPerWeek}'),
              initialValue: draft.daysPerWeek,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Days per week',
                border: OutlineInputBorder(),
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
              ),
              items: [
                for (var d = 1; d <= 7; d++)
                  DropdownMenuItem(value: d, child: Text('$d')),
              ],
              onChanged: (d) {
                if (d != null) editor.updateMeta(daysPerWeek: d);
              },
            ),
          ),
        ),
      ],
    );
  }
}
