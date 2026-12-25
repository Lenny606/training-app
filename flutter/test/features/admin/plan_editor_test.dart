import 'package:apex/features/admin/activity_tile.dart';
import 'package:apex/features/admin/media_editor.dart';
import 'package:apex/features/admin/plan_editor_pane.dart' show PlanEditorPane;
import 'package:apex/features/admin/plans_list_pane.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/responsive.dart';
import 'admin_harness.dart';

Finder _tile(int index) => find.byType(ActivityTile).at(index);

Finder _in(Finder scope, Finder finder) =>
    find.descendant(of: scope, matching: finder);

Finder _dialogButton(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

Finder get _addButton => find.descendant(
  of: find.byType(PlanEditorPane),
  matching: find.widgetWithText(FilledButton, 'Add'),
);

Finder get _save => find.widgetWithText(FilledButton, 'Save');

Future<AdminServer> _open(
  WidgetTester tester, {
  AdminServer? server,
  FakePicker? picker,
  double width = 1280,
}) async {
  final s = server ?? AdminServer();
  final services = await adminServices(tester, s);
  await pumpAtWidth(tester, adminApp(services, picker: picker), width);
  await tester.tap(
    find.descendant(
      of: find.byType(PlansListPane),
      matching: find.text('Plan p1'),
    ),
  );
  await tester.pumpAndSettle();
  return s;
}

Future<void> _saveAndWait(WidgetTester tester) async {
  await tester.drag(find.byType(PlanEditorPane), const Offset(0, 3000));
  await tester.pumpAndSettle();
  await tester.tap(_save);
  await tester.pumpAndSettle();
  // Lets the Saved banner's timer run out.
  await tester.pump(const Duration(seconds: 4));
}

void main() {
  testWidgets('shows the plan, its totals and a disabled Save', (tester) async {
    await _open(tester);

    expect(find.widgetWithText(TextField, 'Plan p1'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'About p1'), findsOneWidget);
    expect(find.text('Activities · 2 · 3 min'), findsOneWidget);
    expect(find.byType(ActivityTile), findsNWidgets(2));
    expect(tester.widget<FilledButton>(_save).onPressed, isNull);
    expect(find.text('Discard'), findsNothing);
  });

  testWidgets('an edit enables Save and Discard and shows the dot', (
    tester,
  ) async {
    await _open(tester);

    await tester.enterText(
      find.widgetWithText(TextField, 'Plan p1'),
      'Leg day',
    );
    await tester.pump();

    expect(tester.widget<FilledButton>(_save).onPressed, isNotNull);
    expect(find.widgetWithText(OutlinedButton, 'Discard'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Unsaved changes',
      ),
      findsOneWidget,
    );
  });

  testWidgets('Save sends the whole draft and shows the Saved banner', (
    tester,
  ) async {
    final server = await _open(tester);

    await tester.enterText(
      find.widgetWithText(TextField, 'Plan p1'),
      'Leg day',
    );
    await tester.enterText(
      _in(_tile(0), find.widgetWithText(TextField, 'Name')),
      'Front squat',
    );
    await tester.pump();
    await tester.tap(_save);
    await tester.pump();
    await tester.pump();

    final patch = server.where('PATCH').single;
    expect(patch.url.path, '/api/v1/plans/p1');
    final body = server.body(patch);
    expect(body.containsKey('id'), isFalse);
    expect(body['name'], 'Leg day');
    expect(body['daysPerWeek'], 3);
    final first = (body['activities'] as List).first as Map;
    expect(first['name'], 'Front squat');
    expect(first['id'], 'p1-a1');
    expect(first['sets'], 3);

    expect(find.text('Saved'), findsOneWidget);
    expect(tester.widget<FilledButton>(_save).onPressed, isNull);

    await tester.pump(const Duration(seconds: 4));
    expect(find.text('Saved'), findsNothing);
  });

  testWidgets('an empty plan name is refused and the draft is kept', (
    tester,
  ) async {
    await _open(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Plan p1'), '');
    await tester.pump();

    expect(find.text('Name is required'), findsOneWidget);
    await _saveAndWait(tester);
    expect(find.text('The plan needs a name.'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Discard'), findsOneWidget);
  });

  testWidgets('Discard asks and restores the saved version', (tester) async {
    await _open(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'Plan p1'),
      'Leg day',
    );
    await tester.pump();

    await tester.tap(find.widgetWithText(OutlinedButton, 'Discard'));
    await tester.pumpAndSettle();
    expect(find.text('Discard unsaved changes?'), findsOneWidget);
    await tester.tap(_dialogButton('Cancel'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Leg day'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Discard'));
    await tester.pumpAndSettle();
    await tester.tap(_dialogButton('Discard'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, 'Plan p1'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Leg day'), findsNothing);
    expect(tester.widget<FilledButton>(_save).onPressed, isNull);
  });

  testWidgets('days per week can be changed', (tester) async {
    final server = await _open(tester);

    await tester.tap(find.byKey(const ValueKey('days-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5').last);
    await tester.pumpAndSettle();
    await _saveAndWait(tester);

    expect(server.body(server.where('PATCH').single)['daysPerWeek'], 5);
  });

  group('activities', () {
    testWidgets('rest hides sets, reps and weight, learning shows details', (
      tester,
    ) async {
      await _open(tester);

      expect(
        _in(_tile(0), find.widgetWithText(TextField, 'Sets')),
        findsOneWidget,
      );
      expect(
        _in(_tile(0), find.widgetWithText(TextField, 'Reps')),
        findsOneWidget,
      );
      expect(
        _in(_tile(0), find.widgetWithText(TextField, 'Weight')),
        findsOneWidget,
      );
      expect(
        _in(_tile(1), find.widgetWithText(TextField, 'Sets')),
        findsNothing,
      );
      expect(
        _in(_tile(1), find.widgetWithText(TextField, 'Seconds')),
        findsOneWidget,
      );
      expect(_in(_tile(1), find.text('Media')), findsNothing);
      expect(_in(_tile(0), find.text('Media')), findsOneWidget);

      await tester.tap(_in(_tile(1), find.byType(ActivityTypeDropdown)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Learning').last);
      await tester.pumpAndSettle();
      expect(
        _in(_tile(1), find.widgetWithText(TextField, 'Details')),
        findsOneWidget,
      );
    });

    testWidgets('duration snaps back to the default on blur when emptied', (
      tester,
    ) async {
      await _open(tester);
      final field = _in(_tile(0), find.widgetWithText(TextField, 'Seconds'));

      await tester.enterText(field, '45');
      await tester.pump();
      expect(tester.widget<TextField>(field).controller!.text, '45');

      await tester.enterText(field, '');
      await tester.tap(_in(_tile(0), find.widgetWithText(TextField, 'Name')));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, '120');
    });

    testWidgets('sets are cleared by an empty field', (tester) async {
      final server = await _open(tester);
      final field = _in(_tile(0), find.widgetWithText(TextField, 'Sets'));

      await tester.enterText(field, '');
      await tester.tap(_in(_tile(0), find.widgetWithText(TextField, 'Name')));
      await tester.pumpAndSettle();
      await _saveAndWait(tester);

      final first =
          (server.body(server.where('PATCH').single)['activities'] as List)
                  .first
              as Map;
      expect(first.containsKey('sets'), isFalse);
    });

    testWidgets('the arrows move an activity and the ends are disabled', (
      tester,
    ) async {
      await _open(tester);

      await tester.tap(find.byTooltip('Move down: Squat p1'));
      await tester.pump();
      expect(
        tester
            .widget<TextField>(
              _in(_tile(0), find.widgetWithText(TextField, 'Name')),
            )
            .controller!
            .text,
        'Rest p1',
      );
      final down = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.arrow_downward).last,
      );
      expect(down.onPressed, isNull);
    });

    testWidgets('delete asks first', (tester) async {
      await _open(tester);

      await tester.tap(find.byTooltip('Delete activity: Squat p1'));
      await tester.pumpAndSettle();
      expect(find.text('Delete "Squat p1"?'), findsOneWidget);
      await tester.tap(_dialogButton('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(ActivityTile), findsNWidgets(2));

      await tester.tap(find.byTooltip('Delete activity: Squat p1'));
      await tester.pumpAndSettle();
      await tester.tap(_dialogButton('Delete'));
      await tester.pumpAndSettle();
      expect(find.byType(ActivityTile), findsOneWidget);
      expect(find.text('Activities · 1 · 1 min'), findsOneWidget);
    });

    testWidgets('the add form needs a name and resets after adding', (
      tester,
    ) async {
      final server = await _open(tester);
      final add = _addButton;
      await tester.ensureVisible(add);
      expect(tester.widget<FilledButton>(add).onPressed, isNull);

      final name = find.widgetWithText(TextField, 'Name').last;
      await tester.enterText(name, '   ');
      await tester.pump();
      expect(tester.widget<FilledButton>(add).onPressed, isNull);

      await tester.enterText(name, 'Curl');
      await tester.enterText(
        find.widgetWithText(TextField, 'Seconds').last,
        '45',
      );
      await tester.enterText(find.widgetWithText(TextField, 'Sets').last, '4');
      await tester.enterText(find.widgetWithText(TextField, 'Reps').last, '12');
      await tester.pump();
      expect(tester.widget<FilledButton>(add).onPressed, isNotNull);
      await tester.tap(add);
      await tester.pumpAndSettle();

      expect(find.byType(ActivityTile), findsNWidgets(3));
      expect(tester.widget<TextField>(name).controller!.text, isEmpty);
      expect(tester.widget<FilledButton>(add).onPressed, isNull);

      await _saveAndWait(tester);
      final added =
          (server.body(server.where('PATCH').single)['activities'] as List).last
              as Map;
      expect(added['name'], 'Curl');
      expect(added['duration'], 45);
      expect(added['sets'], 4);
      expect(added['reps'], '12');
      expect(added['type'], 'exercise');
      expect(added['id'], startsWith('act-'));
      expect(added.containsKey('weight'), isFalse);
    });

    testWidgets('a rest activity is added without exercise fields', (
      tester,
    ) async {
      final server = await _open(tester);
      final add = _addButton;
      await tester.ensureVisible(add);

      await tester.tap(find.byType(ActivityTypeDropdown).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rest').last);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Sets'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Name').last,
        'Pause',
      );
      await tester.pump();
      await tester.tap(add);
      await tester.pumpAndSettle();
      await _saveAndWait(tester);

      final added =
          (server.body(server.where('PATCH').single)['activities'] as List).last
              as Map;
      expect(added, {
        'id': added['id'],
        'name': 'Pause',
        'duration': 120,
        'type': 'rest',
      });
    });
  });

  group('media', () {
    Future<void> openMedia(WidgetTester tester) async {
      await tester.tap(_in(_tile(0), find.textContaining('Media')));
      await tester.pumpAndSettle();
    }

    testWidgets('shows the four actions, camera ones only when supported', (
      tester,
    ) async {
      await _open(tester);
      await openMedia(tester);
      expect(find.widgetWithText(OutlinedButton, 'Upload'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Take photo'), findsOneWidget);
      expect(
        find.widgetWithText(OutlinedButton, 'Record video'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(OutlinedButton, 'Generate with AI'),
        findsOneWidget,
      );
    });

    testWidgets('camera buttons are hidden without a camera', (tester) async {
      await _open(tester, picker: FakePicker(supportsCamera: false));
      await openMedia(tester);
      expect(find.widgetWithText(OutlinedButton, 'Upload'), findsOneWidget);
      expect(find.text('Take photo'), findsNothing);
      expect(find.text('Record video'), findsNothing);
    });

    testWidgets('upload attaches the files and saves them with the plan', (
      tester,
    ) async {
      final picker = FakePicker()
        ..files = [
          xfile('a.jpg', mime: 'image/jpeg'),
          xfile('b.mp4', mime: 'video/mp4'),
        ];
      final server = await _open(tester, picker: picker);
      await openMedia(tester);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Upload'));
      await tester.pumpAndSettle();

      expect(server.where('POST', '/api/upload'), hasLength(2));
      expect(find.text('Remove'), findsNWidgets(2));
      expect(find.text('Media (2)'), findsOneWidget);
      expect(tester.widget<FilledButton>(_save).onPressed, isNotNull);

      await _saveAndWait(tester);
      final media =
          ((server.body(server.where('PATCH').single)['activities'] as List)
                      .first
                  as Map)['media']
              as List;
      expect(media.map((m) => (m as Map)['id']), ['up1', 'up2']);
    });

    testWidgets('an unsupported file shows the message, the valid one stays', (
      tester,
    ) async {
      final picker = FakePicker()
        ..files = [
          xfile('notes.txt', mime: 'text/plain'),
          xfile('a.png', mime: 'image/png'),
        ];
      final server = await _open(tester, picker: picker);
      await openMedia(tester);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Upload'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'File "notes.txt" is not supported. Please upload an image or a video.',
        ),
        findsOneWidget,
      );
      expect(server.where('POST', '/api/upload'), hasLength(1));
      expect(find.text('Remove'), findsOneWidget);
    });

    testWidgets('a server error from the upload is shown', (tester) async {
      final server = AdminServer()..uploadError = 'Internal Server Error';
      final picker = FakePicker()..files = [xfile('a.png', mime: 'image/png')];
      await _open(tester, server: server, picker: picker);
      await openMedia(tester);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Upload'));
      await tester.pumpAndSettle();

      expect(find.text('Internal Server Error'), findsOneWidget);
      expect(find.text('Remove'), findsNothing);
    });

    testWidgets('photo and video come from the camera', (tester) async {
      final picker = FakePicker()
        ..photo = xfile('shot.jpg', mime: 'image/jpeg')
        ..video = xfile('clip.mp4', mime: 'video/mp4');
      final server = await _open(tester, picker: picker);
      await openMedia(tester);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Take photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Record video'));
      await tester.pumpAndSettle();

      expect(server.where('POST', '/api/upload'), hasLength(2));
      expect(find.text('Remove'), findsNWidgets(2));
    });

    testWidgets('cancelling the camera uploads nothing', (tester) async {
      final server = await _open(tester);
      await openMedia(tester);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Take photo'));
      await tester.pumpAndSettle();
      expect(server.where('POST', '/api/upload'), isEmpty);
    });

    testWidgets('generate with AI needs a name, then adds the image', (
      tester,
    ) async {
      final server = await _open(tester);
      await openMedia(tester);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Generate with AI'));
      await tester.pumpAndSettle();
      expect(server.where('POST', '/api/generate-image'), hasLength(1));
      expect(server.body(server.where('POST', '/api/generate-image').single), {
        'name': 'Squat p1',
      });
      expect(find.text('Remove'), findsOneWidget);

      await tester.enterText(
        _in(_tile(0), find.widgetWithText(TextField, 'Name')),
        '  ',
      );
      await tester.pump();
      final generate = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Generate with AI'),
      );
      expect(generate.onPressed, isNull);
    });

    testWidgets('an AI image can be reported, an uploaded one cannot', (
      tester,
    ) async {
      final server = AdminServer()..reportError = 'Too many reports.';
      final picker = FakePicker()..files = [xfile('a.png', mime: 'image/png')];
      await _open(tester, server: server, picker: picker);
      await openMedia(tester);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Upload'));
      await tester.pumpAndSettle();
      expect(find.text('Report'), findsNothing);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Generate with AI'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Report'));
      await tester.tap(find.text('Report'));
      await tester.pumpAndSettle();

      final send = find.widgetWithText(FilledButton, 'Send report');
      expect(tester.widget<FilledButton>(send).onPressed, isNull);
      await tester.tap(find.text('Violence or gore'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Details (optional)'),
        ' Blood ',
      );
      await tester.pumpAndSettle();
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(find.text('Too many reports.'), findsOneWidget);

      server.reportError = null;
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(find.text('Report sent'), findsOneWidget);
      expect(server.body(server.where('POST', '/api/v1/reports').last), {
        'mediaId': 'ai2',
        'reason': 'violent',
        'details': 'Blood',
      });
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Report sent'), findsNothing);
    });

    testWidgets('a preview can be removed', (tester) async {
      final server = AdminServer(
        plans: [
          planWith(
            'p1',
            activities: [
              {
                'id': 'a1',
                'name': 'Squat',
                'duration': 60,
                'type': 'exercise',
                'media': [media('m1'), media('m2', mime: 'video/mp4')],
              },
            ],
          ),
        ],
      );
      await _open(tester, server: server);
      await openMedia(tester);
      expect(find.text('Remove'), findsNWidgets(2));
      expect(find.text('VIDEO'), findsOneWidget);
      expect(find.text('IMAGE'), findsOneWidget);

      await tester.tap(find.text('Remove').first);
      await tester.pumpAndSettle();
      expect(find.text('Remove'), findsOneWidget);
      expect(find.byType(MediaEditor), findsOneWidget);
      expect(tester.widget<FilledButton>(_save).onPressed, isNotNull);
    });
  });
}
