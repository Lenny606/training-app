import '../domain/plan.dart';
import 'api_client.dart';

class PlansApi {
  const PlansApi(this._api);

  final ApiClient _api;

  Future<List<TrainingPlan>> list() async {
    final json = await _api.getJson('/api/v1/plans');
    return _plans(json['plans']);
  }

  Future<TrainingPlan> get(String planId) async {
    final json = await _api.getJson(
      '/api/v1/plans/${Uri.encodeComponent(planId)}',
    );
    return _plan(json['plan']);
  }

  /// `body` is the `newPlanInput` shape (see `defaultNewPlan`).
  Future<TrainingPlan> create(Map<String, dynamic> body) async {
    final json = await _api.postJson('/api/v1/plans', body: body);
    return _plan(json['plan']);
  }

  Future<TrainingPlan> update(String planId, Map<String, dynamic> patch) async {
    final json = await _api.patchJson(
      '/api/v1/plans/${Uri.encodeComponent(planId)}',
      patch,
    );
    return _plan(json['plan']);
  }

  Future<void> remove(String planId) async {
    await _api.delete('/api/v1/plans/${Uri.encodeComponent(planId)}');
  }

  Future<void> reorder(List<String> orderedIds) async {
    await _api.postJson(
      '/api/v1/plans/reorder',
      body: {'orderedIds': orderedIds},
    );
  }

  List<TrainingPlan> _plans(Object? raw) => (raw as List<dynamic>)
      .map((p) => TrainingPlan.fromJson(p as Map<String, dynamic>))
      .toList();

  TrainingPlan _plan(Object? raw) =>
      TrainingPlan.fromJson(raw as Map<String, dynamic>);
}
