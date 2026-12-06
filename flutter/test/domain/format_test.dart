import 'package:apex/domain/format.dart';
import 'package:apex/domain/plan.dart';
import 'package:flutter_test/flutter_test.dart';

List<Activity> _withDurations(List<int> durations) => [
  for (final (i, d) in durations.indexed)
    Activity(id: 'a$i', name: 'n', duration: d, type: ActivityType.exercise),
];

void main() {
  group('formatTime', () {
    test('formats boundaries as MM:SS', () {
      expect(formatTime(0), '00:00');
      expect(formatTime(5), '00:05');
      expect(formatTime(59), '00:59');
      expect(formatTime(60), '01:00');
      expect(formatTime(75), '01:15');
      expect(formatTime(3599), '59:59');
      expect(formatTime(3600), '60:00');
      expect(formatTime(4000), '66:40');
    });

    test('negative input clamps to 00:00', () {
      expect(formatTime(-1), '00:00');
      expect(formatTime(-10), '00:00');
    });
  });

  group('formatTotal', () {
    test('seconds only below one minute', () {
      expect(formatTotal(_withDurations([])), '0 s');
      expect(formatTotal(_withDurations([45])), '45 s');
      expect(formatTotal(_withDurations([30, 29])), '59 s');
    });

    test('whole minutes drop the seconds part', () {
      expect(formatTotal(_withDurations([60])), '1 min');
      expect(formatTotal(_withDurations([180, 120])), '5 min');
    });

    test('minutes with seconds', () {
      expect(formatTotal(_withDurations([61])), '1 min 1 s');
      expect(formatTotal(_withDurations([180, 150])), '5 min 30 s');
    });
  });

  group('formatDuration', () {
    test('below a minute uses seconds', () {
      expect(formatDuration(0), '0s');
      expect(formatDuration(45), '45s');
      expect(formatDuration(59), '59s');
    });

    test('whole minutes', () {
      expect(formatDuration(60), '1min');
      expect(formatDuration(120), '2min');
    });

    test('minutes with seconds', () {
      expect(formatDuration(61), '1min 1s');
      expect(formatDuration(125), '2min 5s');
    });
  });
}
