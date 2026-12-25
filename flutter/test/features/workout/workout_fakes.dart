import 'package:apex/data/local_store.dart';
import 'package:apex/domain/plan.dart';
import 'package:apex/domain/workout_session.dart';
import 'package:apex/features/workout/sound_player.dart';
import 'package:apex/features/workout/wake_lock.dart';
import 'package:apex/features/workout/workout_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RecordingSoundBackend implements SoundBackend {
  final List<WorkoutSound> played = [];
  bool disposed = false;
  bool throwOnPlay = false;

  @override
  Future<void> play(WorkoutSound sound) async {
    if (throwOnPlay) throw StateError('no audio device');
    played.add(sound);
  }

  @override
  Future<void> dispose() async => disposed = true;
}

class FakeWakeLock implements WakeLock {
  final List<String> calls = [];

  bool get held => calls.isNotEmpty && calls.last == 'enable';

  @override
  Future<void> enable() async => calls.add('enable');

  @override
  Future<void> disable() async => calls.add('disable');
}

class FakeClock {
  FakeClock([this.now = 0]);

  int now;

  int call() => now;
}

Activity activity(
  String id, {
  int duration = 3,
  ActivityType type = ActivityType.exercise,
  List<Media>? media,
  int? sets,
  String? reps,
  String? weight,
  String? description,
}) => Activity(
  id: id,
  name: 'Activity $id',
  duration: duration,
  type: type,
  media: media,
  sets: sets,
  reps: reps,
  weight: weight,
  description: description,
);

TrainingPlan plan(
  String id,
  List<Activity> activities, {
  String? name,
  String description = '',
}) => TrainingPlan(
  id: id,
  name: name ?? 'Plan $id',
  description: description,
  daysPerWeek: 3,
  activities: activities,
);

/// Three steps of 3 s, 2 s and 2 s.
TrainingPlan threeStepPlan([String id = 'p1']) => plan(id, [
  activity('a', duration: 3),
  activity('b', duration: 2, type: ActivityType.rest),
  activity('c', duration: 2),
]);

Future<LocalStore> openStore([Map<String, Object> values = const {}]) async {
  SharedPreferences.setMockInitialValues(values);
  return LocalStore(await SharedPreferences.getInstance());
}

class Harness {
  Harness._(
    this.controller,
    this.backend,
    this.wakeLock,
    this.clock,
    this.store,
  );

  final WorkoutController controller;
  final RecordingSoundBackend backend;
  final FakeWakeLock wakeLock;
  final FakeClock clock;
  final LocalStore store;

  static Future<Harness> create({
    List<TrainingPlan>? plans,
    LocalStore? store,
    FakeClock? clock,
    Future<List<TrainingPlan>> Function()? loadPlans,
    Duration tickInterval = const Duration(milliseconds: 250),
  }) async {
    final resolvedStore = store ?? await openStore();
    final resolvedClock = clock ?? FakeClock();
    final backend = RecordingSoundBackend();
    final wakeLock = FakeWakeLock();
    final controller = WorkoutController(
      loadPlans: loadPlans ?? () async => plans ?? [threeStepPlan()],
      store: resolvedStore,
      sounds: SoundPlayer(backend),
      wakeLock: wakeLock,
      nowMs: resolvedClock.call,
      tickInterval: tickInterval,
    );
    return Harness._(
      controller,
      backend,
      wakeLock,
      resolvedClock,
      resolvedStore,
    );
  }
}
