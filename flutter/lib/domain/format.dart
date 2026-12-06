import 'plan.dart';

/// MM:SS; negative input clamps to `00:00`. Minutes are not wrapped at 60.
String formatTime(int secs) {
  if (secs < 0) return '00:00';
  final m = secs ~/ 60;
  final s = secs % 60;
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

/// Plan length for the admin editor: `5 min 30 s`, `5 min` or `45 s`.
String formatTotal(List<Activity> activities) {
  final sec = activities.fold<int>(0, (sum, a) => sum + a.duration);
  final min = sec ~/ 60;
  if (min <= 0) return '$sec s';
  final rest = sec % 60;
  return rest == 0 ? '$min min' : '$min min $rest s';
}

/// Compact length used for the plan preview in chat: `45s`, `2min`, `2min 5s`.
String formatDuration(int seconds) {
  if (seconds < 60) return '${seconds}s';
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return s == 0 ? '${m}min' : '${m}min ${s}s';
}
