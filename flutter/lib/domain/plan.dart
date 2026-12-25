enum ActivityType {
  exercise,
  rest,
  learning;

  static ActivityType fromJson(Object? value) {
    for (final type in ActivityType.values) {
      if (type.name == value) return type;
    }
    throw FormatException('Unknown activity type: $value');
  }

  String toJson() => name;
}

class Media {
  const Media({
    required this.id,
    required this.fileName,
    required this.originalName,
    required this.mimeType,
    required this.fileSize,
  });

  factory Media.fromJson(Map<String, dynamic> json) => Media(
    id: json['id'] as String,
    fileName: json['fileName'] as String,
    originalName: json['originalName'] as String,
    mimeType: json['mimeType'] as String,
    fileSize: (json['fileSize'] as num).toInt(),
  );

  final String id;
  final String fileName;
  final String originalName;
  final String mimeType;
  final int fileSize;

  /// The server marks generated images only in their name.
  bool get isAiGenerated =>
      RegExp(r'\(AI Generated\)\.\w+$').hasMatch(originalName);

  Map<String, dynamic> toJson() => {
    'id': id,
    'fileName': fileName,
    'originalName': originalName,
    'mimeType': mimeType,
    'fileSize': fileSize,
  };
}

// Lets copyWith distinguish "keep the value" from "set the optional field to null".
const Object _keep = Object();

class Activity {
  const Activity({
    required this.id,
    required this.name,
    required this.duration,
    required this.type,
    this.sets,
    this.reps,
    this.weight,
    this.description,
    this.media,
  });

  factory Activity.fromJson(Map<String, dynamic> json) => Activity(
    id: json['id'] as String,
    name: json['name'] as String,
    duration: (json['duration'] as num).toInt(),
    type: ActivityType.fromJson(json['type']),
    sets: (json['sets'] as num?)?.toInt(),
    reps: json['reps'] as String?,
    weight: json['weight'] as String?,
    description: json['description'] as String?,
    media: (json['media'] as List<dynamic>?)
        ?.map((m) => Media.fromJson(m as Map<String, dynamic>))
        .toList(),
  );

  final String id;
  final String name;

  /// Seconds.
  final int duration;
  final ActivityType type;
  final int? sets;
  final String? reps;
  final String? weight;
  final String? description;
  final List<Media>? media;

  Activity copyWith({
    String? id,
    String? name,
    int? duration,
    ActivityType? type,
    Object? sets = _keep,
    Object? reps = _keep,
    Object? weight = _keep,
    Object? description = _keep,
    Object? media = _keep,
  }) => Activity(
    id: id ?? this.id,
    name: name ?? this.name,
    duration: duration ?? this.duration,
    type: type ?? this.type,
    sets: identical(sets, _keep) ? this.sets : sets as int?,
    reps: identical(reps, _keep) ? this.reps : reps as String?,
    weight: identical(weight, _keep) ? this.weight : weight as String?,
    description: identical(description, _keep)
        ? this.description
        : description as String?,
    media: identical(media, _keep) ? this.media : media as List<Media>?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'duration': duration,
    'type': type.toJson(),
    if (sets != null) 'sets': sets,
    if (reps != null) 'reps': reps,
    if (weight != null) 'weight': weight,
    if (description != null) 'description': description,
    if (media != null) 'media': media!.map((m) => m.toJson()).toList(),
  };
}

class TrainingPlan {
  const TrainingPlan({
    required this.id,
    required this.name,
    required this.description,
    required this.daysPerWeek,
    required this.activities,
  });

  factory TrainingPlan.fromJson(Map<String, dynamic> json) => TrainingPlan(
    id: json['id'] as String,
    name: json['name'] as String,
    description: json['description'] as String,
    daysPerWeek: (json['daysPerWeek'] as num).toInt(),
    activities: (json['activities'] as List<dynamic>)
        .map((a) => Activity.fromJson(a as Map<String, dynamic>))
        .toList(),
  );

  final String id;
  final String name;
  final String description;
  final int daysPerWeek;
  final List<Activity> activities;

  /// Seconds.
  int get totalDuration => activities.fold(0, (sum, a) => sum + a.duration);

  TrainingPlan copyWith({
    String? id,
    String? name,
    String? description,
    int? daysPerWeek,
    List<Activity>? activities,
  }) => TrainingPlan(
    id: id ?? this.id,
    name: name ?? this.name,
    description: description ?? this.description,
    daysPerWeek: daysPerWeek ?? this.daysPerWeek,
    activities: activities ?? this.activities,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'daysPerWeek': daysPerWeek,
    'activities': activities.map((a) => a.toJson()).toList(),
  };
}
