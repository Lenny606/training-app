import 'dart:convert';

import 'package:apex/domain/plan.dart';
import 'package:apex/domain/workout_session.dart';
import 'package:flutter_test/flutter_test.dart';

const _now = 1700000000000;

Activity _exercise(String id, String name, int duration) => Activity(
  id: id,
  name: name,
  duration: duration,
  type: ActivityType.exercise,
);

Activity _rest(String id, int duration) =>
    Activity(id: id, name: 'Rest', duration: duration, type: ActivityType.rest);

// Same durations and order as the first plan in the web app's DEFAULT_PLANS.
final plan = TrainingPlan(
  id: 'push-legs-split',
  name: 'Push/Pull/Legs - Day 1: Push',
  description: 'Hypertrophy focused chest, shoulders, and triceps program.',
  daysPerWeek: 3,
  activities: [
    _exercise('bench-press', 'Barbell Bench Press', 180),
    _rest('rest-1', 90),
    _exercise('incline-press', 'Incline Dumbbell Press', 150),
    _rest('rest-2', 90),
    _exercise('overhead-press', 'Overhead Dumbbell Press', 120),
    _exercise('lateral-raise', 'Lateral Raises', 90),
  ],
);

const emptyPlan = TrainingPlan(
  id: 'empty',
  name: 'Empty',
  description: '',
  daysPerWeek: 1,
  activities: [],
);

WorkoutState _state({
  int index = 0,
  int? remaining,
  bool playing = false,
  bool completed = false,
  int? endsAt,
}) => WorkoutState(
  planId: plan.id,
  activityIndex: index,
  secondsRemaining: remaining ?? plan.activities[index].duration,
  isPlaying: playing,
  isCompleted: completed,
  endsAtMs: endsAt,
);

void main() {
  group('initialState', () {
    test('starts paused on the first activity', () {
      expect(initialState(plan), _state());
    });

    test('empty plan has zero seconds', () {
      expect(initialState(emptyPlan).secondsRemaining, 0);
    });
  });

  group('playPause', () {
    test('plan without activities is a no-op', () {
      final s = initialState(emptyPlan);
      final t = playPause(s, emptyPlan, _now);
      expect(t.state, s);
      expect(t.sounds, isEmpty);
    });

    test('completed restarts from the first activity', () {
      final done = _state(index: 5, remaining: 0, completed: true);
      final t = playPause(done, plan, _now);
      expect(t.state, _state(playing: true, endsAt: _now + 180 * 1000));
      expect(t.sounds, [WorkoutSound.low]);
    });

    test('start anchors endsAt to the remaining seconds', () {
      final paused = _state(index: 2, remaining: 77);
      final t = playPause(paused, plan, _now);
      expect(
        t.state,
        _state(index: 2, remaining: 77, playing: true, endsAt: _now + 77000),
      );
      expect(t.sounds, [WorkoutSound.low]);
    });

    test('pause clears endsAt and keeps the remaining seconds', () {
      final running = _state(
        index: 2,
        remaining: 77,
        playing: true,
        endsAt: _now + 77000,
      );
      final t = playPause(running, plan, _now);
      expect(t.state, _state(index: 2, remaining: 77));
      expect(t.sounds, [WorkoutSound.low]);
    });
  });

  group('stop', () {
    test('resets to the first activity, paused, with low beep', () {
      final running = _state(
        index: 3,
        remaining: 12,
        playing: true,
        endsAt: _now + 12000,
      );
      final t = stop(running, plan);
      expect(t.state, _state());
      expect(t.sounds, [WorkoutSound.low]);
    });

    test('also resets a completed session', () {
      final t = stop(_state(index: 5, remaining: 0, completed: true), plan);
      expect(t.state, _state());
    });
  });

  group('skipForward', () {
    test('on the last activity completes the workout with complete sound', () {
      final last = _state(
        index: 5,
        remaining: 40,
        playing: true,
        endsAt: _now + 40000,
      );
      final t = skipForward(last, plan, _now);
      expect(t.state, _state(index: 5, remaining: 40, completed: true));
      expect(t.sounds, [WorkoutSound.complete]);
    });

    test('while paused moves on without starting the clock', () {
      final t = skipForward(_state(remaining: 100), plan, _now);
      expect(t.state, _state(index: 1));
      expect(t.state.endsAtMs, isNull);
      expect(t.sounds, [WorkoutSound.high]);
    });

    test('while playing sets a new endsAt', () {
      final running = _state(playing: true, endsAt: _now + 100000);
      final t = skipForward(running, plan, _now);
      expect(
        t.state,
        _state(index: 1, playing: true, endsAt: _now + 90 * 1000),
      );
      expect(t.sounds, [WorkoutSound.high]);
    });
  });

  group('skipBackward', () {
    test('at index 0 does nothing', () {
      final s = _state(remaining: 100, playing: true, endsAt: _now + 100000);
      final t = skipBackward(s, plan, _now);
      expect(t.state, s);
      expect(t.sounds, isEmpty);
    });

    test('while paused goes back without starting the clock', () {
      final t = skipBackward(_state(index: 2, remaining: 5), plan, _now);
      expect(t.state, _state(index: 1));
      expect(t.sounds, [WorkoutSound.high]);
    });

    test('while playing sets a new endsAt', () {
      final running = _state(
        index: 2,
        remaining: 5,
        playing: true,
        endsAt: _now + 5000,
      );
      final t = skipBackward(running, plan, _now);
      expect(
        t.state,
        _state(index: 1, playing: true, endsAt: _now + 90 * 1000),
      );
      expect(t.sounds, [WorkoutSound.high]);
    });

    test(
      'from a completed last activity leaves completion and stays paused',
      () {
        final t = skipBackward(
          _state(index: 5, remaining: 0, completed: true),
          plan,
          _now,
        );
        expect(t.state, _state(index: 4));
      },
    );
  });

  group('tick', () {
    test('does nothing when paused', () {
      final s = _state(remaining: 50);
      final t = tick(s, plan, _now);
      expect(t.state, s);
      expect(t.sounds, isEmpty);
    });

    test('does nothing when completed', () {
      final s = _state(index: 5, remaining: 0, completed: true);
      expect(tick(s, plan, _now).state, s);
    });

    test('does nothing when playing without an endsAt', () {
      final s = _state(remaining: 50, playing: true);
      final t = tick(s, plan, _now);
      expect(t.state, s);
      expect(t.sounds, isEmpty);
    });

    test('updates remaining seconds from the wall clock', () {
      final s = _state(playing: true, endsAt: _now + 100000);
      final t = tick(s, plan, _now + 40000);
      expect(
        t.state,
        _state(remaining: 60, playing: true, endsAt: _now + 100000),
      );
      expect(t.sounds, isEmpty);
    });

    test('rounds the remaining time to the nearest second', () {
      final s = _state(playing: true, endsAt: _now + 10000);
      expect(tick(s, plan, _now + 8600).state.secondsRemaining, 1);
      expect(tick(s, plan, _now + 8400).state.secondsRemaining, 2);
    });

    test('moves to the next activity at zero with high beep', () {
      final s = _state(playing: true, endsAt: _now + 1000);
      final t = tick(s, plan, _now + 1000);
      expect(
        t.state,
        _state(index: 1, playing: true, endsAt: _now + 1000 + 90 * 1000),
      );
      expect(t.sounds, [WorkoutSound.high]);
    });

    test('advances when the deadline has already passed', () {
      final s = _state(playing: true, endsAt: _now - 500);
      final t = tick(s, plan, _now);
      expect(t.state.activityIndex, 1);
      expect(t.state.endsAtMs, _now + 90 * 1000);
    });

    test('on the last activity completes with high and complete beeps', () {
      final s = _state(
        index: 5,
        remaining: 1,
        playing: true,
        endsAt: _now + 1000,
      );
      final t = tick(s, plan, _now + 1000);
      expect(t.state, _state(index: 5, remaining: 0, completed: true));
      expect(t.sounds, [WorkoutSound.high, WorkoutSound.complete]);
    });
  });

  group('reconcile', () {
    PersistedSession persisted({
      int index = 0,
      bool playing = false,
      bool completed = false,
      int? endsAt,
      int remaining = 0,
    }) => PersistedSession(
      planId: plan.id,
      activityIndex: index,
      isPlaying: playing,
      isCompleted: completed,
      endsAt: endsAt,
      remaining: remaining,
    );

    test('completed stays completed with zero seconds', () {
      final r = reconcile(
        persisted(index: 5, completed: true, remaining: 33),
        plan,
        _now,
      );
      expect(r, _state(index: 5, remaining: 0, completed: true));
    });

    test('paused session keeps its remaining seconds', () {
      final r = reconcile(
        persisted(index: 2, remaining: 77, endsAt: _now - 99999),
        plan,
        _now,
      );
      expect(r, _state(index: 2, remaining: 77));
    });

    test('playing without endsAt is treated as paused', () {
      final r = reconcile(
        persisted(index: 1, playing: true, remaining: 30),
        plan,
        _now,
      );
      expect(r, _state(index: 1, remaining: 30));
    });

    test('running in the middle of an activity keeps its deadline', () {
      final r = reconcile(
        persisted(playing: true, endsAt: _now + 100000, remaining: 180),
        plan,
        _now,
      );
      expect(r, _state(remaining: 100, playing: true, endsAt: _now + 100000));
    });

    test('rounds remaining seconds like the web app', () {
      final r = reconcile(
        persisted(playing: true, endsAt: _now + 1500),
        plan,
        _now,
      );
      expect(r.secondsRemaining, 2);
    });

    test('skips over two elapsed activities', () {
      final r = reconcile(
        persisted(playing: true, endsAt: _now - 100000),
        plan,
        _now,
      );
      expect(
        r,
        _state(
          index: 2,
          remaining: 140,
          playing: true,
          endsAt: _now - 100000 + 90000 + 150000,
        ),
      );
    });

    test('running past the end completes on the last reached activity', () {
      final r = reconcile(
        persisted(playing: true, endsAt: _now - 10000000),
        plan,
        _now,
      );
      expect(r, _state(index: 5, remaining: 0, completed: true));
    });

    test('deadline passed on the last activity completes', () {
      final r = reconcile(
        persisted(index: 5, playing: true, endsAt: _now - 1),
        plan,
        _now,
      );
      expect(r, _state(index: 5, remaining: 0, completed: true));
    });

    test('deadline exactly now moves to the next activity', () {
      final r = reconcile(persisted(playing: true, endsAt: _now), plan, _now);
      expect(r.activityIndex, 1);
      expect(r.secondsRemaining, 90);
      expect(r.endsAtMs, _now + 90000);
    });
  });

  group('PersistedSession', () {
    test('round-trips the web workout-session-v1 shape', () {
      const raw =
          '{"planId":"push-legs-split","activityIndex":2,"isPlaying":true,'
          '"isCompleted":false,"endsAt":1700000100000,"remaining":77}';
      final session = PersistedSession.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      expect(session.endsAt, 1700000100000);
      expect(jsonEncode(session.toJson()), raw);
    });

    test('writes a null endsAt explicitly, as the web app does', () {
      const raw =
          '{"planId":"p","activityIndex":0,"isPlaying":false,'
          '"isCompleted":false,"endsAt":null,"remaining":180}';
      final session = PersistedSession.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      expect(session.endsAt, isNull);
      expect(jsonEncode(session.toJson()), raw);
    });

    test('fromState drops endsAt while paused', () {
      final running = _state(playing: true, endsAt: _now + 5000);
      expect(PersistedSession.fromState(running).endsAt, _now + 5000);
      expect(PersistedSession.fromState(_state(remaining: 7)).toJson(), {
        'planId': plan.id,
        'activityIndex': 0,
        'isPlaying': false,
        'isCompleted': false,
        'endsAt': null,
        'remaining': 7,
      });
    });
  });
}
