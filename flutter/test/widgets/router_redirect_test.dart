import 'package:apex/data/auth_service.dart';
import 'package:apex/router.dart';
import 'package:apex/widgets/services_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../helpers/fake_auth.dart';

String? _redirect(AuthStatus status, String location) =>
    authRedirect(status: status, location: Uri.parse(location));

String _currentLocation(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.toString();

void main() {
  group('safeRedirectTarget', () {
    test('accepts in-app paths with a query', () {
      expect(safeRedirectTarget('/'), '/');
      expect(safeRedirectTarget('/videos'), '/videos');
      expect(safeRedirectTarget('/?plan=abc'), '/?plan=abc');
    });

    test('rejects everything else', () {
      for (final raw in [
        null,
        '',
        'videos',
        '//evil.example',
        '//evil.example/path',
        r'/\evil.example',
        'https://evil.example',
        'http://evil.example/',
        'javascript:alert(1)',
        '/ok\npath',
        '/with\\backslash',
      ]) {
        expect(safeRedirectTarget(raw), isNull, reason: '$raw');
      }
    });
  });

  group('authRedirect', () {
    test('unknown parks every location on the splash screen', () {
      expect(
        _redirect(AuthStatus.unknown, '/videos'),
        '/splash?from=%2Fvideos',
      );
      expect(
        _redirect(AuthStatus.unknown, '/?plan=a'),
        '/splash?from=%2F%3Fplan%3Da',
      );
      expect(_redirect(AuthStatus.unknown, '/splash?from=%2F'), isNull);
    });

    test('signedOut sends protected locations to login with redirect', () {
      expect(
        _redirect(AuthStatus.signedOut, '/videos'),
        '/login?redirect=%2Fvideos',
      );
      expect(
        _redirect(AuthStatus.signedOut, '/?plan=a'),
        '/login?redirect=%2F%3Fplan%3Da',
      );
    });

    test('signedOut leaves the root without a redirect parameter', () {
      expect(_redirect(AuthStatus.signedOut, '/'), '/login');
    });

    test('signedOut stays on login and register', () {
      expect(_redirect(AuthStatus.signedOut, '/login'), isNull);
      expect(_redirect(AuthStatus.signedOut, '/login?redirect=%2Fx'), isNull);
      expect(_redirect(AuthStatus.signedOut, '/register'), isNull);
    });

    test('signedOut resolves the splash screen to the remembered target', () {
      expect(
        _redirect(AuthStatus.signedOut, '/splash?from=%2Fvideos'),
        '/login?redirect=%2Fvideos',
      );
      expect(_redirect(AuthStatus.signedOut, '/splash'), '/login');
      expect(
        _redirect(AuthStatus.signedOut, '/splash?from=%2F%2Fevil.example'),
        '/login',
      );
    });

    test('signedIn leaves login and register for the root', () {
      expect(_redirect(AuthStatus.signedIn, '/login'), '/');
      expect(_redirect(AuthStatus.signedIn, '/register'), '/');
    });

    test('signedIn follows a safe redirect parameter', () {
      expect(
        _redirect(AuthStatus.signedIn, '/login?redirect=%2Fvideos'),
        '/videos',
      );
      expect(
        _redirect(AuthStatus.signedIn, '/register?redirect=%2F%3Fplan%3Da'),
        '/?plan=a',
      );
    });

    test('signedIn ignores an external redirect parameter', () {
      for (final redirect in [
        '//evil.example',
        'https://evil.example',
        '%2F%5Cevil.example',
        'javascript:alert(1)',
      ]) {
        expect(
          _redirect(AuthStatus.signedIn, '/login?redirect=$redirect'),
          '/',
          reason: redirect,
        );
      }
    });

    test('signedIn does not loop back to the auth screens', () {
      expect(_redirect(AuthStatus.signedIn, '/login?redirect=%2Flogin'), '/');
    });

    test('signedIn resolves the splash screen to the remembered target', () {
      expect(
        _redirect(AuthStatus.signedIn, '/splash?from=%2Fvideos'),
        '/videos',
      );
      expect(_redirect(AuthStatus.signedIn, '/splash'), '/');
    });

    test('signedIn leaves protected locations alone', () {
      expect(_redirect(AuthStatus.signedIn, '/videos'), isNull);
      expect(_redirect(AuthStatus.signedIn, '/'), isNull);
    });
  });

  group('router with a fake AuthService', () {
    late FakeAuth auth;
    late GoRouter router;

    Future<void> pumpApp(WidgetTester tester, {double width = 400}) async {
      router = buildRouter(auth);
      addTearDown(router.dispose);
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final services = await signedInServices(tester);
      await tester.pumpWidget(
        ServicesScope(
          services: services,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
    }

    testWidgets('unknown shows the splash and settles once known', (
      tester,
    ) async {
      auth = FakeAuth(AuthStatus.unknown);
      await pumpApp(tester);
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(_currentLocation(router), startsWith('/splash'));

      auth.status = AuthStatus.signedIn;
      await tester.pumpAndSettle();

      expect(_currentLocation(router), '/');
      expect(find.text('Workout'), findsWidgets);
    });

    testWidgets('unknown then signed out lands on the login screen', (
      tester,
    ) async {
      auth = FakeAuth(AuthStatus.unknown);
      await pumpApp(tester);
      await tester.pump();

      auth.status = AuthStatus.signedOut;
      await tester.pumpAndSettle();

      expect(_currentLocation(router), '/login');
      expect(find.text('Sign in'), findsWidgets);
    });

    testWidgets('signed out keeps the requested path through login', (
      tester,
    ) async {
      auth = FakeAuth(AuthStatus.signedOut);
      await pumpApp(tester);
      await tester.pumpAndSettle();

      router.go('/videos');
      await tester.pumpAndSettle();
      expect(_currentLocation(router), '/login?redirect=%2Fvideos');

      await tester.enterText(find.byType(TextFormField).at(0), 'a@b.cz');
      await tester.enterText(find.byType(TextFormField).at(1), 'secret');
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(_currentLocation(router), '/videos');
    });

    testWidgets('the register link keeps the redirect parameter', (
      tester,
    ) async {
      auth = FakeAuth(AuthStatus.signedOut);
      await pumpApp(tester);
      router.go('/videos');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Create one'));
      await tester.pumpAndSettle();
      expect(_currentLocation(router), '/register?redirect=%2Fvideos');

      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(_currentLocation(router), '/login?redirect=%2Fvideos');
    });

    testWidgets('an external redirect is ignored after signing in', (
      tester,
    ) async {
      auth = FakeAuth(AuthStatus.signedOut);
      await pumpApp(tester);
      router.go('/login?redirect=https%3A%2F%2Fevil.example');
      await tester.pumpAndSettle();

      auth.status = AuthStatus.signedIn;
      await tester.pumpAndSettle();

      expect(_currentLocation(router), '/');
    });

    testWidgets('a protocol-relative redirect is ignored after signing in', (
      tester,
    ) async {
      auth = FakeAuth(AuthStatus.signedOut);
      await pumpApp(tester);
      router.go('/login?redirect=%2F%2Fevil.example');
      await tester.pumpAndSettle();

      auth.status = AuthStatus.signedIn;
      await tester.pumpAndSettle();

      expect(_currentLocation(router), '/');
    });

    testWidgets('signed in is moved off login and register', (tester) async {
      auth = FakeAuth(AuthStatus.signedIn);
      await pumpApp(tester);
      await tester.pumpAndSettle();

      router.go('/login');
      await tester.pumpAndSettle();
      expect(_currentLocation(router), '/');

      router.go('/register');
      await tester.pumpAndSettle();
      expect(_currentLocation(router), '/');
    });

    testWidgets('losing the session sends the user to login', (tester) async {
      auth = FakeAuth(AuthStatus.signedIn);
      await pumpApp(tester);
      await tester.pumpAndSettle();

      auth.status = AuthStatus.signedOut;
      await tester.pumpAndSettle();

      expect(_currentLocation(router), '/login');
    });

    testWidgets('Settings has a Sign out button that logs out', (tester) async {
      auth = FakeAuth(AuthStatus.signedIn);
      await pumpApp(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Sign out'));
      await tester.pumpAndSettle();

      expect(auth.logouts, 1);
      expect(_currentLocation(router), startsWith('/login'));
    });

    testWidgets('the rail shows Sign out on medium and expanded widths', (
      tester,
    ) async {
      auth = FakeAuth(AuthStatus.signedIn);
      await pumpApp(tester, width: 700);
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Sign out'));
      await tester.pumpAndSettle();

      expect(auth.logouts, 1);
      expect(find.text('Sign in'), findsWidgets);
    });
  });
}
