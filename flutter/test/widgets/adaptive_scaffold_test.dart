import 'package:apex/app.dart';
import 'package:apex/widgets/adaptive_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_auth.dart';
import '../helpers/responsive.dart';

Widget _scaffold({int index = 0, ValueChanged<int>? onSelected}) {
  return MaterialApp(
    home: AdaptiveScaffold(
      currentIndex: index,
      onSelected: onSelected ?? (_) {},
      body: const Text('body'),
    ),
  );
}

void main() {
  testWidgets('compact width shows only a NavigationBar', (tester) async {
    await pumpAtWidth(tester, _scaffold(), 360);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
  });

  testWidgets('medium width shows a collapsed NavigationRail', (tester) async {
    await pumpAtWidth(tester, _scaffold(), 700);
    expect(find.byType(NavigationBar), findsNothing);
    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(rail.extended, isFalse);
    expect(rail.labelType, NavigationRailLabelType.none);
  });

  testWidgets('expanded width shows an extended NavigationRail', (
    tester,
  ) async {
    await pumpAtWidth(tester, _scaffold(), 1000);
    expect(find.byType(NavigationBar), findsNothing);
    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(rail.extended, isTrue);
  });

  testWidgets('tapping a destination reports its index', (tester) async {
    int? selected;
    await pumpAtWidth(tester, _scaffold(onSelected: (i) => selected = i), 360);
    await tester.tap(find.text('Videos'));
    expect(selected, 2);
  });

  testWidgets('the rail shows Sign out only when a handler is given', (
    tester,
  ) async {
    await pumpAtWidth(tester, _scaffold(), 700);
    expect(find.byTooltip('Sign out'), findsNothing);

    await pumpAtWidth(
      tester,
      MaterialApp(
        home: AdaptiveScaffold(
          currentIndex: 0,
          onSelected: (_) {},
          onSignOut: () {},
          body: const Text('body'),
        ),
      ),
      1000,
    );
    expect(find.text('Sign out'), findsOneWidget);
  });

  group('app shell', () {
    for (final width in [360.0, 600.0, 840.0, 1280.0]) {
      testWidgets('renders at $width dp with text scale 1.3', (tester) async {
        final services = await signedInServices(tester);
        await pumpAtWidth(
          tester,
          ApexApp(services: services),
          width,
          textScale: 1.3,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Workout'), findsWidgets);
      });
    }

    testWidgets('switching tabs shows the matching screen', (tester) async {
      final services = await signedInServices(tester);
      await pumpAtWidth(tester, ApexApp(services: services), 360);
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Center),
          matching: find.text('Settings'),
        ),
        findsOneWidget,
      );
      expect(find.text('Sign out'), findsOneWidget);
    });
  });
}
