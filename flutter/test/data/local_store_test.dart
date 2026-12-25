import 'dart:io';

import 'package:apex/domain/plan.dart';
import 'package:apex/domain/workout_session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  test('plans cache round-trips and keeps the owner id', () async {
    final h = await Harness.create((request) async => jsonResponse({}));
    final plan = TrainingPlan.fromJson(planJson());

    await h.local.writePlansCache('user-1', [plan]);
    final cache = h.local.readPlansCache();

    expect(cache!.userId, 'user-1');
    expect(cache.plans.single.id, 'plan-1');
    expect(cache.plans.single.activities.first.media!.single.id, 'media-1');
  });

  test('a corrupt cache is treated as absent', () async {
    final h = await Harness.create(
      (request) async => jsonResponse({}),
      prefs: {'plans-cache-v1': '{not json', 'workout-session-v1': '[1]'},
    );

    expect(h.local.readPlansCache(), isNull);
    expect(h.local.readWorkoutSession(), isNull);
  });

  test('workout session round-trips in the web shape', () async {
    final h = await Harness.create((request) async => jsonResponse({}));

    await h.local.writeWorkoutSession(
      const PersistedSession(
        planId: 'plan-1',
        activityIndex: 2,
        isPlaying: true,
        isCompleted: false,
        endsAt: 1765000000000,
        remaining: 45,
      ),
    );
    final restored = h.local.readWorkoutSession()!;

    expect(restored.activityIndex, 2);
    expect(restored.endsAt, 1765000000000);
    await h.local.clearWorkoutSession();
    expect(h.local.readWorkoutSession(), isNull);
  });

  test('chat model and per-model session ids', () async {
    final h = await Harness.create((request) async => jsonResponse({}));

    await h.local.setChatModel('gpt-5.2');
    await h.local.setChatSession('gpt-5.2', 'session-x');

    expect(h.local.chatModel, 'gpt-5.2');
    expect(h.local.chatSession('gpt-5.2'), 'session-x');
    expect(h.local.chatSession('other'), isNull);
  });

  test('lib/data does not import features', () {
    final files = Directory('lib/data')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    expect(files, isNotEmpty);
    for (final file in files) {
      expect(
        file.readAsStringSync(),
        isNot(contains('/features/')),
        reason: file.path,
      );
    }
  });
}
