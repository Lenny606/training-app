import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/plan.dart';
import '../domain/workout_session.dart';

class PlansCache {
  const PlansCache({required this.userId, required this.plans});

  final String userId;
  final List<TrainingPlan> plans;
}

class LocalStore {
  LocalStore(this._prefs);

  static Future<LocalStore> open() async =>
      LocalStore(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;

  static const themeKey = 'theme';
  static const soundEnabledKey = 'sound-enabled';
  static const workoutSessionKey = 'workout-session-v1';
  static const plansCacheKey = 'plans-cache-v1';
  static const chatModelKey = 'chat_model';
  static const chatSessionPrefix = 'chat_session_';

  /// `light`, `dark` or `auto`.
  String? get theme => _prefs.getString(themeKey);

  Future<void> setTheme(String value) => _prefs.setString(themeKey, value);

  bool? get soundEnabled => _prefs.getBool(soundEnabledKey);

  Future<void> setSoundEnabled(bool value) =>
      _prefs.setBool(soundEnabledKey, value);

  PersistedSession? readWorkoutSession() =>
      _readJson(workoutSessionKey, (json) => PersistedSession.fromJson(json));

  Future<void> writeWorkoutSession(PersistedSession session) =>
      _prefs.setString(workoutSessionKey, jsonEncode(session.toJson()));

  Future<void> clearWorkoutSession() => _prefs.remove(workoutSessionKey);

  PlansCache? readPlansCache() => _readJson(
    plansCacheKey,
    (json) => PlansCache(
      userId: json['userId'] as String,
      plans: (json['plans'] as List<dynamic>)
          .map((p) => TrainingPlan.fromJson(p as Map<String, dynamic>))
          .toList(),
    ),
  );

  Future<void> writePlansCache(String userId, List<TrainingPlan> plans) =>
      _prefs.setString(
        plansCacheKey,
        jsonEncode({
          'userId': userId,
          'plans': plans.map((p) => p.toJson()).toList(),
        }),
      );

  String? get chatModel => _prefs.getString(chatModelKey);

  Future<void> setChatModel(String modelId) =>
      _prefs.setString(chatModelKey, modelId);

  String? chatSession(String modelId) =>
      _prefs.getString('$chatSessionPrefix$modelId');

  Future<void> setChatSession(String modelId, String sessionId) =>
      _prefs.setString('$chatSessionPrefix$modelId', sessionId);

  /// Drops everything tied to the signed-in user. Appearance and sound
  /// preferences belong to the device and stay.
  Future<void> clearUserData() async {
    await _prefs.remove(plansCacheKey);
    await _prefs.remove(workoutSessionKey);
    for (final key in _prefs.getKeys().toList()) {
      if (key.startsWith(chatSessionPrefix)) await _prefs.remove(key);
    }
  }

  // A corrupt or outdated value is treated as absent so it can never block startup.
  T? _readJson<T>(String key, T Function(Map<String, dynamic> json) parse) {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return parse(decoded);
    } on Object {
      return null;
    }
  }
}
