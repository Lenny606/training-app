import 'dart:io';

import 'package:apex/data/api_exception.dart';
import 'package:apex/data/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'support.dart';

void main() {
  group('ApiClient', () {
    test(
      'returns the decoded JSON object on success and sends the bearer',
      () async {
        final h = await Harness.create((request) async {
          if (request.url.path == '/api/v1/auth/login') {
            return jsonResponse(tokenSession());
          }
          return jsonResponse({'plans': []});
        });
        await h.auth.login('a@b.cz', 'secret-pass');

        final json = await h.api.getJson('/api/v1/plans');

        expect(json, {'plans': []});
        expect(
          h.requests.last.request.headers['Authorization'],
          'Bearer access-1',
        );
        expect(h.api.connectivity.isOnline, isTrue);
      },
    );

    test('does not send the bearer in cookie mode', () async {
      final h = await Harness.create(
        (request) async => jsonResponse({'ok': true}),
        useBearer: false,
      );

      await h.api.getJson('/api/v1/me');

      expect(
        h.requests.single.request.headers.containsKey('Authorization'),
        isFalse,
      );
    });

    test('401 invalid_token refreshes once and retries the request', () async {
      final h = await Harness.create((request) async {
        switch (request.url.path) {
          case '/api/v1/auth/login':
            return jsonResponse(tokenSession());
          case '/api/v1/auth/refresh':
            return jsonResponse(
              tokenSession(access: 'access-2', refresh: 'refresh-2'),
            );
          default:
            return request.headers['Authorization'] == 'Bearer access-2'
                ? jsonResponse({'plans': []})
                : jsonResponse(
                    {
                      'error': {'code': 'unauthorized', 'message': 'expired'},
                    },
                    401,
                    invalidTokenHeader,
                  );
        }
      });
      await h.auth.login('a@b.cz', 'secret-pass');

      final json = await h.api.getJson('/api/v1/plans');

      expect(json, {'plans': []});
      expect(h.count('/api/v1/auth/refresh'), 1);
      expect(h.count('/api/v1/plans'), 2);
      expect(
        h.requests.firstWhere((r) => r.path == '/api/v1/auth/refresh').body,
        {'transport': 'token', 'refreshToken': 'refresh-1'},
      );
      expect(h.tokenStore.token, 'refresh-2');
    });

    test(
      'a plain-text 401 from a legacy route also triggers the refresh',
      () async {
        final h = await Harness.create((request) async {
          switch (request.url.path) {
            case '/api/v1/auth/login':
              return jsonResponse(tokenSession());
            case '/api/v1/auth/refresh':
              return jsonResponse(tokenSession(access: 'access-2'));
            default:
              return request.headers['Authorization'] == 'Bearer access-2'
                  ? jsonResponse({'sessions': []})
                  : http.Response('Authentication required.', 401);
          }
        });
        await h.auth.login('a@b.cz', 'secret-pass');

        expect(await h.api.getJson('/api/chat/sessions'), {'sessions': []});
        expect(h.count('/api/v1/auth/refresh'), 1);
      },
    );

    test('failed refresh throws AuthExpiredException and signs out', () async {
      final h = await Harness.create((request) async {
        switch (request.url.path) {
          case '/api/v1/auth/login':
            return jsonResponse(tokenSession());
          case '/api/v1/auth/refresh':
            return jsonResponse({
              'error': {
                'code': 'unauthorized',
                'message': 'Not authenticated.',
              },
            }, 401);
          default:
            return jsonResponse(
              {
                'error': {'code': 'unauthorized', 'message': 'expired'},
              },
              401,
              invalidTokenHeader,
            );
        }
      });
      await h.auth.login('a@b.cz', 'secret-pass');

      await expectLater(
        h.api.getJson('/api/v1/plans'),
        throwsA(isA<AuthExpiredException>()),
      );

      expect(h.auth.status, AuthStatus.signedOut);
      expect(h.tokenStore.token, isNull);
    });

    test(
      'a second 401 after a successful refresh is AuthExpiredException',
      () async {
        final h = await Harness.create((request) async {
          switch (request.url.path) {
            case '/api/v1/auth/login':
              return jsonResponse(tokenSession());
            case '/api/v1/auth/refresh':
              return jsonResponse(tokenSession(access: 'access-2'));
            default:
              return jsonResponse(
                {
                  'error': {'code': 'unauthorized', 'message': 'nope'},
                },
                401,
                invalidTokenHeader,
              );
          }
        });
        await h.auth.login('a@b.cz', 'secret-pass');

        await expectLater(
          h.api.getJson('/api/v1/plans'),
          throwsA(isA<AuthExpiredException>()),
        );

        expect(h.count('/api/v1/auth/refresh'), 1);
        expect(h.auth.status, AuthStatus.signedOut);
      },
    );

    test(
      'a 401 in cookie mode is AuthExpiredException without a refresh',
      () async {
        final h = await Harness.create(
          (request) async => jsonResponse({
            'error': {
              'code': 'unauthorized',
              'message': 'Authentication required.',
            },
          }, 401),
          useBearer: false,
        );

        await expectLater(
          h.api.getJson('/api/v1/plans'),
          throwsA(isA<AuthExpiredException>()),
        );

        expect(h.count('/api/v1/auth/refresh'), 0);
      },
    );

    test('two concurrent 401s trigger a single refresh', () async {
      final h = await Harness.create((request) async {
        switch (request.url.path) {
          case '/api/v1/auth/login':
            return jsonResponse(tokenSession());
          case '/api/v1/auth/refresh':
            await Future<void>.delayed(const Duration(milliseconds: 30));
            return jsonResponse(tokenSession(access: 'access-2'));
          default:
            return request.headers['Authorization'] == 'Bearer access-2'
                ? jsonResponse({'path': request.url.path})
                : jsonResponse(
                    {
                      'error': {'code': 'unauthorized', 'message': 'expired'},
                    },
                    401,
                    invalidTokenHeader,
                  );
        }
      });
      await h.auth.login('a@b.cz', 'secret-pass');

      final results = await Future.wait([
        h.api.getJson('/api/v1/plans'),
        h.api.getJson('/api/v1/videos'),
      ]);

      expect(results[0], {'path': '/api/v1/plans'});
      expect(results[1], {'path': '/api/v1/videos'});
      expect(h.count('/api/v1/auth/refresh'), 1);
    });

    test(
      'a request that lost the race reuses the already refreshed token',
      () async {
        var delayedOnce = false;
        final h = await Harness.create((request) async {
          switch (request.url.path) {
            case '/api/v1/auth/login':
              return jsonResponse(tokenSession());
            case '/api/v1/auth/refresh':
              return jsonResponse(tokenSession(access: 'access-2'));
            case '/api/v1/videos':
              // Answers 401 for the stale token only after the refresh finished.
              if (!delayedOnce) {
                await Future<void>.delayed(const Duration(milliseconds: 60));
                delayedOnce = true;
              }
              return request.headers['Authorization'] == 'Bearer access-2'
                  ? jsonResponse({'videos': []})
                  : jsonResponse(
                      {
                        'error': {'code': 'unauthorized', 'message': 'expired'},
                      },
                      401,
                      invalidTokenHeader,
                    );
            default:
              return request.headers['Authorization'] == 'Bearer access-2'
                  ? jsonResponse({'plans': []})
                  : jsonResponse(
                      {
                        'error': {'code': 'unauthorized', 'message': 'expired'},
                      },
                      401,
                      invalidTokenHeader,
                    );
          }
        });
        await h.auth.login('a@b.cz', 'secret-pass');

        await Future.wait([
          h.api.getJson('/api/v1/plans'),
          h.api.getJson('/api/v1/videos'),
        ]);

        expect(h.count('/api/v1/auth/refresh'), 1);
      },
    );

    test(
      'a timeout becomes NetworkException and marks the app offline',
      () async {
        final h = await Harness.create((request) async {
          await Future<void>.delayed(const Duration(milliseconds: 300));
          return jsonResponse({'ok': true});
        }, timeout: const Duration(milliseconds: 30));

        await expectLater(
          h.api.getJson('/api/v1/plans'),
          throwsA(isA<NetworkException>()),
        );

        expect(h.api.connectivity.isOnline, isFalse);
      },
    );

    test('socket and client errors become NetworkException', () async {
      var fail = true;
      final h = await Harness.create((request) async {
        if (fail) throw const SocketException('unreachable');
        return jsonResponse({'ok': true});
      });

      await expectLater(h.api.getJson('/x'), throwsA(isA<NetworkException>()));
      expect(h.api.connectivity.isOnline, isFalse);

      fail = false;
      await h.api.getJson('/x');
      expect(h.api.connectivity.isOnline, isTrue);
    });

    test('404 maps to ApiException with code not_found', () async {
      final h = await Harness.create(
        (request) async => jsonResponse({
          'error': {'code': 'not_found', 'message': 'Plan not found: x'},
        }, 404),
      );

      await expectLater(
        h.api.getJson('/api/v1/plans/x'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 404)
              .having((e) => e.code, 'code', 'not_found')
              .having((e) => e.message, 'message', 'Plan not found: x'),
        ),
      );
    });

    test('validation errors keep their issues', () async {
      final h = await Harness.create(
        (request) async => jsonResponse({
          'error': {
            'code': 'validation',
            'message': 'Too short',
            'issues': [
              {
                'path': ['name'],
              },
            ],
          },
        }, 400),
      );

      await expectLater(
        h.api.postJson('/api/v1/plans', body: {}),
        throwsA(
          isA<ApiException>().having((e) => e.issues, 'issues', hasLength(1)),
        ),
      );
    });

    test('a 500 with a plain text body keeps the text as message', () async {
      final h = await Harness.create(
        (request) async => http.Response('Something exploded', 500),
      );

      await expectLater(
        h.api.getJson('/x'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 500)
              .having((e) => e.code, 'code', 'internal')
              .having((e) => e.message, 'message', 'Something exploded'),
        ),
      );
    });

    test(
      'a 2xx response with broken JSON is an invalid_response ApiException',
      () async {
        final h = await Harness.create(
          (request) async => http.Response('{"plans": [', 200),
        );

        await expectLater(
          h.api.getJson('/api/v1/plans'),
          throwsA(
            isA<ApiException>().having(
              (e) => e.code,
              'code',
              'invalid_response',
            ),
          ),
        );
      },
    );

    test('a 2xx response that is not an object is invalid_response', () async {
      final h = await Harness.create(
        (request) async => http.Response('[1,2]', 200),
      );

      await expectLater(
        h.api.getJson('/x'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'invalid_response'),
        ),
      );
    });

    test('send rebuilds the request for the retry after a refresh', () async {
      var builds = 0;
      final h = await Harness.create((request) async {
        switch (request.url.path) {
          case '/api/v1/auth/login':
            return jsonResponse(tokenSession());
          case '/api/v1/auth/refresh':
            return jsonResponse(tokenSession(access: 'access-2'));
          default:
            return request.headers['Authorization'] == 'Bearer access-2'
                ? http.Response('data: ok\n\n', 200)
                : http.Response('Authentication required.', 401);
        }
      });
      await h.auth.login('a@b.cz', 'secret-pass');

      final response = await h.api.send(() {
        builds++;
        return http.Request('POST', h.api.uriFor('/api/chat'));
      });

      expect(response.statusCode, 200);
      expect(builds, 2);
    });
  });
}
