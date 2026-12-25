import 'package:apex/data/auth_service.dart';
import 'package:apex/features/auth/login_screen.dart';
import 'package:apex/features/auth/register_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_auth.dart';
import '../helpers/responsive.dart';

const _widths = [360.0, 600.0, 840.0, 1280.0];

void main() {
  for (final width in _widths) {
    testWidgets('login renders at $width dp with text scale 1.3', (
      tester,
    ) async {
      final auth = FakeAuth(AuthStatus.signedOut);
      await pumpAtWidth(
        tester,
        MaterialApp(
          home: LoginScreen(auth: auth, onShowRegister: () {}),
        ),
        width,
        textScale: 1.3,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Sign in'), findsWidgets);
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(
        tester.getSize(find.byType(TextFormField).first).width,
        lessThanOrEqualTo(420),
      );
    });

    testWidgets('register renders at $width dp with text scale 1.3', (
      tester,
    ) async {
      final auth = FakeAuth(AuthStatus.signedOut);
      await pumpAtWidth(
        tester,
        MaterialApp(
          home: RegisterScreen(auth: auth, onShowLogin: () {}),
        ),
        width,
        textScale: 1.3,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Create account'), findsWidgets);
      expect(find.text('At least 8 characters.'), findsOneWidget);
      expect(
        tester.getSize(find.byType(TextFormField).first).width,
        lessThanOrEqualTo(420),
      );
    });
  }

  testWidgets('the form stays scrollable on a short screen', (tester) async {
    final auth = FakeAuth(AuthStatus.signedOut);
    tester.view.physicalSize = const Size(360, 300);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(auth: auth, onShowRegister: () {}),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
  });

  testWidgets('submitting the login form calls AuthService.login', (
    tester,
  ) async {
    final auth = FakeAuth(AuthStatus.signedOut);
    String? sent;
    auth.onLogin = (email, password) async => sent = '$email|$password';
    await pumpAtWidth(
      tester,
      MaterialApp(
        home: LoginScreen(auth: auth, onShowRegister: () {}),
      ),
      400,
    );

    await tester.enterText(find.byType(TextFormField).at(0), 'a@b.cz');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(sent, 'a@b.cz|secret');
    expect(auth.status, AuthStatus.signedIn);
  });

  testWidgets('submitting the register form calls AuthService.register', (
    tester,
  ) async {
    final auth = FakeAuth(AuthStatus.signedOut);
    String? sent;
    auth.onRegister = (email, password) async => sent = '$email|$password';
    await pumpAtWidth(
      tester,
      MaterialApp(
        home: RegisterScreen(auth: auth, onShowLogin: () {}),
      ),
      400,
    );

    await tester.enterText(find.byType(TextFormField).at(0), 'a@b.cz');
    await tester.enterText(find.byType(TextFormField).at(1), '12345678');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(sent, 'a@b.cz|12345678');
  });
}
