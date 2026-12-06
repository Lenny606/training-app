import 'dart:io';

import 'package:apex/data/api_exception.dart';
import 'package:apex/data/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  group('AuthService bootstrap, token transport', () {
    test('without a refresh token it signs out and makes no request', () async {
      final h = await Harness.create((request) async => jsonResponse({}));

      await h.auth.bootstrap();

      expect(h.auth.status, AuthStatus.signedOut);
      expect(h.requests, isEmpty);
    });

    test('with a refresh token it refreshes and signs in', () async {
      final h = await Harness.create(
        (request) async => jsonResponse(tokenSession(refresh: 'refresh-2')),
        storedRefreshToken: 'refresh-1',
      );

      await h.auth.bootstrap();

      expect(h.auth.status, AuthStatus.signedIn);
      expect(h.auth.user?.email, 'a@b.cz');
      expect(h.auth.accessToken, 'access-1');
      expect(h.auth.accessTokenExpiresAt, DateTime.utc(2026, 12, 6, 10, 15));
      expect(h.tokenStore.token, 'refresh-2');
      expect(h.requests.single.path, '/api/v1/auth/refresh');
      expect(h.requests.single.body, {
        'transport': 'token',
        'refreshToken': 'refresh-1',
      });
      expect(h.auth.mediaHeaders(), {'Authorization': 'Bearer access-1'});
    });

    test('a rejected refresh token clears the store and signs out', () async {
      final h = await Harness.create(
        (request) async => jsonResponse({
          'error': {'code': 'unauthorized', 'message': 'Not authenticated.'},
        }, 401),
        storedRefreshToken: 'stale',
      );

      await h.auth.bootstrap();

      expect(h.auth.status, AuthStatus.signedOut);
      expect(h.tokenStore.token, isNull);
    });

    test('a network failure signs out but keeps the refresh token', () async {
      final h = await Harness.create(
        (request) async => throw const SocketException('offline'),
        storedRefreshToken: 'refresh-1',
      );

      await h.auth.bootstrap();

      expect(h.auth.status, AuthStatus.signedOut);
      expect(h.tokenStore.token, 'refresh-1');
    });

    test('notifies listeners on status changes', () async {
      final h = await Harness.create(
        (request) async => jsonResponse(tokenSession()),
        storedRefreshToken: 'refresh-1',
      );
      var notifications = 0;
      h.auth.addListener(() => notifications++);

      await h.auth.bootstrap();

      expect(notifications, greaterThan(0));
    });
  });

  group('AuthService bootstrap, cookie transport', () {
    test('200 from /me signs in', () async {
      final h = await Harness.create(
        (request) async => jsonResponse({'user': userJson}),
        useBearer: false,
      );

      await h.auth.bootstrap();

      expect(h.auth.status, AuthStatus.signedIn);
      expect(h.auth.user?.id, 'user-1');
      expect(h.requests.single.path, '/api/v1/me');
      expect(
        h.requests.single.request.headers.containsKey('Authorization'),
        isFalse,
      );
      expect(h.auth.mediaHeaders(), isEmpty);
    });

    test('401 from /me signs out', () async {
      final h = await Harness.create(
        (request) async => jsonResponse({
          'error': {
            'code': 'unauthorized',
            'message': 'Authentication required.',
          },
        }, 401),
        useBearer: false,
      );

      await h.auth.bootstrap();

      expect(h.auth.status, AuthStatus.signedOut);
      expect(h.auth.user, isNull);
    });
  });

  group('AuthService login, register and logout', () {
    test('login sends transport token and stores the refresh token', () async {
      final h = await Harness.create(
        (request) async => jsonResponse(tokenSession()),
      );

      await h.auth.login('a@b.cz', 'secret-pass');

      expect(h.requests.single.path, '/api/v1/auth/login');
      expect(h.requests.single.body, {
        'email': 'a@b.cz',
        'password': 'secret-pass',
        'transport': 'token',
      });
      expect(h.auth.status, AuthStatus.signedIn);
      expect(h.tokenStore.token, 'refresh-1');
    });

    test(
      'login in cookie mode sends transport cookie and stores nothing',
      () async {
        final h = await Harness.create(
          (request) async => jsonResponse({'user': userJson}),
          useBearer: false,
        );

        await h.auth.login('a@b.cz', 'secret-pass');

        expect(h.requests.single.body['transport'], 'cookie');
        expect(h.auth.status, AuthStatus.signedIn);
        expect(h.auth.accessToken, isNull);
        expect(h.tokenStore.token, isNull);
      },
    );

    test('register posts to the register endpoint', () async {
      final h = await Harness.create(
        (request) async => jsonResponse(tokenSession(), 201),
      );

      await h.auth.register('new@b.cz', 'secret-pass');

      expect(h.requests.single.path, '/api/v1/auth/register');
      expect(h.requests.single.body['transport'], 'token');
      expect(h.auth.status, AuthStatus.signedIn);
    });

    test(
      'wrong credentials surface the server message and do not look expired',
      () async {
        final h = await Harness.create(
          (request) async => jsonResponse({
            'error': {
              'code': 'unauthorized',
              'message': 'Invalid email or password.',
            },
          }, 401),
        );

        await expectLater(
          h.auth.login('a@b.cz', 'wrong-pass'),
          throwsA(
            isA<ApiException>().having(
              (e) => e.message,
              'message',
              'Invalid email or password.',
            ),
          ),
        );
        expect(h.auth.status, AuthStatus.unknown);
      },
    );

    test(
      'logout revokes the token and clears user keys but keeps theme and sound',
      () async {
        final h = await Harness.create(
          (request) async => request.url.path == '/api/v1/auth/login'
              ? jsonResponse(tokenSession())
              : jsonResponse({'ok': true}),
          prefs: {
            'theme': 'dark',
            'sound-enabled': false,
            'workout-session-v1': '{}',
            'plans-cache-v1': '{}',
            'chat_model': 'gpt-4o-mini',
            'chat_session_gpt-4o-mini': 'abc',
            'chat_session_gpt-5.2': 'def',
          },
        );
        await h.auth.login('a@b.cz', 'secret-pass');

        await h.auth.logout();

        final logout = h.requests.last;
        expect(logout.path, '/api/v1/auth/logout');
        expect(logout.body, {'refreshToken': 'refresh-1'});
        expect(h.auth.status, AuthStatus.signedOut);
        expect(h.auth.user, isNull);
        expect(h.auth.accessToken, isNull);
        expect(h.tokenStore.token, isNull);
        expect(h.local.theme, 'dark');
        expect(h.local.soundEnabled, isFalse);
        expect(h.local.chatModel, 'gpt-4o-mini');
        expect(h.local.readWorkoutSession(), isNull);
        expect(h.local.readPlansCache(), isNull);
        expect(h.local.chatSession('gpt-4o-mini'), isNull);
        expect(h.local.chatSession('gpt-5.2'), isNull);
      },
    );

    test('logout works offline', () async {
      final h = await Harness.create(
        (request) async => request.url.path == '/api/v1/auth/login'
            ? jsonResponse(tokenSession())
            : throw const SocketException('offline'),
      );
      await h.auth.login('a@b.cz', 'secret-pass');

      await h.auth.logout();

      expect(h.auth.status, AuthStatus.signedOut);
      expect(h.tokenStore.token, isNull);
    });

    test('cookie logout posts an empty body', () async {
      final h = await Harness.create(
        (request) async => jsonResponse({'ok': true}),
        useBearer: false,
      );

      await h.auth.logout();

      expect(h.requests.single.body, isEmpty);
      expect(h.auth.status, AuthStatus.signedOut);
    });

    test('concurrent refresh calls share one request', () async {
      final h = await Harness.create((request) async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return jsonResponse(tokenSession(refresh: 'refresh-2'));
      }, storedRefreshToken: 'refresh-1');

      await Future.wait([h.auth.refresh(), h.auth.refresh(), h.auth.refresh()]);

      expect(h.requests, hasLength(1));
    });
  });
}
