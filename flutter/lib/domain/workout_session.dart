import 'plan.dart';

enum WorkoutSound { low, high, complete }

class WorkoutState {
  const WorkoutState({
    required this.planId,
    required this.activityIndex,
    required this.secondsRemaining,
    required this.isPlaying,
    required this.isCompleted,
    this.endsAtMs,
  });

  final String planId;
  final int activityIndex;
  final int secondsRemaining;
  final bool isPlaying;
  final bool isCompleted;

  /// Epoch ms when the current activity ends; only set while playing.
  final int? endsAtMs;

  @override
  bool operator ==(Object other) =>
      other is WorkoutState &&
      other.planId == planId &&
      other.activityIndex == activityIndex &&
      other.secondsRemaining == secondsRemaining &&
      other.isPlaying == isPlaying &&
      other.isCompleted == isCompleted &&
      other.endsAtMs == endsAtMs;

  @override
  int get hashCode => Object.hash(
    planId,
    activityIndex,
    secondsRemaining,
    isPlaying,
    isCompleted,
    endsAtMs,
  );

  @override
  String toString() =>
      'WorkoutState($planId, #$activityIndex, ${secondsRemaining}s, '
      'playing: $isPlaying, completed: $isCompleted, endsAt: $endsAtMs)';
}

class Transition {
  const Transition(this.state, [this.sounds = const []]);

  final WorkoutState state;
  final List<WorkoutSound> sounds;
}

/// Shape of the `workout-session-v1` storage entry shared with the web app.
class PersistedSession {
  const PersistedSession({
    required this.planId,
    required this.activityIndex,
    required this.isPlaying,
    required this.isCompleted,
    required this.endsAt,
    required this.remaining,
  });

  factory PersistedSession.fromJson(Map<String, dynamic> json) =>
      PersistedSession(
        planId: json['planId'] as String,
        activityIndex: (json['activityIndex'] as num).toInt(),
        isPlaying: json['isPlaying'] as bool,
        isCompleted: json['isCompleted'] as bool,
        endsAt: (json['endsAt'] as num?)?.toInt(),
        remaining: (json['remaining'] as num).toInt(),
      );

  factory PersistedSession.fromState(WorkoutState s) => PersistedSession(
    planId: s.planId,
    activityIndex: s.activityIndex,
    isPlaying: s.isPlaying,
    isCompleted: s.isCompleted,
    endsAt: s.isPlaying ? s.endsAtMs : null,
    remaining: s.secondsRemaining,
  );

  final String planId;
  final int activityIndex;
  final bool isPlaying;
  final bool isCompleted;

  /// Epoch ms when the current activity ends; only meaningful while playing.
  final int? endsAt;

  /// Seconds left in the current activity; used when paused.
  final int remaining;

  // `endsAt` is written even when null, matching what the web app stores.
  Map<String, dynamic> toJson() => {
    'planId': planId,
    'activityIndex': activityIndex,
    'isPlaying': isPlaying,
    'isCompleted': isCompleted,
    'endsAt': endsAt,
    'remaining': remaining,
  };
}

WorkoutState initialState(TrainingPlan plan) => WorkoutState(
  planId: plan.id,
  activityIndex: 0,
  secondsRemaining: _durationAt(plan, 0),
  isPlaying: false,
  isCompleted: false,
);

int _durationAt(TrainingPlan plan, int index) =>
    index >= 0 && index < plan.activities.length
    ? plan.activities[index].duration
    : 0;

int _endsAt(int nowMs, int seconds) => nowMs + seconds * 1000;

WorkoutState _jumpTo(WorkoutState s, TrainingPlan plan, int index, int nowMs) {
  final duration = _durationAt(plan, index);
  return WorkoutState(
    planId: s.planId,
    activityIndex: index,
    secondsRemaining: duration,
    isPlaying: s.isPlaying,
    isCompleted: false,
    endsAtMs: s.isPlaying ? _endsAt(nowMs, duration) : null,
  );
}

WorkoutState _completed(WorkoutState s, {required int secondsRemaining}) =>
    WorkoutState(
      planId: s.planId,
      activityIndex: s.activityIndex,
      secondsRemaining: secondsRemaining,
      isPlaying: false,
      isCompleted: true,
    );

Transition playPause(WorkoutState s, TrainingPlan plan, int nowMs) {
  if (plan.activities.isEmpty) return Transition(s);
  if (s.isCompleted) {
    final duration = _durationAt(plan, 0);
    return Transition(
      WorkoutState(
        planId: s.planId,
        activityIndex: 0,
        secondsRemaining: duration,
        isPlaying: true,
        isCompleted: false,
        endsAtMs: _endsAt(nowMs, duration),
      ),
      const [WorkoutSound.low],
    );
  }
  final playing = !s.isPlaying;
  return Transition(
    WorkoutState(
      planId: s.planId,
      activityIndex: s.activityIndex,
      secondsRemaining: s.secondsRemaining,
      isPlaying: playing,
      isCompleted: false,
      endsAtMs: playing ? _endsAt(nowMs, s.secondsRemaining) : null,
    ),
    const [WorkoutSound.low],
  );
}

Transition stop(WorkoutState s, TrainingPlan plan) => Transition(
  WorkoutState(
    planId: s.planId,
    activityIndex: 0,
    secondsRemaining: _durationAt(plan, 0),
    isPlaying: false,
    isCompleted: false,
  ),
  const [WorkoutSound.low],
);

Transition skipForward(WorkoutState s, TrainingPlan plan, int nowMs) {
  if (s.activityIndex >= plan.activities.length - 1) {
    return Transition(
      _completed(s, secondsRemaining: s.secondsRemaining),
      const [WorkoutSound.complete],
    );
  }
  return Transition(_jumpTo(s, plan, s.activityIndex + 1, nowMs), const [
    WorkoutSound.high,
  ]);
}

Transition skipBackward(WorkoutState s, TrainingPlan plan, int nowMs) {
  if (s.activityIndex <= 0) return Transition(s);
  return Transition(_jumpTo(s, plan, s.activityIndex - 1, nowMs), const [
    WorkoutSound.high,
  ]);
}

Transition tick(WorkoutState s, TrainingPlan plan, int nowMs) {
  final endsAt = s.endsAtMs;
  if (!s.isPlaying || s.isCompleted || endsAt == null) return Transition(s);

  final remainingMs = endsAt - nowMs;
  final remaining = remainingMs <= 0 ? 0 : (remainingMs / 1000).round();
  if (remaining > 0) {
    return Transition(
      WorkoutState(
        planId: s.planId,
        activityIndex: s.activityIndex,
        secondsRemaining: remaining,
        isPlaying: true,
        isCompleted: false,
        endsAtMs: endsAt,
      ),
    );
  }

  final next = s.activityIndex + 1;
  if (next < plan.activities.length) {
    return Transition(_jumpTo(s, plan, next, nowMs), const [WorkoutSound.high]);
  }
  return Transition(_completed(s, secondsRemaining: 0), const [
    WorkoutSound.high,
    WorkoutSound.complete,
  ]);
}

/// Works out where the timer should be after the app was closed: fast-forwards
/// through activities that elapsed meanwhile and completes the workout if it ran past the end.
WorkoutState reconcile(PersistedSession p, TrainingPlan plan, int nowMs) {
  if (p.isCompleted) {
    return WorkoutState(
      planId: p.planId,
      activityIndex: p.activityIndex,
      secondsRemaining: 0,
      isPlaying: false,
      isCompleted: true,
    );
  }
  final persistedEndsAt = p.endsAt;
  if (!p.isPlaying || persistedEndsAt == null) {
    return WorkoutState(
      planId: p.planId,
      activityIndex: p.activityIndex,
      secondsRemaining: p.remaining,
      isPlaying: false,
      isCompleted: false,
    );
  }

  var activityIndex = p.activityIndex;
  var endsAt = persistedEndsAt;
  while (endsAt <= nowMs) {
    final next = activityIndex + 1;
    if (next >= plan.activities.length) {
      return WorkoutState(
        planId: p.planId,
        activityIndex: activityIndex,
        secondsRemaining: 0,
        isPlaying: false,
        isCompleted: true,
      );
    }
    activityIndex = next;
    endsAt += plan.activities[next].duration * 1000;
  }
  final remaining = ((endsAt - nowMs) / 1000).round();
  return WorkoutState(
    planId: p.planId,
    activityIndex: activityIndex,
    secondsRemaining: remaining < 0 ? 0 : remaining,
    isPlaying: true,
    isCompleted: false,
    endsAtMs: endsAt,
  );
}
