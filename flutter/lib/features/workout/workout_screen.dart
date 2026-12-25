import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../data/api_exception.dart';
import '../../domain/plan.dart';
import '../../domain/workout_session.dart';
import '../../theme.dart';
import '../../widgets/async_view.dart';
import '../../widgets/auth_image.dart';
import '../../widgets/services_scope.dart';
import 'sound_player.dart';
import 'wake_lock.dart';
import 'widgets/current_activity_info.dart';
import 'widgets/network_video.dart';
import 'widgets/next_activity_card.dart';
import 'widgets/playback_controls.dart';
import 'widgets/plan_selector.dart';
import 'widgets/progress_ring.dart';
import 'widgets/workout_progress.dart';
import 'workout_controller.dart';

String workoutErrorMessage(Object? error) {
  if (error is NetworkException) {
    return 'Could not reach the server. Check your connection and try again.';
  }
  if (error is ApiException) return error.message;
  return 'Could not load your training plans.';
}

class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({
    super.key,
    this.planParam,
    this.controller,
    this.access,
  });

  /// `?plan=<id>` from a deep link.
  final String? planParam;

  /// Tests inject a controller; it is then owned, loaded and disposed by the caller.
  final WorkoutController? controller;
  final MediaAccess? access;

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  WorkoutController? _controller;
  MediaAccess? _access;
  bool _ownsController = false;
  ValueNotifier<int>? _plansSignal;
  final FocusNode _spaceFocus = FocusNode(
    debugLabel: 'workout-space',
    skipTraversal: true,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final injected = widget.controller;
    if (injected != null) {
      _controller = injected;
      _access = widget.access;
      return;
    }
    final services = ServicesScope.of(context);
    _plansSignal = services.content.plans..addListener(_handlePlansChanged);
    _ownsController = true;
    _access = MediaAccess(
      baseUri: services.api.baseUri,
      headers: services.auth.mediaHeaders,
      videoBuilder: networkVideoBuilder,
      report: services.media.report,
    );
    final controller = WorkoutController(
      loadPlans: services.plans.list,
      store: services.localStore,
      sounds: SoundPlayer(AudioplayersBackend()),
      wakeLock: const WakelockPlusLock(),
    );
    _controller = controller;
    _load(widget.planParam);
  }

  void _handlePlansChanged() => _controller?.refreshPlans();

  Future<void> _load(String? planParam) async {
    final controller = _controller!;
    await controller.load(planParam: planParam);
    if (!mounted || controller != _controller) return;
    final latest = widget.planParam;
    if (latest != null && latest != planParam) controller.selectPlan(latest);
  }

  @override
  void didUpdateWidget(WorkoutScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final param = widget.planParam;
    if (param != null && param != oldWidget.planParam) {
      _controller?.selectPlan(param);
    }
  }

  @override
  void dispose() {
    _plansSignal?.removeListener(_handlePlansChanged);
    if (_ownsController) _controller?.dispose();
    _spaceFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    return Stack(
      children: [
        // A focus target with no focusable children, so Space only reaches
        // the shortcut when nothing else holds focus: a focused button still
        // activates itself and a text field elsewhere keeps its own spaces.
        CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.space):
                controller.playPause,
          },
          child: Focus(
            focusNode: _spaceFocus,
            autofocus: true,
            includeSemantics: false,
            child: const SizedBox.shrink(),
          ),
        ),
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: _spaceFocus.requestFocus,
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => AsyncView(
              isLoading:
                  controller.status == WorkoutLoadStatus.loading ||
                  controller.status == WorkoutLoadStatus.idle,
              error: controller.status == WorkoutLoadStatus.error
                  ? controller.error
                  : null,
              errorMessage: workoutErrorMessage(controller.error),
              onRetry: () => _load(widget.planParam),
              child: _WorkoutBody(
                controller: controller,
                access: _access!,
                onOpenAdmin: () => context.go('/admin'),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _WorkoutBody extends StatelessWidget {
  const _WorkoutBody({
    required this.controller,
    required this.access,
    required this.onOpenAdmin,
  });

  final WorkoutController controller;
  final MediaAccess access;
  final VoidCallback onOpenAdmin;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final plan = controller.selectedPlan;
    final state = controller.state;
    final hasActivities = plan != null && plan.activities.isNotEmpty;
    final panel = hasActivities && state != null
        ? _TimerPanel(
            plan: plan,
            state: state,
            controller: controller,
            access: access,
          )
        : _EmptyTimerPanel(onOpenAdmin: onOpenAdmin);
    final current = hasActivities && state != null
        ? plan.activities[state.activityIndex]
        : null;
    final next =
        current != null && state!.activityIndex + 1 < plan!.activities.length
        ? plan.activities[state.activityIndex + 1]
        : null;

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: width < 600 ? 12 : 16,
        vertical: 20,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 512),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              panel,
              if (current != null) ...[
                const SizedBox(height: 16),
                NextActivityCard(
                  nextActivity: next,
                  isCompleted: state!.isCompleted,
                ),
              ],
              if (controller.plans.isNotEmpty) ...[
                const SizedBox(height: 16),
                PlanSelector(
                  plans: controller.plans,
                  selectedPlanId: controller.selectedPlanId,
                  onPlanChange: controller.selectPlan,
                  onConfigure: onOpenAdmin,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final apex = context.apexColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        border: Border.all(color: apex.line),
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: Theme.of(
              context,
            ).colorScheme.primary.withValues(alpha: 0.08),
            blurRadius: 32,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Padding(padding: const EdgeInsets.all(20), child: child),
    );
  }
}

class _TimerPanel extends StatelessWidget {
  const _TimerPanel({
    required this.plan,
    required this.state,
    required this.controller,
    required this.access,
  });

  final TrainingPlan plan;
  final WorkoutState state;
  final WorkoutController controller;
  final MediaAccess access;

  @override
  Widget build(BuildContext context) {
    final activities = plan.activities;
    final current = activities[state.activityIndex];
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WorkoutProgress(
            planName: plan.name,
            activities: activities,
            currentIndex: state.activityIndex,
            secondsRemaining: state.secondsRemaining,
            isCompleted: state.isCompleted,
          ),
          const SizedBox(height: 24),
          Center(
            child: ProgressRing(
              type: current.type,
              isCompleted: state.isCompleted,
              secondsRemaining: state.secondsRemaining,
              duration: current.duration,
              stepIndex: state.activityIndex,
              totalSteps: activities.length,
            ),
          ),
          const SizedBox(height: 24),
          CurrentActivityInfo(
            isCompleted: state.isCompleted,
            planName: plan.name,
            currentActivity: current,
            access: access,
          ),
          const SizedBox(height: 24),
          PlaybackControls(
            isPlaying: state.isPlaying,
            canSkipBackward: state.activityIndex > 0,
            canSkipForward:
                !(state.activityIndex == activities.length - 1 &&
                    state.isCompleted),
            soundEnabled: controller.soundEnabled,
            onSkipBackward: controller.skipBackward,
            onPlayPause: controller.playPause,
            onStop: controller.stop,
            onSkipForward: controller.skipForward,
            onToggleSound: controller.toggleSound,
          ),
        ],
      ),
    );
  }
}

class _EmptyTimerPanel extends StatelessWidget {
  const _EmptyTimerPanel({required this.onOpenAdmin});

  final VoidCallback onOpenAdmin;

  @override
  Widget build(BuildContext context) {
    final apex = context.apexColors;
    final theme = Theme.of(context);
    return _Panel(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: apex.chip,
                border: Border.all(color: apex.line),
                borderRadius: BorderRadius.circular(16),
              ),
              child: SizedBox(
                width: 56,
                height: 56,
                child: Icon(
                  Icons.assignment_outlined,
                  size: 24,
                  color: apex.inkSoft,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No activities yet',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Text(
                'This plan is empty. Add exercises and rest blocks in the '
                'plan builder to start a session.',
                textAlign: TextAlign.center,
                style: TextStyle(color: apex.inkSoft),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: onOpenAdmin,
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              child: const Text('Go to Plan Builder'),
            ),
          ],
        ),
      ),
    );
  }
}
