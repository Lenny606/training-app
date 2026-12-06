import 'package:apex/app.dart';
import 'package:apex/features/admin/plans_list_pane.dart';
import 'package:apex/features/videos/videos_screen.dart';
import 'package:apex/features/workout/workout_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/responsive.dart';
import 'admin_harness.dart';

void _go(WidgetTester tester, String location) {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
}

Finder _dialogButton(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

void main() {
  testWidgets('a plan saved in Administration shows up in the timer', (
    tester,
  ) async {
    final services = await adminServices(tester, AdminServer());
    await pumpAtWidth(tester, ApexApp(services: services), 1280);
    expect(find.byType(WorkoutScreen), findsOneWidget);
    expect(find.text('Plan p1'), findsWidgets);

    _go(tester, '/admin');
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(PlansListPane),
        matching: find.text('Plan p1'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Plan p1'),
      'Renamed',
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 4));

    _go(tester, '/');
    await tester.pumpAndSettle();
    expect(find.text('Renamed'), findsWidgets);
    expect(find.text('Plan p1'), findsNothing);
  });

  testWidgets('a deleted plan disappears from the timer', (tester) async {
    final services = await adminServices(tester, AdminServer());
    await pumpAtWidth(tester, ApexApp(services: services), 1280);

    _go(tester, '/admin');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete plan: Plan p1'));
    await tester.pumpAndSettle();
    await tester.tap(_dialogButton('Delete'));
    await tester.pumpAndSettle();

    _go(tester, '/');
    await tester.pumpAndSettle();
    expect(find.text('Plan p1'), findsNothing);
    expect(find.text('Plan p2'), findsWidgets);
  });

  testWidgets('a video added in Administration shows up on the Videos page', (
    tester,
  ) async {
    final services = await adminServices(tester, AdminServer());
    await pumpAtWidth(tester, ApexApp(services: services), 1280);

    _go(tester, '/videos');
    await tester.pumpAndSettle();
    expect(find.text('Mobility'), findsOneWidget);

    _go(tester, '/admin');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Videos'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Title'),
      'Stretching',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'YouTube URL'),
      'https://youtu.be/dQw4w9WgXcQ',
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();

    _go(tester, '/videos');
    await tester.pumpAndSettle();
    expect(find.byType(VideosScreen), findsOneWidget);
    expect(find.text('Stretching'), findsOneWidget);
    expect(find.text('Mobility'), findsOneWidget);
  });

  testWidgets('leaving Administration with unsaved edits asks first', (
    tester,
  ) async {
    final services = await adminServices(tester, AdminServer());
    await pumpAtWidth(tester, ApexApp(services: services), 1280);
    _go(tester, '/admin');
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(PlansListPane),
        matching: find.text('Plan p1'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Plan p1'),
      'Changed',
    );
    await tester.pump();

    await tester.tap(find.text('Videos').first);
    await tester.pumpAndSettle();
    expect(find.text('Discard unsaved changes?'), findsOneWidget);
    expect(find.byType(VideosScreen), findsNothing);

    await tester.tap(_dialogButton('Cancel'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Changed'), findsOneWidget);

    await tester.tap(find.text('Videos').first);
    await tester.pumpAndSettle();
    await tester.tap(_dialogButton('Discard'));
    await tester.pumpAndSettle();
    expect(find.byType(VideosScreen), findsOneWidget);
    expect(services.admin.hasUnsavedChanges, isFalse);
  });

  testWidgets('signing out clears the open plan and its draft', (tester) async {
    final services = await adminServices(tester, AdminServer());
    await pumpAtWidth(tester, ApexApp(services: services), 1280);
    _go(tester, '/admin');
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(PlansListPane),
        matching: find.text('Plan p1'),
      ),
    );
    await tester.pumpAndSettle();
    expect(services.admin.selectedId, 'p1');

    await tester.runAsync(services.auth.logout);
    await tester.pumpAndSettle();

    expect(services.admin.selectedId, isNull);
    expect(services.admin.plans, isEmpty);
  });
}
