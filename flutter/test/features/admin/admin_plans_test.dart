import 'package:apex/features/admin/plan_editor_pane.dart' show PlanEditorPane;
import 'package:apex/features/admin/plans_list_pane.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/responsive.dart';
import 'admin_harness.dart';

Finder _dialogButton(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

Finder _inList(Finder finder) =>
    find.descendant(of: find.byType(PlansListPane), matching: finder);

void main() {
  group('plan list', () {
    testWidgets('lists the plans with their activity counts', (tester) async {
      final services = await adminServices(tester, AdminServer());
      await pumpAtWidth(tester, adminApp(services), 360);

      expect(find.text('Plans'), findsWidgets);
      expect(find.text('Plan p1'), findsOneWidget);
      expect(find.text('Plan p3'), findsOneWidget);
      expect(find.text('2 activities'), findsNWidgets(3));
      expect(find.byType(PlanEditorPane), findsNothing);
    });

    testWidgets('shows an empty state', (tester) async {
      final services = await adminServices(tester, AdminServer(plans: []));
      await pumpAtWidth(tester, adminApp(services), 360);
      expect(find.text('No plans yet'), findsOneWidget);
    });

    testWidgets('shows an error with a retry', (tester) async {
      final server = AdminServer()..failPlansList = true;
      final services = await adminServices(tester, server);
      await pumpAtWidth(tester, adminApp(services), 360);

      expect(find.text('Boom'), findsOneWidget);
      server.failPlansList = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Plan p1'), findsOneWidget);
    });

    testWidgets('tapping a plan on a narrow screen opens the editor route', (
      tester,
    ) async {
      final services = await adminServices(tester, AdminServer());
      await pumpAtWidth(tester, adminApp(services), 360);

      await tester.tap(find.text('Plan p2'));
      await tester.pumpAndSettle();

      expect(find.byType(PlanEditorPane), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Plan p2'), findsOneWidget);
      expect(services.admin.selectedId, 'p2');

      await tester.tap(find.text('Plans'));
      await tester.pumpAndSettle();
      expect(find.byType(PlanEditorPane), findsNothing);
      expect(find.text('Plan p3'), findsOneWidget);
    });

    testWidgets('the editor route can be opened directly', (tester) async {
      final services = await adminServices(tester, AdminServer());
      await pumpAtWidth(
        tester,
        adminApp(services, initialLocation: '/admin/plans/p3'),
        360,
      );
      expect(find.widgetWithText(TextField, 'Plan p3'), findsOneWidget);
    });

    testWidgets('an unknown plan id says so', (tester) async {
      final services = await adminServices(tester, AdminServer());
      await pumpAtWidth(
        tester,
        adminApp(services, initialLocation: '/admin/plans/nope'),
        360,
      );
      expect(find.text('This plan no longer exists.'), findsOneWidget);
    });

    testWidgets('New creates the default plan and opens it', (tester) async {
      final server = AdminServer();
      final services = await adminServices(tester, server);
      await pumpAtWidth(tester, adminApp(services), 360);

      await tester.tap(find.text('New'));
      await tester.pumpAndSettle();

      final post = server.where('POST', '/api/v1/plans').single;
      expect(server.body(post)['name'], 'New Training Plan');
      expect(find.byType(PlanEditorPane), findsOneWidget);
      expect(
        find.widgetWithText(TextField, 'New Training Plan'),
        findsOneWidget,
      );
    });

    testWidgets('delete asks first and only then calls the server', (
      tester,
    ) async {
      final server = AdminServer();
      final services = await adminServices(tester, server);
      await pumpAtWidth(tester, adminApp(services), 360);

      await tester.tap(find.byTooltip('Delete plan: Plan p2'));
      await tester.pumpAndSettle();
      expect(
        find.text('Are you sure you want to delete this entire training plan?'),
        findsOneWidget,
      );
      await tester.tap(_dialogButton('Cancel'));
      await tester.pumpAndSettle();
      expect(server.where('DELETE'), isEmpty);

      await tester.tap(find.byTooltip('Delete plan: Plan p2'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(server.where('DELETE').single.url.path, '/api/v1/plans/p2');
      expect(find.text('Plan p2'), findsNothing);
    });

    testWidgets('the arrows reorder and persist, the first cannot go up', (
      tester,
    ) async {
      final server = AdminServer();
      final services = await adminServices(tester, server);
      await pumpAtWidth(tester, adminApp(services), 360);

      final up = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.arrow_upward).first,
      );
      expect(up.onPressed, isNull);

      await tester.tap(find.byTooltip('Move down: Plan p1'));
      await tester.pumpAndSettle();

      expect(
        server.body(server.where('POST', '/api/v1/plans/reorder').single),
        {
          'orderedIds': ['p2', 'p1', 'p3'],
        },
      );
      final y1 = tester.getTopLeft(find.text('Plan p1')).dy;
      final y2 = tester.getTopLeft(find.text('Plan p2')).dy;
      expect(y2, lessThan(y1));
    });

    testWidgets('a plan change signals the other screens', (tester) async {
      final services = await adminServices(tester, AdminServer());
      await pumpAtWidth(tester, adminApp(services), 360);
      final before = services.content.plans.value;

      await tester.tap(find.byTooltip('Move down: Plan p1'));
      await tester.pumpAndSettle();
      expect(services.content.plans.value, before + 1);
    });
  });

  group('two panes', () {
    testWidgets('selecting a plan shows its editor next to the list', (
      tester,
    ) async {
      final services = await adminServices(tester, AdminServer());
      await pumpAtWidth(tester, adminApp(services), 1280);

      expect(find.text('Select or create a plan'), findsOneWidget);
      await tester.tap(_inList(find.text('Plan p2')));
      await tester.pumpAndSettle();

      expect(find.byType(PlansListPane), findsOneWidget);
      expect(find.byType(PlanEditorPane), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Plan p2'), findsOneWidget);
    });

    testWidgets('the selection survives a switch to a narrow layout and back', (
      tester,
    ) async {
      final services = await adminServices(tester, AdminServer());
      await pumpAtWidth(tester, adminApp(services), 1280);
      await tester.tap(_inList(find.text('Plan p2')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Plan p2'),
        'Plan p2 edited',
      );
      await tester.pump();

      await pumpAtWidth(tester, adminApp(services), 400);
      expect(find.byType(PlanEditorPane), findsNothing);

      await pumpAtWidth(tester, adminApp(services), 1280);
      expect(find.widgetWithText(TextField, 'Plan p2 edited'), findsOneWidget);
      expect(services.admin.selectedId, 'p2');
    });

    testWidgets('switching plans with unsaved edits asks first', (
      tester,
    ) async {
      final services = await adminServices(tester, AdminServer());
      await pumpAtWidth(tester, adminApp(services), 1280);
      await tester.tap(_inList(find.text('Plan p1')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Plan p1'),
        'Changed',
      );
      await tester.pump();

      await tester.tap(_inList(find.text('Plan p2')));
      await tester.pumpAndSettle();
      expect(find.text('Discard unsaved changes?'), findsOneWidget);

      await tester.tap(_dialogButton('Cancel'));
      await tester.pumpAndSettle();
      expect(services.admin.selectedId, 'p1');
      expect(find.widgetWithText(TextField, 'Changed'), findsOneWidget);

      await tester.tap(_inList(find.text('Plan p2')));
      await tester.pumpAndSettle();
      await tester.tap(_dialogButton('Discard'));
      await tester.pumpAndSettle();
      expect(services.admin.selectedId, 'p2');
      expect(find.widgetWithText(TextField, 'Plan p2'), findsOneWidget);
    });

    testWidgets('switching to the Videos tab with unsaved edits asks first', (
      tester,
    ) async {
      final services = await adminServices(tester, AdminServer());
      await pumpAtWidth(tester, adminApp(services), 1280);
      await tester.tap(_inList(find.text('Plan p1')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Plan p1'),
        'Changed',
      );
      await tester.pump();

      await tester.tap(find.widgetWithText(Tab, 'Videos'));
      await tester.pumpAndSettle();
      expect(find.text('Discard unsaved changes?'), findsOneWidget);
      expect(find.text('Mobility'), findsNothing);

      await tester.tap(_dialogButton('Cancel'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Changed'), findsOneWidget);

      await tester.tap(find.widgetWithText(Tab, 'Videos'));
      await tester.pumpAndSettle();
      await tester.tap(_dialogButton('Discard'));
      await tester.pumpAndSettle();
      expect(find.text('Mobility'), findsOneWidget);
      expect(services.admin.hasUnsavedChanges, isFalse);
    });

    testWidgets('the Videos tab opens without a prompt when nothing changed', (
      tester,
    ) async {
      final services = await adminServices(tester, AdminServer());
      await pumpAtWidth(tester, adminApp(services), 1280);
      await tester.tap(find.widgetWithText(Tab, 'Videos'));
      await tester.pumpAndSettle();
      expect(find.text('Mobility'), findsOneWidget);
    });
  });

  group('editor route on a narrow screen', () {
    testWidgets('going back with unsaved edits asks first', (tester) async {
      final services = await adminServices(tester, AdminServer());
      await pumpAtWidth(tester, adminApp(services), 360);
      await tester.tap(find.text('Plan p1'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Plan p1'),
        'Changed',
      );
      await tester.pump();

      await tester.tap(find.widgetWithText(TextButton, 'Plans'));
      await tester.pumpAndSettle();
      expect(find.text('Discard unsaved changes?'), findsOneWidget);

      await tester.tap(_dialogButton('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(PlanEditorPane), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Plans'));
      await tester.pumpAndSettle();
      await tester.tap(_dialogButton('Discard'));
      await tester.pumpAndSettle();
      expect(find.byType(PlanEditorPane), findsNothing);
      expect(services.admin.hasUnsavedChanges, isFalse);
    });

    testWidgets('the system back gesture is guarded too', (tester) async {
      final services = await adminServices(tester, AdminServer());
      await pumpAtWidth(tester, adminApp(services), 360);
      await tester.tap(find.text('Plan p1'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Plan p1'),
        'Changed',
      );
      await tester.pump();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Discard unsaved changes?'), findsOneWidget);
      expect(find.byType(PlanEditorPane), findsOneWidget);
    });

    testWidgets('widening the window moves the editor beside the list', (
      tester,
    ) async {
      final services = await adminServices(tester, AdminServer());
      await pumpAtWidth(tester, adminApp(services), 360);
      await tester.tap(find.text('Plan p1'));
      await tester.pumpAndSettle();

      await pumpAtWidth(tester, adminApp(services), 1280);
      await tester.pumpAndSettle();
      expect(find.byType(PlansListPane), findsOneWidget);
      expect(find.byType(PlanEditorPane), findsOneWidget);
      expect(services.admin.selectedId, 'p1');
    });
  });
}
