import 'dart:convert';

import 'package:apex/domain/api_token.dart';
import 'package:apex/domain/chat_model_info.dart';
import 'package:apex/domain/plan.dart';
import 'package:apex/domain/user.dart';
import 'package:apex/domain/video.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const media = Media(
    id: 'media-1',
    fileName: 'file-1.webp',
    originalName: 'x.jpg',
    mimeType: 'image/webp',
    fileSize: 12345,
  );

  final fullJson = <String, dynamic>{
    'id': 'plan-1',
    'name': 'Push',
    'description': 'Chest day',
    'daysPerWeek': 3,
    'activities': [
      {
        'id': 'act-1',
        'name': 'Bench',
        'duration': 180,
        'type': 'exercise',
        'sets': 4,
        'reps': '8-10',
        'weight': '80 kg',
        'description': 'Slow negatives',
        'media': [media.toJson()],
      },
      {'id': 'act-2', 'name': 'Rest', 'duration': 90, 'type': 'rest'},
      {
        'id': 'act-3',
        'name': 'Read',
        'duration': 60,
        'type': 'learning',
        'media': <Object>[],
      },
    ],
  };

  group('TrainingPlan JSON', () {
    test('round-trips a plan with media and all optional fields', () {
      final plan = TrainingPlan.fromJson(fullJson);
      expect(plan.activities[0].media!.single.fileSize, 12345);
      expect(plan.activities[2].type, ActivityType.learning);
      expect(plan.toJson(), fullJson);
    });

    test('survives a real JSON encode/decode cycle', () {
      final decoded = jsonDecode(jsonEncode(fullJson)) as Map<String, dynamic>;
      expect(TrainingPlan.fromJson(decoded).toJson(), fullJson);
    });

    test('omits optional fields that are null', () {
      final json = TrainingPlan.fromJson(fullJson).toJson();
      final rest = (json['activities'] as List)[1] as Map<String, dynamic>;
      expect(rest.keys.toSet(), {'id', 'name', 'duration', 'type'});

      const bare = Activity(
        id: 'a',
        name: 'n',
        duration: 5,
        type: ActivityType.rest,
      );
      expect(bare.toJson().containsKey('sets'), isFalse);
      expect(bare.toJson().containsKey('media'), isFalse);
    });

    test('accepts a numeric duration sent as a double', () {
      final activity = Activity.fromJson({
        'id': 'a',
        'name': 'n',
        'duration': 45.0,
        'type': 'exercise',
      });
      expect(activity.duration, 45);
    });

    test('rejects an unknown activity type', () {
      expect(
        () => Activity.fromJson({
          'id': 'a',
          'name': 'n',
          'duration': 1,
          'type': 'yoga',
        }),
        throwsFormatException,
      );
    });

    test('totalDuration sums the activities', () {
      expect(TrainingPlan.fromJson(fullJson).totalDuration, 330);
    });

    test('copyWith keeps values and can clear optional fields', () {
      final activity = TrainingPlan.fromJson(fullJson).activities[0];
      expect(activity.copyWith(name: 'Squat').sets, 4);
      final cleared = activity.copyWith(sets: null, media: null);
      expect(cleared.sets, isNull);
      expect(cleared.media, isNull);
      expect(cleared.reps, '8-10');
    });
  });

  group('other DTOs', () {
    test('PublicUser round-trip', () {
      final json = {'id': 'user-1', 'email': 'a@b.cz', 'role': 'admin'};
      final user = PublicUser.fromJson(json);
      expect(user.role, Role.admin);
      expect(user.toJson(), json);
      expect(
        () => PublicUser.fromJson({...json, 'role': 'root'}),
        throwsFormatException,
      );
    });

    test('Video round-trip keeps url and ISO date', () {
      final json = {
        'id': 'v1',
        'youtubeId': 'dQw4w9WgXcQ',
        'title': 'Warm up',
        'url': 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
        'createdAt': '2026-12-06T10:20:30.123Z',
      };
      final video = Video.fromJson(json);
      expect(video.createdAt.isUtc, isTrue);
      expect(video.toJson(), json);
    });

    test('ApiTokenSummary round-trip with and without lastUsedAt', () {
      final used = {
        'id': 't1',
        'name': 'Claude Code',
        'lastUsedAt': '2026-12-06T10:00:00.000Z',
        'createdAt': '2026-12-01T08:00:00.000Z',
      };
      expect(ApiTokenSummary.fromJson(used).toJson(), used);

      final unused = {...used, 'lastUsedAt': null};
      final token = ApiTokenSummary.fromJson(unused);
      expect(token.lastUsedAt, isNull);
      expect(token.toJson(), unused);
    });

    test('ChatModelInfo round-trip', () {
      final json = {
        'id': 'gpt-4o-mini',
        'label': 'GPT-4o mini',
        'provider': 'openai',
      };
      expect(ChatModelInfo.fromJson(json).toJson(), json);
    });
  });
}
