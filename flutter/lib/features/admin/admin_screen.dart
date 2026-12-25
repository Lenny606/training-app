import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/app_services.dart';
import '../../domain/plan.dart';
import '../../theme.dart';
import '../../widgets/async_view.dart';
import '../../widgets/auth_image.dart';
import '../../widgets/services_scope.dart';
import '../videos/videos_screen.dart' show openOnYouTube;
import '../workout/widgets/network_video.dart';
import '../../state/admin_plans_controller.dart';
import 'media_picker.dart';
import '../../state/plan_editor_controller.dart' show adminErrorMessage;
import 'plan_editor_pane.dart';
import 'plans_list_pane.dart';
import 'videos_admin_pane.dart';

/// Content width from which the plan list and the editor sit side by side.
/// It is the width of the screen body, so the extended navigation rail has
/// already been subtracted.
const adminTwoPaneMinWidth = 720.0;
const adminListPaneWidth = 320.0;

String adminPlanPath(String planId) =>
    '/admin/plans/${Uri.encodeComponent(planId)}';

MediaAccess defaultMediaAccess(AppServices services) => MediaAccess(
  baseUri: services.api.baseUri,
  headers: services.auth.mediaHeaders,
  videoBuilder: networkVideoBuilder,
  report: services.media.report,
);

class AdminScreen extends StatefulWidget {
  const AdminScreen({
    super.key,
    this.mediaPicker,
    this.mediaAccess,
    this.openUrl = openOnYouTube,
    this.showVideoThumbnails = true,
  });

  final MediaPicker? mediaPicker;
  final MediaAccess? mediaAccess;
  final Future<void> Function(String youtubeId) openUrl;
  final bool showVideoThumbnails;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: 2,
    vsync: this,
    animationDuration: Duration.zero,
  )..addListener(_onTabChanged);

  AppServices? _services;
  late MediaPicker _picker;
  late MediaAccess _access;
  int _shownTab = 0;
  bool _reverting = false;

  AdminPlansController get _admin => _services!.admin;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_services != null) return;
    final services = ServicesScope.of(context);
    _services = services;
    _picker = widget.mediaPicker ?? ImagePickerMediaPicker();
    _access = widget.mediaAccess ?? defaultMediaAccess(services);
    if (services.admin.status == AdminLoadStatus.idle) services.admin.load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  // TabBar switches the index before any callback, so the guard puts the old
  // tab back and only moves on once the user has agreed to drop the edits.
  void _onTabChanged() {
    if (_reverting || _tabs.index == _shownTab) return;
    final target = _tabs.index;
    if (!_admin.hasUnsavedChanges) {
      _shownTab = target;
      return;
    }
    _reverting = true;
    _tabs.index = _shownTab;
    _reverting = false;
    _confirmThenSwitch(target);
  }

  Future<void> _confirmThenSwitch(int target) async {
    if (!await confirmDiscardChanges(context)) return;
    _admin.editor?.discard();
    _shownTab = target;
    _tabs.index = target;
  }

  Future<void> _select(String id) async {
    if (id == _admin.selectedId) return;
    if (_admin.hasUnsavedChanges && !await confirmDiscardChanges(context)) {
      return;
    }
    _admin.select(id);
  }

  Future<void> _create({required bool twoPane}) async {
    if (_admin.hasUnsavedChanges && !await confirmDiscardChanges(context)) {
      return;
    }
    final id = await _admin.create();
    if (id != null && !twoPane && mounted) context.push(adminPlanPath(id));
  }

  Future<void> _delete(String id) async {
    if (!await confirmDeletePlan(context)) return;
    await _admin.delete(id);
  }

  @override
  Widget build(BuildContext context) {
    final services = _services!;
    return Column(
      children: [
        TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Plans'),
            Tab(text: 'Videos'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              ListenableBuilder(
                listenable: _admin,
                builder: (context, _) => LayoutBuilder(
                  builder: (context, constraints) {
                    final twoPane =
                        constraints.maxWidth >= adminTwoPaneMinWidth;
                    return _PlansTab(
                      controller: _admin,
                      twoPane: twoPane,
                      services: services,
                      picker: _picker,
                      access: _access,
                      onSelect: (id) async {
                        final router = GoRouter.of(context);
                        await _select(id);
                        if (!twoPane && mounted && _admin.selectedId == id) {
                          router.push(adminPlanPath(id));
                        }
                      },
                      onCreate: () => _create(twoPane: twoPane),
                      onDelete: (plan) => _delete(plan.id),
                    );
                  },
                ),
              ),
              VideosAdminPane(
                api: services.videos,
                signals: services.content,
                openUrl: widget.openUrl,
                showThumbnails: widget.showVideoThumbnails,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PlansTab extends StatelessWidget {
  const _PlansTab({
    required this.controller,
    required this.twoPane,
    required this.services,
    required this.picker,
    required this.access,
    required this.onSelect,
    required this.onCreate,
    required this.onDelete,
  });

  final AdminPlansController controller;
  final bool twoPane;
  final AppServices services;
  final MediaPicker picker;
  final MediaAccess access;
  final ValueChanged<String> onSelect;
  final VoidCallback onCreate;
  final ValueChanged<TrainingPlan> onDelete;

  @override
  Widget build(BuildContext context) {
    final failed = controller.status == AdminLoadStatus.error;
    final loading =
        controller.status == AdminLoadStatus.loading ||
        controller.status == AdminLoadStatus.idle;
    final list = PlansListPane(
      controller: controller,
      showSelection: twoPane,
      onSelect: onSelect,
      onCreate: onCreate,
      onDelete: onDelete,
    );
    return AsyncView(
      isLoading: loading,
      error: failed ? controller.error : null,
      errorMessage: failed
          ? adminErrorMessage(
              controller.error!,
              fallback: 'Could not load your training plans.',
            )
          : null,
      onRetry: controller.load,
      child: twoPane
          ? Row(
              children: [
                SizedBox(width: adminListPaneWidth, child: list),
                VerticalDivider(width: 1, color: context.apexColors.line),
                Expanded(
                  child: controller.editor == null
                      ? _EmptyEditor(onCreate: onCreate)
                      : PlanEditorPane(
                          key: ValueKey(controller.selectedId),
                          editor: controller.editor!,
                          mediaApi: services.media,
                          mediaPicker: picker,
                          mediaAccess: access,
                        ),
                ),
              ],
            )
          : list,
    );
  }
}

class _EmptyEditor extends StatelessWidget {
  const _EmptyEditor({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Select or create a plan',
              style: TextStyle(color: context.apexColors.inkSoft),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('New plan'),
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            ),
          ],
        ),
      ),
    );
  }
}

/// The editor as its own screen, for widths where the list takes the whole
/// body (`/admin/plans/:id`).
class PlanEditorScreen extends StatefulWidget {
  const PlanEditorScreen({
    super.key,
    required this.planId,
    this.mediaPicker,
    this.mediaAccess,
  });

  final String planId;
  final MediaPicker? mediaPicker;
  final MediaAccess? mediaAccess;

  @override
  State<PlanEditorScreen> createState() => _PlanEditorScreenState();
}

class _PlanEditorScreenState extends State<PlanEditorScreen> {
  AppServices? _services;
  late MediaPicker _picker;
  late MediaAccess _access;
  bool _leaving = false;

  AdminPlansController get _admin => _services!.admin;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_services != null) return;
    final services = ServicesScope.of(context);
    _services = services;
    _picker = widget.mediaPicker ?? ImagePickerMediaPicker();
    _access = widget.mediaAccess ?? defaultMediaAccess(services);
    _open();
  }

  Future<void> _open() async {
    final admin = _admin;
    await admin.ensureLoaded();
    if (admin.selectedId != widget.planId) admin.select(widget.planId);
  }

  void _toList() => context.go('/admin');

  void _back() {
    if (_admin.hasUnsavedChanges) {
      _handleBack();
    } else {
      _toList();
    }
  }

  Future<void> _handleBack() async {
    if (await confirmDiscardChanges(context)) {
      _admin.editor?.discard();
      if (mounted) _toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _admin,
      builder: (context, _) {
        final width = MediaQuery.sizeOf(context).width;
        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= adminTwoPaneMinWidth && !_leaving) {
              _leaving = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _toList();
              });
            }
            final editor = _admin.editor;
            final status = _admin.status;
            final Widget body;
            if (status == AdminLoadStatus.error) {
              body = AsyncView(
                isLoading: false,
                error: _admin.error,
                errorMessage: adminErrorMessage(
                  _admin.error!,
                  fallback: 'Could not load your training plans.',
                ),
                onRetry: _open,
                child: const SizedBox.shrink(),
              );
            } else if (status != AdminLoadStatus.ready ||
                ((editor == null || editor.planId != widget.planId) &&
                    _admin.plans.any((p) => p.id == widget.planId))) {
              body = const AsyncView(isLoading: true, child: SizedBox.shrink());
            } else if (editor == null || editor.planId != widget.planId) {
              body = Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('This plan no longer exists.'),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _toList,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      child: const Text('Back to plans'),
                    ),
                  ],
                ),
              );
            } else {
              body = PlanEditorPane(
                key: ValueKey(editor.planId),
                editor: editor,
                mediaApi: _services!.media,
                mediaPicker: _picker,
                mediaAccess: _access,
              );
            }
            return ListenableBuilder(
              // The draft lives in the editor, which does not notify the list controller.
              listenable: editor ?? _admin,
              builder: (context, _) => PopScope(
                canPop: !_admin.hasUnsavedChanges,
                onPopInvokedWithResult: (didPop, _) {
                  if (!didPop) _handleBack();
                },
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: width < 600 ? 4 : 8,
                          vertical: 4,
                        ),
                        child: TextButton.icon(
                          onPressed: _back,
                          icon: const Icon(Icons.arrow_back),
                          label: const Text('Plans'),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                        ),
                      ),
                    ),
                    Expanded(child: body),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
