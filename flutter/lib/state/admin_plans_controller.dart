import 'package:flutter/foundation.dart';

import '../data/content_signals.dart';
import '../data/plans_api.dart';
import '../domain/admin_rules.dart';
import '../domain/plan.dart';
import 'plan_editor_controller.dart';

enum AdminLoadStatus { idle, loading, ready, error }

/// The plan list of Administration plus the editor of the selected plan.
/// It outlives the screens that show it, so the selection and unsaved edits
/// survive switching between the one-pane and two-pane layouts.
class AdminPlansController extends ChangeNotifier {
  AdminPlansController({
    required this._api,
    required this._signals,
    this.savedBannerDuration = const Duration(seconds: 3),
  });

  final PlansApi _api;
  final ContentSignals _signals;
  final Duration savedBannerDuration;

  AdminLoadStatus _status = AdminLoadStatus.idle;
  Object? _error;
  String? _actionError;
  List<TrainingPlan> _plans = const [];
  String? _selectedId;
  PlanEditorController? _editor;
  bool _disposed = false;
  int _generation = 0;

  AdminLoadStatus get status => _status;
  Object? get error => _error;

  /// Failure of the last create, delete or reorder; cleared by the next action.
  String? get actionError => _actionError;
  List<TrainingPlan> get plans => _plans;
  String? get selectedId => _selectedId;
  PlanEditorController? get editor => _editor;

  bool get hasUnsavedChanges => _editor?.hasUnsavedChanges ?? false;

  Future<void>? _inflight;

  /// Shows the spinner only on the first load or an explicit retry.
  Future<void> load({bool silent = false}) {
    final run = _load(silent: silent);
    _inflight = run;
    run.whenComplete(() {
      if (identical(_inflight, run)) _inflight = null;
    });
    return run;
  }

  /// Resolves once the list was loaded, joining a load that is already running.
  Future<void> ensureLoaded() async {
    if (_status == AdminLoadStatus.ready) return;
    await (_inflight ?? load());
  }

  Future<void> _load({required bool silent}) async {
    final generation = ++_generation;
    if (!silent || _status != AdminLoadStatus.ready) {
      _status = AdminLoadStatus.loading;
      _error = null;
      _notify();
    }
    final List<TrainingPlan> plans;
    try {
      plans = await _api.list();
    } on Object catch (error) {
      if (_disposed || generation != _generation) return;
      if (_status == AdminLoadStatus.ready) {
        _actionError = adminErrorMessage(
          error,
          fallback: 'Could not refresh the plans.',
        );
      } else {
        _error = error;
        _status = AdminLoadStatus.error;
      }
      _notify();
      return;
    }
    if (_disposed || generation != _generation) return;
    _plans = plans;
    _status = AdminLoadStatus.ready;
    _error = null;
    _syncSelection();
    _notify();
  }

  /// Keeps the selection when the plan still exists; a clean editor takes the
  /// fresh copy, a dirty one keeps its draft.
  void _syncSelection() {
    final selected = _selectedId == null ? null : _byId(_selectedId!);
    if (selected == null) {
      _selectedId = null;
      _setEditor(null);
      return;
    }
    final editor = _editor;
    if (editor != null && editor.planId == selected.id) {
      editor.rebase(selected);
    } else {
      _setEditor(selected);
    }
  }

  TrainingPlan? _byId(String id) {
    for (final plan in _plans) {
      if (plan.id == id) return plan;
    }
    return null;
  }

  /// Does not ask about unsaved edits; callers do that first.
  void select(String? id) {
    if (id == _selectedId) return;
    final plan = id == null ? null : _byId(id);
    _selectedId = plan?.id;
    _setEditor(plan);
    _notify();
  }

  void _setEditor(TrainingPlan? plan) {
    _editor?.dispose();
    if (plan == null) {
      _editor = null;
      return;
    }
    _editor = PlanEditorController(
      plan: plan,
      save: _api.update,
      savedBannerDuration: savedBannerDuration,
    )..onSaved = _handleSaved;
  }

  void _handleSaved(TrainingPlan saved) {
    _plans = [for (final p in _plans) p.id == saved.id ? saved : p];
    _signals.plansChanged();
    _notify();
  }

  /// Returns the new plan's id, or `null` when it could not be created.
  Future<String?> create() async {
    _actionError = null;
    try {
      final created = await _api.create(defaultNewPlan());
      _signals.plansChanged();
      await load(silent: true);
      if (_disposed) return created.id;
      select(created.id);
      return created.id;
    } on Object catch (error) {
      _actionError = adminErrorMessage(
        error,
        fallback: 'Could not create the plan.',
      );
      _notify();
      return null;
    }
  }

  Future<bool> delete(String id) async {
    _actionError = null;
    try {
      await _api.remove(id);
    } on Object catch (error) {
      _actionError = adminErrorMessage(
        error,
        fallback: 'Could not delete the plan.',
      );
      _notify();
      return false;
    }
    _signals.plansChanged();
    final wasSelected = id == _selectedId;
    _plans = [
      for (final p in _plans)
        if (p.id != id) p,
    ];
    if (wasSelected) {
      _selectedId = null;
      _setEditor(null);
    }
    _notify();
    await load(silent: true);
    if (!_disposed && wasSelected && _plans.isNotEmpty) {
      select(_plans.first.id);
    }
    return true;
  }

  /// Optimistic: the list is reordered at once and re-read if the write fails.
  /// The editor is untouched, so unsaved edits are not lost.
  Future<void> reorder(int from, int to) async {
    if (from == to || from < 0 || to < 0) return;
    if (from >= _plans.length || to >= _plans.length) return;
    _actionError = null;
    final next = [..._plans];
    next.insert(to, next.removeAt(from));
    _plans = next;
    _notify();
    try {
      await _api.reorder([for (final p in next) p.id]);
      _signals.plansChanged();
    } on Object catch (error) {
      _actionError = adminErrorMessage(
        error,
        fallback: 'Could not reorder the plans.',
      );
      await load(silent: true);
    }
  }

  void reset() {
    _generation++;
    _status = AdminLoadStatus.idle;
    _error = null;
    _actionError = null;
    _plans = const [];
    _selectedId = null;
    _setEditor(null);
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _editor?.dispose();
    super.dispose();
  }
}
