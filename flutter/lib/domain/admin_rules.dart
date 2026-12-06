import 'plan.dart';
import 'uuid.dart';

const int defaultActivityDuration = 120;

// Mirrors JS parseInt: leading whitespace, optional sign, digit prefix (or 0x hex), trailing junk ignored.
int? _parseInt(String value) {
  final text = value.trimLeft();
  final hex = RegExp(r'^([+-]?)0[xX]([0-9a-fA-F]+)').firstMatch(text);
  if (hex != null) {
    final n = int.parse(hex.group(2)!, radix: 16);
    return hex.group(1) == '-' ? -n : n;
  }
  final dec = RegExp(r'^[+-]?\d+').firstMatch(text);
  return dec == null ? null : int.parse(dec.group(0)!);
}

int parseDurationField(String value) {
  final parsed = _parseInt(value);
  if (parsed == null || parsed <= 0) return defaultActivityDuration;
  return parsed;
}

/// Sets are optional: empty or invalid input clears the field.
int? parseSetsField(String value) {
  final parsed = _parseInt(value);
  return parsed == null || parsed <= 0 ? null : parsed;
}

/// Request body for creating a plan: one exercise and one rest, no plan id (the server assigns it).
Map<String, dynamic> defaultNewPlan() => {
  'name': 'New Training Plan',
  'description': 'Describe your program goals and focus area.',
  'daysPerWeek': 3,
  'activities': [
    Activity(
      id: 'act-${uuidV4()}',
      name: 'Barbell Bench Press',
      type: ActivityType.exercise,
      duration: 180,
      sets: 3,
      reps: '10',
      weight: '60 kg',
    ).toJson(),
    Activity(
      id: 'act-${uuidV4()}',
      name: 'Rest',
      type: ActivityType.rest,
      duration: 90,
    ).toJson(),
  ],
};

enum ActivityField {
  name,
  type,
  duration,
  sets,
  reps,
  weight,
  description,
  media,
}

/// Text fields arrive as raw strings; numeric ones go through the same
/// parsing as the web editor, and empty optional text is stored as an empty
/// string (not cleared) just as the web does.
Activity applyActivityField(
  Activity activity,
  ActivityField field,
  Object value,
) {
  switch (field) {
    case ActivityField.name:
      return activity.copyWith(name: value as String);
    case ActivityField.type:
      return activity.copyWith(type: value as ActivityType);
    case ActivityField.duration:
      return activity.copyWith(duration: parseDurationField(value as String));
    case ActivityField.sets:
      return activity.copyWith(sets: parseSetsField(value as String));
    case ActivityField.reps:
      return activity.copyWith(reps: value as String);
    case ActivityField.weight:
      return activity.copyWith(weight: value as String);
    case ActivityField.description:
      return activity.copyWith(description: value as String);
    case ActivityField.media:
      return activity.copyWith(media: value as List<Media>);
  }
}
