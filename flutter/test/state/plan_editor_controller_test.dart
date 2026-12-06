import 'package:apex/data/api_exception.dart';
import 'package:apex/domain/admin_rules.dart';
import 'package:apex/domain/plan.dart';
import 'package:apex/state/plan_editor_controller.dart';
import 'package:flutter_test/flutter_test.dart';

TrainingPlan _plan() => const TrainingPlan(
  id: 'p1',
  name: 'Push day',
  description: 'Chest',
  daysPerWeek: 3,
  activities: [
    Activity(
      id: 'a1',
      name: 'Bench',
      duration: 120,
      type: ActivityType.exercise,
      sets: 3,
      reps: '8',
    ),
    Activity(id: 'a2', name: 'Rest', duration: 60, type: ActivityType.rest),
    Activity(
      id: 'a3',
      name: 'Read form tips',
      duration: 30,
      type: ActivityType.learning,
      description: 'Posture',
    ),
  ],
);

class _Saver {
  final calls = <(String, Map<String, dynamic>)>[];
  Object? failWith;

  Future<TrainingPlan> call(String id, Map<String, dynamic> patch) async {
    calls.add((id, patch));
    if (failWith != null) throw failWith!;
    return TrainingPlan.fromJson({'id': id, ...patch});
  }
}

PlanEditorController _editor(_Saver saver, {Duration? banner}) =>
    PlanEditorController(
      plan: _plan(),
      save: saver.call,
      savedBannerDuration: banner ?? const Duration(seconds: 3),
    );

void main() {
  test('starts clean and any edit makes it dirty', () {
    final editor = _editor(_Saver());
    addTearDown(editor.dispose);
    expect(editor.hasUnsavedChanges, isFalse);
    expect(editor.canSave, isFalse);

    editor.updateMeta(name: 'Pull day');
    expect(editor.hasUnsavedChanges, isTrue);
    expect(editor.canSave, isTrue);
    expect(editor.original.name, 'Push day');
  });

  test('typing an edit back to the original is not a change', () {
    final editor = _editor(_Saver());
    addTearDown(editor.dispose);
    editor.updateMeta(name: 'x');
    editor.updateMeta(name: 'Push day');
    expect(editor.hasUnsavedChanges, isFalse);
  });

  test('updateActivity applies the field rules', () {
    final editor = _editor(_Saver());
    addTearDown(editor.dispose);
    editor.updateActivity(0, ActivityField.duration, '');
    expect(editor.draft.activities[0].duration, 120);
    editor.updateActivity(0, ActivityField.duration, '45');
    expect(editor.draft.activities[0].duration, 45);
    editor.updateActivity(0, ActivityField.sets, '');
    expect(editor.draft.activities[0].sets, isNull);
    editor.updateActivity(9, ActivityField.name, 'ignored');
    expect(editor.draft.activities, hasLength(3));
  });

  test('reorder, move and delete keep the other activities', () {
    final editor = _editor(_Saver());
    addTearDown(editor.dispose);
    ids() => editor.draft.activities.map((a) => a.id).toList();

    editor.reorderActivity(0, 2);
    expect(ids(), ['a2', 'a3', 'a1']);
    editor.moveActivity(2, up: true);
    expect(ids(), ['a2', 'a1', 'a3']);
    editor.moveActivity(0, up: true);
    expect(ids(), ['a2', 'a1', 'a3']);
    editor.moveActivity(2, up: false);
    expect(ids(), ['a2', 'a1', 'a3']);
    editor.reorderActivity(1, 7);
    expect(ids(), ['a2', 'a1', 'a3']);
    editor.deleteActivity(1);
    expect(ids(), ['a2', 'a3']);
  });

  test('addActivity appends with a fresh id', () {
    final editor = _editor(_Saver());
    addTearDown(editor.dispose);
    editor.addActivity(
      const Activity(
        id: '',
        name: 'Curl',
        duration: 90,
        type: ActivityType.exercise,
      ),
    );
    final added = editor.draft.activities.last;
    expect(added.name, 'Curl');
    expect(added.id, startsWith('act-'));
    expect(added.id.length, greaterThan(8));
  });

  test('discard restores the saved version', () {
    final editor = _editor(_Saver());
    addTearDown(editor.dispose);
    editor.updateMeta(name: 'Other');
    editor.deleteActivity(0);
    editor.discard();
    expect(editor.hasUnsavedChanges, isFalse);
    expect(editor.draft.name, 'Push day');
    expect(editor.draft.activities, hasLength(3));
  });

  group('save', () {
    test(
      'sends the whole draft without the id and adopts the response',
      () async {
        final saver = _Saver();
        final editor = _editor(saver);
        addTearDown(editor.dispose);
        TrainingPlan? reported;
        editor.onSaved = (plan) => reported = plan;
        editor.updateMeta(name: 'Pull day', daysPerWeek: 4);
        editor.deleteActivity(1);

        expect(await editor.save(), isTrue);

        final (id, body) = saver.calls.single;
        expect(id, 'p1');
        expect(body.containsKey('id'), isFalse);
        expect(body['name'], 'Pull day');
        expect(body['daysPerWeek'], 4);
        expect((body['activities'] as List).map((a) => (a as Map)['id']), [
          'a1',
          'a3',
        ]);
        expect(editor.hasUnsavedChanges, isFalse);
        expect(editor.original.name, 'Pull day');
        expect(reported?.id, 'p1');
      },
    );

    test('does nothing without changes', () async {
      final saver = _Saver();
      final editor = _editor(saver);
      addTearDown(editor.dispose);
      expect(await editor.save(), isFalse);
      expect(saver.calls, isEmpty);
    });

    testWidgets('shows the Saved banner for three seconds', (tester) async {
      final editor = _editor(_Saver());
      addTearDown(editor.dispose);
      editor.updateMeta(name: 'Pull day');
      await editor.save();
      expect(editor.justSaved, isTrue);

      await tester.pump(const Duration(seconds: 2));
      expect(editor.justSaved, isTrue);
      await tester.pump(const Duration(seconds: 2));
      expect(editor.justSaved, isFalse);
    });

    test('an edit hides the banner at once', () async {
      final editor = _editor(_Saver());
      addTearDown(editor.dispose);
      editor.updateMeta(name: 'Pull day');
      await editor.save();
      expect(editor.justSaved, isTrue);
      editor.updateMeta(name: 'Pull day 2');
      expect(editor.justSaved, isFalse);
    });

    test(
      'a failed save keeps the draft and reports the server message',
      () async {
        final saver = _Saver()
          ..failWith = const ApiException(
            statusCode: 400,
            code: 'validation',
            message: 'Invalid input',
          );
        final editor = _editor(saver);
        addTearDown(editor.dispose);
        editor.updateMeta(name: 'Pull day');

        expect(await editor.save(), isFalse);
        expect(editor.error, 'Invalid input');
        expect(editor.hasUnsavedChanges, isTrue);
        expect(editor.isSaving, isFalse);

        saver.failWith = null;
        expect(await editor.save(), isTrue);
        expect(editor.error, isNull);
      },
    );

    test('a network failure has its own message', () async {
      final saver = _Saver()..failWith = const NetworkException();
      final editor = _editor(saver);
      addTearDown(editor.dispose);
      editor.updateMeta(name: 'Pull day');
      await editor.save();
      expect(editor.error, contains('Could not reach the server'));
    });

    test(
      'refuses an empty plan or activity name without calling the server',
      () async {
        final saver = _Saver();
        final editor = _editor(saver);
        addTearDown(editor.dispose);

        editor.updateMeta(name: '  ');
        expect(await editor.save(), isFalse);
        expect(editor.error, 'The plan needs a name.');

        editor.updateMeta(name: 'Ok');
        editor.updateActivity(0, ActivityField.name, '');
        expect(await editor.save(), isFalse);
        expect(editor.error, 'Every activity needs a name.');
        expect(saver.calls, isEmpty);
      },
    );
  });

  group('rebase', () {
    test('keeps unsaved edits but moves the baseline', () {
      final editor = _editor(_Saver());
      addTearDown(editor.dispose);
      editor.updateMeta(name: 'Mine');
      editor.rebase(_plan().copyWith(description: 'Server changed'));
      expect(editor.draft.name, 'Mine');
      expect(editor.draft.description, 'Chest');
      expect(editor.original.description, 'Server changed');
    });

    test('a clean editor takes the fresh plan', () {
      final editor = _editor(_Saver());
      addTearDown(editor.dispose);
      editor.rebase(_plan().copyWith(name: 'Renamed elsewhere'));
      expect(editor.draft.name, 'Renamed elsewhere');
      expect(editor.hasUnsavedChanges, isFalse);
    });
  });
}
