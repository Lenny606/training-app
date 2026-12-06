import 'dart:convert';

import 'package:apex/data/api_exception.dart';
import 'package:apex/domain/plan.dart';
import 'package:apex/domain/workout_session.dart';
import 'package:apex/features/workout/sound_player.dart';
import 'package:apex/features/workout/workout_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'workout_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('loading', () {
    test('selects the first plan and starts idle', () async {
      final h = await Harness.create(
        plans: [threeStepPlan('p1'), threeStepPlan('p2')],
      );
      addTearDown(h.controller.dispose);
      await h.controller.load();

      expect(h.controller.status, WorkoutLoadStatus.ready);
      expect(h.controller.selectedPlanId, 'p1');
      expect(h.controller.state?.isPlaying, isFalse);
      expect(h.controller.state?.secondsRemaining, 3);
    });

    test('no plans leaves the state empty', () async {
      final h = await Harness.create(plans: []);
      addTearDown(h.controller.dispose);
      await h.controller.load();

      expect(h.controller.status, WorkoutLoadStatus.ready);
      expect(h.controller.state, isNull);
      h.controller.playPause();
      expect(h.backend.played, isEmpty);
    });

    test('a failed load reports the error and can be retried', () async {
      var attempts = 0;
      final h = await Harness.create(
        loadPlans: () async {
          attempts++;
          if (attempts == 1) throw const NetworkException();
          return [threeStepPlan()];
        },
      );
      addTearDown(h.controller.dispose);

      await h.controller.load();
      expect(h.controller.status, WorkoutLoadStatus.error);
      expect(h.controller.error, isA<NetworkException>());

      await h.controller.load();
      expect(h.controller.status, WorkoutLoadStatus.ready);
      expect(h.controller.error, isNull);
    });
  });

  group('running a session', () {
    test('start, ticks, step change with a high beep', () async {
      final h = await Harness.create();
      addTearDown(h.controller.dispose);
      await h.controller.load();

      h.controller.playPause();
      expect(h.controller.state!.isPlaying, isTrue);
      expect(h.backend.played, [WorkoutSound.low]);

      h.clock.now = 1000;
      h.controller.tickNow();
      expect(h.controller.state!.secondsRemaining, 2);
      h.clock.now = 2000;
      h.controller.tickNow();
      expect(h.controller.state!.secondsRemaining, 1);
      expect(h.backend.played, [WorkoutSound.low]);

      h.clock.now = 3000;
      h.controller.tickNow();
      expect(h.controller.state!.activityIndex, 1);
      expect(h.controller.state!.secondsRemaining, 2);
      expect(h.backend.played, [WorkoutSound.low, WorkoutSound.high]);
    });

    test('running out plays high then complete and stops', () async {
      final h = await Harness.create();
      addTearDown(h.controller.dispose);
      await h.controller.load();
      h.controller.playPause();

      for (final ms in [3000, 5000, 7000]) {
        h.clock.now = ms;
        h.controller.tickNow();
      }

      final state = h.controller.state!;
      expect(state.isCompleted, isTrue);
      expect(state.isPlaying, isFalse);
      expect(h.backend.played, [
        WorkoutSound.low,
        WorkoutSound.high,
        WorkoutSound.high,
        WorkoutSound.high,
        WorkoutSound.complete,
      ]);
    });

    test(
      'pause keeps the remaining time and resume restarts the clock',
      () async {
        final h = await Harness.create();
        addTearDown(h.controller.dispose);
        await h.controller.load();

        h.controller.playPause();
        h.clock.now = 1000;
        h.controller.tickNow();
        h.controller.playPause();
        expect(h.controller.state!.isPlaying, isFalse);
        expect(h.controller.state!.secondsRemaining, 2);

        h.clock.now = 9000;
        h.controller.playPause();
        expect(h.controller.state!.endsAtMs, 11000);
      },
    );

    test('stop resets to the first step', () async {
      final h = await Harness.create();
      addTearDown(h.controller.dispose);
      await h.controller.load();
      h.controller.playPause();
      h.controller.skipForward();

      h.controller.stop();

      final state = h.controller.state!;
      expect(state.activityIndex, 0);
      expect(state.secondsRemaining, 3);
      expect(state.isPlaying, isFalse);
    });

    test('muting silences the beeps and is remembered', () async {
      final h = await Harness.create();
      addTearDown(h.controller.dispose);
      await h.controller.load();

      h.controller.toggleSound();
      h.controller.playPause();

      expect(h.controller.soundEnabled, isFalse);
      expect(h.backend.played, isEmpty);
      expect(h.store.soundEnabled, isFalse);
    });

    test('sound-enabled is read from the store', () async {
      final store = await openStore({'sound-enabled': false});
      final h = await Harness.create(store: store);
      addTearDown(h.controller.dispose);
      await h.controller.load();

      expect(h.controller.soundEnabled, isFalse);
      h.controller.playPause();
      expect(h.backend.played, isEmpty);
    });

    testWidgets('the periodic timer follows the clock only while playing', (
      tester,
    ) async {
      final h = await Harness.create();
      addTearDown(h.controller.dispose);
      await h.controller.load();

      h.clock.now = 5000;
      await tester.pump(const Duration(seconds: 1));
      expect(h.controller.state!.secondsRemaining, 3);

      h.controller.playPause();
      h.clock.now = 6000;
      await tester.pump(const Duration(milliseconds: 250));
      expect(h.controller.state!.secondsRemaining, 2);

      h.controller.playPause();
      h.clock.now = 9000;
      await tester.pump(const Duration(seconds: 1));
      expect(h.controller.state!.secondsRemaining, 2);
    });
  });

  group('wake lock', () {
    test('held while playing, released on pause and on completion', () async {
      final h = await Harness.create();
      addTearDown(h.controller.dispose);
      await h.controller.load();
      expect(h.wakeLock.calls, isEmpty);

      h.controller.playPause();
      expect(h.wakeLock.held, isTrue);

      h.controller.playPause();
      expect(h.wakeLock.held, isFalse);

      h.controller.playPause();
      h.controller.skipForward();
      h.controller.skipForward();
      h.controller.skipForward();
      expect(h.controller.state!.isCompleted, isTrue);
      expect(h.wakeLock.held, isFalse);
      expect(h.wakeLock.calls, ['enable', 'disable', 'enable', 'disable']);
    });

    test('released when the controller is disposed mid-session', () async {
      final h = await Harness.create();
      await h.controller.load();
      h.controller.playPause();

      h.controller.dispose();

      expect(h.wakeLock.held, isFalse);
      expect(h.backend.disposed, isTrue);
    });
  });

  group('persistence', () {
    test('stores the session in the web shape', () async {
      final h = await Harness.create();
      addTearDown(h.controller.dispose);
      await h.controller.load();
      h.controller.playPause();
      h.clock.now = 1000;
      h.controller.tickNow();
      await Future<void>.delayed(Duration.zero);

      final prefs = await SharedPreferences.getInstance();
      final json =
          jsonDecode(prefs.getString('workout-session-v1')!)
              as Map<String, dynamic>;
      expect(json, {
        'planId': 'p1',
        'activityIndex': 0,
        'isPlaying': true,
        'isCompleted': false,
        'endsAt': 3000,
        'remaining': 2,
      });
    });

    test(
      'a new controller reconciles the saved session with the clock',
      () async {
        final first = await Harness.create();
        await first.controller.load();
        first.controller.playPause();
        first.clock.now = 1000;
        first.controller.tickNow();
        await Future<void>.delayed(Duration.zero);
        first.controller.dispose();

        // The app was killed; 4 s later it is opened again.
        final second = await Harness.create(
          store: first.store,
          clock: FakeClock(4000),
        );
        addTearDown(second.controller.dispose);
        await second.controller.load();

        final state = second.controller.state!;
        expect(state.activityIndex, 1);
        expect(state.secondsRemaining, 1);
        expect(state.isPlaying, isTrue);
        expect(second.wakeLock.held, isTrue);
      },
    );

    test('a session that ran past the end comes back completed', () async {
      final first = await Harness.create();
      await first.controller.load();
      first.controller.playPause();
      await Future<void>.delayed(Duration.zero);
      first.controller.dispose();

      final second = await Harness.create(
        store: first.store,
        clock: FakeClock(60000),
      );
      addTearDown(second.controller.dispose);
      await second.controller.load();

      expect(second.controller.state!.isCompleted, isTrue);
      expect(second.controller.state!.isPlaying, isFalse);
      expect(second.wakeLock.calls, isEmpty);
    });

    test('a paused session keeps its remaining time', () async {
      final first = await Harness.create();
      await first.controller.load();
      first.controller.playPause();
      first.clock.now = 2000;
      first.controller.tickNow();
      first.controller.playPause();
      await Future<void>.delayed(Duration.zero);
      first.controller.dispose();

      final second = await Harness.create(
        store: first.store,
        clock: FakeClock(90000),
      );
      addTearDown(second.controller.dispose);
      await second.controller.load();

      expect(second.controller.state!.secondsRemaining, 1);
      expect(second.controller.state!.isPlaying, isFalse);
    });

    test('the saved plan is reselected when there is no ?plan=', () async {
      final store = await openStore({
        'workout-session-v1': jsonEncode({
          'planId': 'p2',
          'activityIndex': 1,
          'isPlaying': false,
          'isCompleted': false,
          'endsAt': null,
          'remaining': 1,
        }),
      });
      final h = await Harness.create(
        store: store,
        plans: [threeStepPlan('p1'), threeStepPlan('p2')],
      );
      addTearDown(h.controller.dispose);
      await h.controller.load();

      expect(h.controller.selectedPlanId, 'p2');
      expect(h.controller.state!.activityIndex, 1);
      expect(h.controller.state!.secondsRemaining, 1);
    });

    test('?plan= wins over the saved session and starts fresh', () async {
      final store = await openStore({
        'workout-session-v1': jsonEncode({
          'planId': 'p2',
          'activityIndex': 1,
          'isPlaying': false,
          'isCompleted': false,
          'endsAt': null,
          'remaining': 1,
        }),
      });
      final h = await Harness.create(
        store: store,
        plans: [threeStepPlan('p1'), threeStepPlan('p2')],
      );
      addTearDown(h.controller.dispose);
      await h.controller.load(planParam: 'p1');

      expect(h.controller.selectedPlanId, 'p1');
      expect(h.controller.state!.activityIndex, 0);
      expect(h.controller.state!.secondsRemaining, 3);
    });

    test('?plan= for the saved plan still restores it', () async {
      final store = await openStore({
        'workout-session-v1': jsonEncode({
          'planId': 'p2',
          'activityIndex': 2,
          'isPlaying': false,
          'isCompleted': false,
          'endsAt': null,
          'remaining': 1,
        }),
      });
      final h = await Harness.create(
        store: store,
        plans: [threeStepPlan('p1'), threeStepPlan('p2')],
      );
      addTearDown(h.controller.dispose);
      await h.controller.load(planParam: 'p2');

      expect(h.controller.state!.activityIndex, 2);
    });

    test('an unknown ?plan= falls back to the first plan', () async {
      final h = await Harness.create(
        plans: [threeStepPlan('p1'), threeStepPlan('p2')],
      );
      addTearDown(h.controller.dispose);
      await h.controller.load(planParam: 'gone');

      expect(h.controller.selectedPlanId, 'p1');
    });

    test('a saved step that no longer exists is ignored', () async {
      final store = await openStore({
        'workout-session-v1': jsonEncode({
          'planId': 'p1',
          'activityIndex': 9,
          'isPlaying': true,
          'isCompleted': false,
          'endsAt': 5000,
          'remaining': 1,
        }),
      });
      final h = await Harness.create(store: store);
      addTearDown(h.controller.dispose);
      await h.controller.load();

      expect(h.controller.state!.activityIndex, 0);
      expect(h.controller.state!.isPlaying, isFalse);
    });
  });

  group('switching plans', () {
    test('resets without a sound and releases the wake lock', () async {
      final h = await Harness.create(
        plans: [threeStepPlan('p1'), threeStepPlan('p2')],
      );
      addTearDown(h.controller.dispose);
      await h.controller.load();
      h.controller.playPause();
      h.clock.now = 1000;
      h.controller.tickNow();
      h.backend.played.clear();

      h.controller.selectPlan('p2');

      final state = h.controller.state!;
      expect(h.controller.selectedPlanId, 'p2');
      expect(state.planId, 'p2');
      expect(state.activityIndex, 0);
      expect(state.secondsRemaining, 3);
      expect(state.isPlaying, isFalse);
      expect(h.backend.played, isEmpty);
      expect(h.wakeLock.held, isFalse);
    });

    test('selecting the current or an unknown plan changes nothing', () async {
      final h = await Harness.create(
        plans: [threeStepPlan('p1'), threeStepPlan('p2')],
      );
      addTearDown(h.controller.dispose);
      await h.controller.load();
      h.controller.playPause();
      final before = h.controller.state;

      h.controller.selectPlan('p1');
      h.controller.selectPlan('nope');

      expect(h.controller.state, before);
    });
  });

  group('app lifecycle', () {
    test('resuming catches up with the wall clock', () async {
      final h = await Harness.create();
      addTearDown(h.controller.dispose);
      await h.controller.load();
      h.controller.playPause();

      h.clock.now = 4000;
      h.controller.didChangeAppLifecycleState(AppLifecycleState.resumed);

      expect(h.controller.state!.activityIndex, 1);
      expect(h.controller.state!.secondsRemaining, 1);
      expect(h.wakeLock.calls.last, 'enable');
    });

    test('resuming after the end completes the workout silently', () async {
      final h = await Harness.create();
      addTearDown(h.controller.dispose);
      await h.controller.load();
      h.controller.playPause();
      h.backend.played.clear();

      h.clock.now = 60000;
      h.controller.didChangeAppLifecycleState(AppLifecycleState.resumed);

      expect(h.controller.state!.isCompleted, isTrue);
      expect(h.backend.played, isEmpty);
      expect(h.wakeLock.held, isFalse);
    });

    test('other lifecycle states do nothing', () async {
      final h = await Harness.create();
      addTearDown(h.controller.dispose);
      await h.controller.load();
      h.controller.playPause();

      h.clock.now = 60000;
      h.controller.didChangeAppLifecycleState(AppLifecycleState.paused);

      expect(h.controller.state!.isCompleted, isFalse);
    });
  });

  group('AudioplayersBackend', () {
    test('skips the global audio context on the web', () async {
      var applied = 0;
      final backend = AudioplayersBackend(
        applyContext: () async => applied++,
        isWeb: true,
      );

      await backend.ensureConfigured();

      expect(applied, 0);
    });

    test('applies the audio context once elsewhere', () async {
      var applied = 0;
      final backend = AudioplayersBackend(
        applyContext: () async => applied++,
        isWeb: false,
      );

      await backend.ensureConfigured();
      await backend.ensureConfigured();

      expect(applied, 1);
    });

    test('survives a failing audio context', () async {
      final backend = AudioplayersBackend(
        applyContext: () async => throw StateError('no context'),
        isWeb: false,
      );

      await expectLater(backend.ensureConfigured(), completes);
    });
  });

  group('SoundPlayer', () {
    test('does nothing while disabled', () async {
      final backend = RecordingSoundBackend();
      final player = SoundPlayer(backend, enabled: false);

      await player.play(WorkoutSound.high);

      expect(backend.played, isEmpty);
      player.enabled = true;
      await player.play(WorkoutSound.high);
      expect(backend.played, [WorkoutSound.high]);
    });

    test('swallows playback errors', () async {
      final backend = RecordingSoundBackend()..throwOnPlay = true;
      final player = SoundPlayer(backend);

      await expectLater(player.play(WorkoutSound.low), completes);
    });
  });

  group('refreshPlans', () {
    test('shows new and renamed plans without a loading state', () async {
      var plans = [threeStepPlan('p1')];
      final h = await Harness.create(loadPlans: () async => plans);
      addTearDown(h.controller.dispose);
      await h.controller.load();
      final statuses = <WorkoutLoadStatus>[];
      h.controller.addListener(() => statuses.add(h.controller.status));

      plans = [threeStepPlan('p1'), threeStepPlan('p2')];
      await h.controller.refreshPlans();

      expect(h.controller.plans.map((p) => p.id), ['p1', 'p2']);
      expect(statuses, everyElement(WorkoutLoadStatus.ready));
    });

    test('keeps a running session when its plan did not change', () async {
      final h = await Harness.create(plans: [threeStepPlan('p1')]);
      addTearDown(h.controller.dispose);
      await h.controller.load();
      h.controller.playPause();
      h.clock.now += 1000;
      h.controller.tickNow();
      final before = h.controller.state;

      await h.controller.refreshPlans();

      expect(h.controller.state, before);
      expect(h.controller.state?.isPlaying, isTrue);
    });

    test('restarts a plan that was edited', () async {
      var plans = [threeStepPlan('p1')];
      final h = await Harness.create(loadPlans: () async => plans);
      addTearDown(h.controller.dispose);
      await h.controller.load();
      h.controller.playPause();
      h.controller.skipForward();

      plans = [
        plan('p1', [
          activity('a', duration: 10),
          activity('b', duration: 2, type: ActivityType.rest),
        ]),
      ];
      await h.controller.refreshPlans();

      expect(h.controller.state?.activityIndex, 0);
      expect(h.controller.state?.isPlaying, isFalse);
      expect(h.controller.state?.secondsRemaining, 10);
    });

    test(
      'falls back to the first plan when the selected one is gone',
      () async {
        var plans = [threeStepPlan('p1'), threeStepPlan('p2')];
        final h = await Harness.create(loadPlans: () async => plans);
        addTearDown(h.controller.dispose);
        await h.controller.load();
        h.controller.selectPlan('p2');

        plans = [threeStepPlan('p1')];
        await h.controller.refreshPlans();

        expect(h.controller.selectedPlanId, 'p1');
        expect(h.controller.state?.activityIndex, 0);
      },
    );

    test('an emptied list leaves no state', () async {
      var plans = [threeStepPlan('p1')];
      final h = await Harness.create(loadPlans: () async => plans);
      addTearDown(h.controller.dispose);
      await h.controller.load();

      plans = [];
      await h.controller.refreshPlans();

      expect(h.controller.state, isNull);
      expect(h.controller.selectedPlanId, isNull);
    });

    test('a failed refresh keeps what is shown', () async {
      var fail = false;
      final h = await Harness.create(
        loadPlans: () async {
          if (fail) throw const NetworkException();
          return [threeStepPlan('p1')];
        },
      );
      addTearDown(h.controller.dispose);
      await h.controller.load();

      fail = true;
      await h.controller.refreshPlans();

      expect(h.controller.status, WorkoutLoadStatus.ready);
      expect(h.controller.plans, hasLength(1));
    });

    test('does nothing before the first load', () async {
      var calls = 0;
      final h = await Harness.create(
        loadPlans: () async {
          calls++;
          return [threeStepPlan()];
        },
      );
      addTearDown(h.controller.dispose);
      await h.controller.refreshPlans();
      expect(calls, 0);
    });
  });
}
