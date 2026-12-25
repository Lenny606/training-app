import 'dart:async';

import 'package:apex/data/api_exception.dart';
import 'package:apex/features/auth/auth_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/responsive.dart';

typedef _Submit = Future<void> Function(String email, String password);

Widget _form({
  required _Submit onSubmit,
  bool register = false,
  VoidCallback? onFooterTap,
}) {
  return MaterialApp(
    home: AuthForm(
      title: register ? 'Create account' : 'Sign in',
      submitLabel: register ? 'Create account' : 'Sign in',
      onSubmit: onSubmit,
      footerPrompt: 'No account yet?',
      footerLinkLabel: 'Create one',
      onFooterTap: onFooterTap ?? () {},
      register: register,
    ),
  );
}

Future<void> _fill(WidgetTester tester, String email, String password) async {
  await tester.enterText(find.byType(TextFormField).at(0), email);
  await tester.enterText(find.byType(TextFormField).at(1), password);
}

Finder _submitButton() => find.byType(FilledButton);

bool _passwordObscured(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField).at(1)).obscureText;

void main() {
  group('validation', () {
    testWidgets('an invalid email blocks the submit', (tester) async {
      var calls = 0;
      await pumpAtWidth(tester, _form(onSubmit: (_, _) async => calls++), 400);

      await _fill(tester, 'not-an-email', 'secret');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle();

      expect(find.text('Enter a valid email address.'), findsOneWidget);
      expect(calls, 0);
    });

    testWidgets('an empty email and password are reported', (tester) async {
      await pumpAtWidth(tester, _form(onSubmit: (_, _) async {}), 400);

      await tester.tap(_submitButton());
      await tester.pumpAndSettle();

      expect(find.text('Enter your email.'), findsOneWidget);
      expect(find.text('Enter your password.'), findsOneWidget);
    });

    testWidgets('registration requires at least 8 characters', (tester) async {
      var calls = 0;
      await pumpAtWidth(
        tester,
        _form(onSubmit: (_, _) async => calls++, register: true),
        400,
      );

      await _fill(tester, 'a@b.cz', '1234567');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle();
      expect(
        find.text('Password must be at least 8 characters.'),
        findsOneWidget,
      );
      expect(calls, 0);

      await tester.enterText(find.byType(TextFormField).at(1), '12345678');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle();
      expect(calls, 1);
    });

    testWidgets('sign in accepts a short password', (tester) async {
      var calls = 0;
      await pumpAtWidth(tester, _form(onSubmit: (_, _) async => calls++), 400);

      await _fill(tester, 'a@b.cz', 'x');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle();

      expect(calls, 1);
    });

    testWidgets('the email is trimmed before it is submitted', (tester) async {
      String? sent;
      await pumpAtWidth(
        tester,
        _form(onSubmit: (email, _) async => sent = email),
        400,
      );

      await _fill(tester, '  a@b.cz ', 'secret');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle();

      expect(sent, 'a@b.cz');
    });
  });

  group('submitting', () {
    testWidgets('the button and fields are disabled until it finishes', (
      tester,
    ) async {
      final completer = Completer<void>();
      await pumpAtWidth(
        tester,
        _form(onSubmit: (_, _) => completer.future),
        400,
      );

      await _fill(tester, 'a@b.cz', 'secret');
      await tester.tap(_submitButton());
      await tester.pump();

      expect(tester.widget<FilledButton>(_submitButton()).onPressed, isNull);
      expect(find.text('Please wait…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).readOnly,
        isTrue,
      );

      completer.complete();
      await tester.pumpAndSettle();

      expect(tester.widget<FilledButton>(_submitButton()).onPressed, isNotNull);
      expect(find.text('Sign in'), findsWidgets);
    });

    testWidgets('a server error is shown and the form is usable again', (
      tester,
    ) async {
      await pumpAtWidth(
        tester,
        _form(
          onSubmit: (_, _) async => throw const ApiException(
            statusCode: 401,
            code: 'unauthorized',
            message: 'Invalid email or password.',
          ),
        ),
        400,
      );

      await _fill(tester, 'a@b.cz', 'secret');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle();

      expect(find.text('Invalid email or password.'), findsOneWidget);
      expect(tester.widget<FilledButton>(_submitButton()).onPressed, isNotNull);
    });

    testWidgets('the error disappears on the next attempt', (tester) async {
      var fail = true;
      await pumpAtWidth(
        tester,
        _form(
          onSubmit: (_, _) async {
            if (fail) {
              throw const ApiException(
                statusCode: 429,
                code: 'rate_limited',
                message: 'Too many attempts.',
              );
            }
          },
        ),
        400,
      );

      await _fill(tester, 'a@b.cz', 'secret');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle();
      expect(find.text('Too many attempts.'), findsOneWidget);

      fail = false;
      await tester.tap(_submitButton());
      await tester.pumpAndSettle();
      expect(find.text('Too many attempts.'), findsNothing);
    });

    testWidgets('a network failure gets a readable message', (tester) async {
      await pumpAtWidth(
        tester,
        _form(onSubmit: (_, _) async => throw const NetworkException()),
        400,
      );

      await _fill(tester, 'a@b.cz', 'secret');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Could not reach the server. Check your connection and try again.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('an unexpected error gets a generic message', (tester) async {
      await pumpAtWidth(
        tester,
        _form(onSubmit: (_, _) async => throw StateError('boom')),
        400,
      );

      await _fill(tester, 'a@b.cz', 'secret');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle();

      expect(find.text('Something went wrong. Please try again.'), findsOne);
    });
  });

  group('password visibility', () {
    testWidgets('the toggle reveals and hides the password', (tester) async {
      await pumpAtWidth(tester, _form(onSubmit: (_, _) async {}), 400);
      expect(_passwordObscured(tester), isTrue);

      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();
      expect(_passwordObscured(tester), isFalse);

      await tester.tap(find.byTooltip('Hide password'));
      await tester.pump();
      expect(_passwordObscured(tester), isTrue);
    });
  });

  group('footer', () {
    testWidgets('the link calls onFooterTap', (tester) async {
      var taps = 0;
      await pumpAtWidth(
        tester,
        _form(onSubmit: (_, _) async {}, onFooterTap: () => taps++),
        400,
      );

      await tester.tap(find.text('Create one'));

      expect(taps, 1);
    });
  });
}
