import 'package:apex/features/admin/activity_tile.dart';
import 'package:apex/features/admin/plan_editor_pane.dart' show PlanEditorPane;
import 'package:apex/features/admin/plans_list_pane.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/responsive.dart';
import 'admin_harness.dart';

AdminServer _server() => AdminServer(
  plans: [
    planWith(
      'p1',
      name: 'A plan with a fairly long name that has to wrap somewhere',
      activities: [
        {
          'id': 'a1',
          'name': 'Barbell back squat with a pause at the bottom',
          'duration': 120,
          'type': 'exercise',
          'sets': 3,
          'reps': '8-10',
          'weight': '100 kg',
          'media': [media('m1'), media('m2', mime: 'video/mp4')],
        },
        {'id': 'a2', 'name': 'Rest', 'duration': 60, 'type': 'rest'},
        {
          'id': 'a3',
          'name': 'Read about bracing',
          'duration': 30,
          'type': 'learning',
          'description': 'Keep the ribs down',
        },
      ],
    ),
    planWith('p2'),
  ],
);

void main() {
  for (final width in [360.0, 600.0, 840.0, 1280.0]) {
    group('at $width dp with text scale 1.3', () {
      testWidgets('the plan list', (tester) async {
        final services = await adminServices(tester, _server());
        await pumpAtWidth(tester, adminApp(services), width, textScale: 1.3);
        expect(tester.takeException(), isNull);
        expect(find.byType(PlansListPane), findsOneWidget);
      });

      testWidgets('the editor with media, and the add form', (tester) async {
        final services = await adminServices(tester, _server());
        await pumpAtWidth(
          tester,
          adminApp(services, initialLocation: '/admin'),
          width,
          textScale: 1.3,
        );
        await tester.tap(
          find.descendant(
            of: find.byType(PlansListPane),
            matching: find.textContaining('A plan with a fairly').first,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(PlanEditorPane), findsOneWidget);

        await tester.tap(find.textContaining('Media').first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.drag(find.byType(PlanEditorPane), const Offset(0, -3000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(ActivityTile), findsWidgets);
      });

      testWidgets('the videos tab', (tester) async {
        final services = await adminServices(tester, _server());
        await pumpAtWidth(tester, adminApp(services), width, textScale: 1.3);
        await tester.tap(find.widgetWithText(Tab, 'Videos'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Edit video Mobility'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('every control on the editor route is at least 48 dp', (
    tester,
  ) async {
    final services = await adminServices(tester, _server());
    await pumpAtWidth(
      tester,
      adminApp(services, initialLocation: '/admin/plans/p1'),
      360,
    );
    final buttons = find.descendant(
      of: find.byType(PlanEditorPane),
      matching: find.byWidgetPredicate(
        (w) =>
            w is IconButton ||
            w is FilledButton ||
            w is OutlinedButton ||
            w is TextButton,
      ),
    );
    expect(buttons, findsWidgets);
    for (final element in buttons.evaluate()) {
      final size = tester.getSize(find.byWidget(element.widget));
      expect(size.width, greaterThanOrEqualTo(48), reason: '${element.widget}');
      expect(
        size.height,
        greaterThanOrEqualTo(48),
        reason: '${element.widget}',
      );
    }
  });
}
