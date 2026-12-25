import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../data/api_exception.dart';
import '../domain/admin_rules.dart';
import '../domain/plan.dart';
import '../domain/uuid.dart';

typedef SavePlan =
    Future<TrainingPlan> Function(String planId, Map<String, dynamic> patch);

String adminErrorMessage(
  Object error, {
  String fallback = 'Something went wrong.',
}) {
  if (error is NetworkException) {
    return 'Could not reach the server. Check your connection and try again.';
  }
  if (error is ApiException) return error.message;
  return fallback;
}

/// Draft of one plan. All edits go to a deep copy, so [discard] can restore
/// the saved version and [hasUnsavedChanges] is a real comparison rather than
/// a flag that stays set after an edit is typed back.
class PlanEditorController extends ChangeNotifier {
  PlanEditorController({
    required TrainingPlan plan,
    required this._save,
    this.savedBannerDuration = const Duration(seconds: 3),
  }) : _original = _copy(plan),
       _draft = _copy(plan);

  final SavePlan _save;
  final Duration savedBannerDuration;

  TrainingPlan _original;
  TrainingPlan _draft;
  bool _saving = false;
  bool _justSaved = false;
  String? _error;
  Timer? _bannerTimer;
  bool _disposed = false;

  /// Called with the plan the server returned after a successful save.
  void Function(TrainingPlan saved)? onSaved;

  String get planId => _original.id;
  TrainingPlan get original => _original;
  TrainingPlan get draft => _draft;
  bool get isSaving => _saving;
  bool get justSaved => _justSaved;
  String? get error => _error;

  bool get hasUnsavedChanges =>
      jsonEncode(_draft.toJson()) != jsonEncode(_original.toJson());

  bool get canSave => hasUnsavedChanges && !_saving;

  static TrainingPlan _copy(TrainingPlan plan) => TrainingPlan.fromJson(
    jsonDecode(jsonEncode(plan.toJson())) as Map<String, dynamic>,
  );

  void updateMeta({String? name, String? description, int? daysPerWeek}) {
    _draft = _draft.copyWith(
      name: name,
      description: description,
      daysPerWeek: daysPerWeek,
    );
    _changed();
  }

  void updateActivity(int index, ActivityField field, Object value) {
    if (!_inRange(index)) return;
    final activities = [..._draft.activities];
    activities[index] = applyActivityField(activities[index], field, value);
    _draft = _draft.copyWith(activities: activities);
    _changed();
  }

  void reorderActivity(int from, int to) {
    if (from == to || !_inRange(from) || !_inRange(to)) return;
    final activities = [..._draft.activities];
    activities.insert(to, activities.removeAt(from));
    _draft = _draft.copyWith(activities: activities);
    _changed();
  }

  /// One step up or down; the keyboard and screen reader alternative to dragging.
  void moveActivity(int index, {required bool up}) =>
      reorderActivity(index, up ? index - 1 : index + 1);

  void deleteActivity(int index) {
    if (!_inRange(index)) return;
    final activities = [..._draft.activities]..removeAt(index);
    _draft = _draft.copyWith(activities: activities);
    _changed();
  }

  /// [activity] comes without an id; one is assigned here.
  void addActivity(Activity activity) {
    _draft = _draft.copyWith(
      activities: [
        ..._draft.activities,
        activity.copyWith(id: 'act-${uuidV4()}'),
      ],
    );
    _changed();
  }

  void discard() {
    _draft = _copy(_original);
    _error = null;
    _notify();
  }

  /// Replaces the saved version, e.g. after the list was reloaded. Unsaved
  /// edits are kept unless [keepDraft] is false.
  void rebase(TrainingPlan plan, {bool keepDraft = true}) {
    final dirty = hasUnsavedChanges;
    _original = _copy(plan);
    if (!(dirty && keepDraft)) _draft = _copy(plan);
    _notify();
  }

  /// Returns `true` when the plan was saved.
  Future<bool> save() async {
    if (!canSave) return false;
    final problem = _validate();
    if (problem != null) {
      _error = problem;
      _notify();
      return false;
    }
    _saving = true;
    _error = null;
    _notify();
    try {
      final body = _draft.toJson()..remove('id');
      final saved = await _save(_original.id, body);
      if (_disposed) return true;
      _original = _copy(saved);
      _draft = _copy(saved);
      _saving = false;
      _showBanner();
      onSaved?.call(saved);
      _notify();
      return true;
    } on Object catch (error) {
      if (_disposed) return false;
      _saving = false;
      _error = adminErrorMessage(error, fallback: 'Could not save the plan.');
      _notify();
      return false;
    }
  }

  String? _validate() {
    if (_draft.name.trim().isEmpty) return 'The plan needs a name.';
    if (_draft.activities.any((a) => a.name.trim().isEmpty)) {
      return 'Every activity needs a name.';
    }
    return null;
  }

  bool _inRange(int index) => index >= 0 && index < _draft.activities.length;

  void _changed() {
    _justSaved = false;
    _bannerTimer?.cancel();
    _notify();
  }

  void _showBanner() {
    _justSaved = true;
    _bannerTimer?.cancel();
    _bannerTimer = Timer(savedBannerDuration, () {
      _justSaved = false;
      _notify();
    });
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _bannerTimer?.cancel();
    super.dispose();
  }
}
