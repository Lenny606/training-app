import 'package:apex/domain/admin_rules.dart';
import 'package:apex/domain/plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseDurationField', () {
    test('falls back to the default for empty, zero, negative or junk', () {
      expect(parseDurationField(''), 120);
      expect(parseDurationField('0'), 120);
      expect(parseDurationField('-5'), 120);
      expect(parseDurationField('abc'), 120);
    });

    test('parses positive numbers like parseInt', () {
      expect(parseDurationField('90'), 90);
      expect(parseDurationField(' 45 '), 45);
      expect(parseDurationField('30s'), 30);
      expect(parseDurationField('1.9'), 1);
      expect(parseDurationField('+7'), 7);
    });
  });

  group('parseSetsField', () {
    test('returns null for empty, zero, negative or junk', () {
      expect(parseSetsField(''), isNull);
      expect(parseSetsField('0'), isNull);
      expect(parseSetsField('-5'), isNull);
      expect(parseSetsField('abc'), isNull);
    });

    test('parses positive numbers', () {
      expect(parseSetsField('90'), 90);
      expect(parseSetsField('3x'), 3);
    });
  });

  test('defaultNewPlan seeds one exercise and one rest', () {
    final body = defaultNewPlan();
    expect(body['name'], 'New Training Plan');
    expect(body['daysPerWeek'], 3);
    expect(body.containsKey('id'), isFalse);

    final activities = (body['activities'] as List)
        .map((a) => Activity.fromJson(a as Map<String, dynamic>))
        .toList();
    expect(activities.map((a) => a.type), [
      ActivityType.exercise,
      ActivityType.rest,
    ]);
    expect(activities.map((a) => a.duration), [180, 90]);
    expect(activities[0].sets, 3);
    expect(activities[0].weight, '60 kg');
    expect(activities[0].id, startsWith('act-'));
    expect(activities[0].id, isNot(activities[1].id));
  });

  group('applyActivityField', () {
    const base = Activity(
      id: 'a',
      name: 'Squat',
      duration: 60,
      type: ActivityType.exercise,
      sets: 3,
      reps: '5',
    );

    test('duration goes through the default-on-invalid rule', () {
      expect(
        applyActivityField(base, ActivityField.duration, '90').duration,
        90,
      );
      expect(
        applyActivityField(base, ActivityField.duration, '').duration,
        120,
      );
      expect(
        applyActivityField(base, ActivityField.duration, '0').duration,
        120,
      );
    });

    test('sets are cleared by empty or invalid input', () {
      expect(applyActivityField(base, ActivityField.sets, '4').sets, 4);
      expect(applyActivityField(base, ActivityField.sets, '').sets, isNull);
      expect(applyActivityField(base, ActivityField.sets, '-1').sets, isNull);
    });

    test('text fields and the type are stored as given', () {
      final named = applyActivityField(base, ActivityField.name, 'Deadlift');
      expect(named.name, 'Deadlift');
      expect(named.reps, '5');
      expect(applyActivityField(base, ActivityField.reps, '8-10').reps, '8-10');
      expect(
        applyActivityField(base, ActivityField.weight, '80 kg').weight,
        '80 kg',
      );
      expect(
        applyActivityField(
          base,
          ActivityField.description,
          'Keep a flat back',
        ).description,
        'Keep a flat back',
      );
      expect(
        applyActivityField(base, ActivityField.type, ActivityType.rest).type,
        ActivityType.rest,
      );
    });

    test('media replaces the list', () {
      const media = Media(
        id: 'm',
        fileName: 'f.webp',
        originalName: 'x.jpg',
        mimeType: 'image/webp',
        fileSize: 1,
      );
      expect(applyActivityField(base, ActivityField.media, [media]).media, [
        media,
      ]);
    });
  });
}
