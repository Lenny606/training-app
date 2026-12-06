import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../../data/local_store.dart';
import '../../domain/plan.dart';
import '../../domain/workout_session.dart' as session;
import 'sound_player.dart';
import 'wake_lock.dart';

enum WorkoutLoadStatus { idle, loading, ready, error }

int _systemNowMs() => DateTime.now().millisecondsSinceEpoch;

class WorkoutController extends ChangeNotifier with WidgetsBindingObserver {
  WorkoutController({
    required this._loadPlans,
    required this._store,
    required this._sounds,
    required this._wakeLock,
    int Function()? nowMs,
    this.tickInterval = const Duration(milliseconds: 250),
  }) : _nowMs = nowMs ?? _systemNowMs {
    _soundEnabled = _store.soundEnabled ?? true;
    _sounds.enabled = _soundEnabled;
    WidgetsBinding.instance.addObserver(this);
  }

  final Future<List<TrainingPlan>> Function() _loadPlans;
  final LocalStore _store;
  final SoundPlayer _sounds;
  final WakeLock _wakeLock;
  final int Function() _nowMs;
  final Duration tickInterval;

  WorkoutLoadStatus _status = WorkoutLoadStatus.idle;
  Object? _error;
  List<TrainingPlan> _plans = const [];
  String? _selectedPlanId;
  session.WorkoutState? _state;
  bool _soundEnabled = true;
  Timer? _timer;
  bool _wakeLockHeld = false;
  bool _disposed = false;

  WorkoutLoadStatus get status => _status;
  Object? get error => _error;
  List<TrainingPlan> get plans => _plans;
  String? get selectedPlanId => _selectedPlanId;
  bool get soundEnabled => _soundEnabled;

  /// `null` until the plans are loaded or when there is no plan at all.
  session.WorkoutState? get state => _state;

  TrainingPlan? get selectedPlan {
    for (final plan in _plans) {
      if (plan.id == _selectedPlanId) return plan;
    }
    return null;
  }

  /// An explicit [planParam] (deep link) wins over the persisted session, as
  /// on the web, where a refresh mid-workout restores the plan and the timer.
  Future<void> load({String? planParam}) async {
    _status = WorkoutLoadStatus.loading;
    _error = null;
    notifyListeners();
    final List<TrainingPlan> plans;
    try {
      plans = await _loadPlans();
    } on Object catch (e) {
      if (_disposed) return;
      _error = e;
      _status = WorkoutLoadStatus.error;
      notifyListeners();
      return;
    }
    if (_disposed) return;
    _plans = plans;
    _restore(planParam == null || planParam.isEmpty ? null : planParam);
    _status = WorkoutLoadStatus.ready;
    _syncTimer();
    _syncWakeLock();
    notifyListeners();
  }

  void _restore(String? planParam) {
    final persisted = _store.readWorkoutSession();
    bool exists(String id) => _plans.any((p) => p.id == id);
    String? id;
    if (planParam != null) {
      if (exists(planParam)) id = planParam;
    } else if (persisted != null && exists(persisted.planId)) {
      id = persisted.planId;
    }
    id ??= _plans.isEmpty ? null : _plans.first.id;
    _selectedPlanId = id;
    final plan = selectedPlan;
    if (plan == null) {
      _state = null;
      return;
    }
    // A plan edited since the session was saved may no longer have that step.
    final usable =
        persisted != null &&
        persisted.planId == plan.id &&
        persisted.activityIndex >= 0 &&
        persisted.activityIndex < plan.activities.length;
    _state = usable
        ? session.reconcile(persisted, plan, _nowMs())
        : session.initialState(plan);
    _persist();
  }

  /// Re-reads the plans after they changed elsewhere (Administration) without
  /// a loading state. The running session is kept only when its plan is
  /// unchanged; an edited plan restarts from the top because the saved
  /// position and remaining time may no longer fit it.
  Future<void> refreshPlans() async {
    if (_status != WorkoutLoadStatus.ready) return;
    final List<TrainingPlan> plans;
    try {
      plans = await _loadPlans();
    } on Object {
      return;
    }
    if (_disposed) return;
    final previous = selectedPlan;
    _plans = plans;
    final current = selectedPlan;
    if (current == null) {
      _selectedPlanId = plans.isEmpty ? null : plans.first.id;
      final fallback = selectedPlan;
      _state = fallback == null ? null : session.initialState(fallback);
    } else if (previous == null ||
        jsonEncode(previous.toJson()) != jsonEncode(current.toJson())) {
      _state = session.initialState(current);
    }
    _persist();
    _syncTimer();
    _syncWakeLock();
    notifyListeners();
  }

  /// Picking another plan always starts it from the top, silently.
  void selectPlan(String planId) {
    if (planId == _selectedPlanId) return;
    final plan = _plans.where((p) => p.id == planId).firstOrNull;
    if (plan == null) return;
    _selectedPlanId = planId;
    _state = session.initialState(plan);
    _persist();
    _syncTimer();
    _syncWakeLock();
    notifyListeners();
  }

  void playPause() => _run((s, plan) => session.playPause(s, plan, _nowMs()));

  void stop() => _run((s, plan) => session.stop(s, plan));

  void skipForward() =>
      _run((s, plan) => session.skipForward(s, plan, _nowMs()));

  void skipBackward() =>
      _run((s, plan) => session.skipBackward(s, plan, _nowMs()));

  void toggleSound() {
    _soundEnabled = !_soundEnabled;
    _sounds.enabled = _soundEnabled;
    unawaited(_store.setSoundEnabled(_soundEnabled).catchError((Object _) {}));
    notifyListeners();
  }

  @visibleForTesting
  void tickNow() => _run((s, plan) => session.tick(s, plan, _nowMs()));

  void _run(
    session.Transition Function(session.WorkoutState state, TrainingPlan plan)
    step,
  ) {
    final current = _state;
    final plan = selectedPlan;
    if (current == null || plan == null) return;
    _apply(step(current, plan));
  }

  void _apply(session.Transition transition) {
    final changed = transition.state != _state;
    _state = transition.state;
    for (final sound in transition.sounds) {
      unawaited(_sounds.play(sound));
    }
    if (changed) _persist();
    _syncTimer();
    _syncWakeLock();
    if (changed) notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final current = _state;
    final plan = selectedPlan;
    if (current == null || plan == null || !current.isPlaying) return;
    // Timers do not run reliably while backgrounded, so catch up from the clock.
    final caughtUp = session.reconcile(
      session.PersistedSession.fromState(current),
      plan,
      _nowMs(),
    );
    if (caughtUp != current) {
      _state = caughtUp;
      _persist();
      _syncTimer();
      notifyListeners();
    }
    _syncWakeLock();
    // The OS drops the lock while the app is away, so ask for it again.
    if (_wakeLockHeld) unawaited(_wakeLock.enable().catchError((Object _) {}));
  }

  void _persist() {
    final current = _state;
    if (current == null) return;
    unawaited(
      _store
          .writeWorkoutSession(session.PersistedSession.fromState(current))
          .catchError((Object _) {}),
    );
  }

  bool get _running => _state != null && _state!.isPlaying;

  void _syncTimer() {
    if (_running) {
      _timer ??= Timer.periodic(tickInterval, (_) => tickNow());
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _syncWakeLock() {
    final wanted = _running && !_state!.isCompleted;
    if (wanted == _wakeLockHeld) return;
    _wakeLockHeld = wanted;
    final call = wanted ? _wakeLock.enable() : _wakeLock.disable();
    unawaited(call.catchError((Object _) {}));
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _timer = null;
    if (_wakeLockHeld) {
      unawaited(_wakeLock.disable().catchError((Object _) {}));
    }
    unawaited(_sounds.dispose());
    super.dispose();
  }
}
