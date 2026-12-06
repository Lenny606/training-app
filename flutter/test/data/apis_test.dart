import 'package:apex/data/api_exception.dart';
import 'package:apex/data/api_tokens_api.dart';
import 'package:apex/data/chat_api.dart';
import 'package:apex/data/plans_api.dart';
import 'package:apex/data/videos_api.dart';
import 'package:apex/domain/plan.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  group('PlansApi', () {
    test('list parses plans with activities and media', () async {
      final h = await Harness.create(
        (request) async => jsonResponse({
          'plans': [planJson(), planJson(id: 'plan-2')],
        }),
        useBearer: false,
      );

      final plans = await PlansApi(h.api).list();

      expect(plans.map((p) => p.id), ['plan-1', 'plan-2']);
      final first = plans.first.activities.first;
      expect(first.type, ActivityType.exercise);
      expect(first.sets, 3);
      expect(first.media!.single.fileName, 'file-1.webp');
      expect(plans.first.totalDuration, 180);
      expect(h.requests.single.request.method, 'GET');
      expect(h.requests.single.path, '/api/v1/plans');
    });

    test(
      'get, create, update, remove and reorder use the documented routes',
      () async {
        final h = await Harness.create((request) async {
          if (request.method == 'DELETE') return jsonResponse({'id': 'plan-1'});
          if (request.url.path.endsWith('/reorder')) {
            return jsonResponse({'ok': true});
          }
          return jsonResponse({
            'plan': planJson(),
          }, request.method == 'POST' ? 201 : 200);
        }, useBearer: false);
        final api = PlansApi(h.api);

        expect((await api.get('plan-1')).name, 'Push day');
        await api.create({'name': 'Push day'});
        await api.update('plan-1', {'name': 'New'});
        await api.remove('plan-1');
        await api.reorder(['b', 'a']);

        expect(h.requests.map((r) => '${r.request.method} ${r.path}'), [
          'GET /api/v1/plans/plan-1',
          'POST /api/v1/plans',
          'PATCH /api/v1/plans/plan-1',
          'DELETE /api/v1/plans/plan-1',
          'POST /api/v1/plans/reorder',
        ]);
        expect(h.requests[2].body, {'name': 'New'});
        expect(h.requests[4].body, {
          'orderedIds': ['b', 'a'],
        });
      },
    );

    test('a missing plan is an ApiException not_found', () async {
      final h = await Harness.create(
        (request) async => jsonResponse({
          'error': {'code': 'not_found', 'message': 'Plan not found: nope'},
        }, 404),
        useBearer: false,
      );

      await expectLater(
        PlansApi(h.api).get('nope'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'not_found')),
      );
    });
  });

  group('VideosApi', () {
    final videoJson = {
      'id': 'v1',
      'youtubeId': 'dQw4w9WgXcQ',
      'title': 'Warm up',
      'url': 'https://youtu.be/dQw4w9WgXcQ',
      'createdAt': '2026-12-01T08:00:00.000Z',
    };

    test('list, create, update and remove', () async {
      final h = await Harness.create((request) async {
        if (request.method == 'DELETE') return jsonResponse({'id': 'v1'});
        if (request.method == 'GET') {
          return jsonResponse({
            'videos': [videoJson],
          });
        }
        return jsonResponse({
          'video': videoJson,
        }, request.method == 'POST' ? 201 : 200);
      }, useBearer: false);
      final api = VideosApi(h.api);

      final videos = await api.list();
      final created = await api.create(
        url: 'https://youtu.be/x',
        title: 'Warm up',
      );
      await api.update('v1', title: 'Renamed');
      await api.remove('v1');

      expect(videos.single.youtubeId, 'dQw4w9WgXcQ');
      expect(videos.single.createdAt, DateTime.utc(2026, 12, 1, 8));
      expect(created.title, 'Warm up');
      expect(h.requests[1].body, {
        'url': 'https://youtu.be/x',
        'title': 'Warm up',
      });
      expect(h.requests[2].body, {'title': 'Renamed'});
      expect(h.requests[3].path, '/api/v1/videos/v1');
    });
  });

  group('ApiTokensApi', () {
    test('list parses nullable lastUsedAt', () async {
      final h = await Harness.create(
        (request) async => jsonResponse({
          'tokens': [
            {
              'id': 't1',
              'name': 'Claude Code',
              'lastUsedAt': null,
              'createdAt': '2026-12-01T08:00:00.000Z',
            },
            {
              'id': 't2',
              'name': 'Other',
              'lastUsedAt': '2026-12-02T08:00:00.000Z',
              'createdAt': '2026-12-01T09:00:00.000Z',
            },
          ],
        }),
        useBearer: false,
      );

      final tokens = await ApiTokensApi(h.api).list();

      expect(tokens.first.lastUsedAt, isNull);
      expect(tokens.last.lastUsedAt, DateTime.utc(2026, 12, 2, 8));
    });

    test(
      'create returns the plaintext token and revoke deletes by id',
      () async {
        final h = await Harness.create((request) async {
          if (request.method == 'DELETE') return jsonResponse({'id': 't1'});
          return jsonResponse({'id': 't1', 'token': 'tap_secret'}, 201);
        }, useBearer: false);
        final api = ApiTokensApi(h.api);

        final created = await api.create('Claude Code');
        await api.revoke('t1');

        expect(created.id, 't1');
        expect(created.token, 'tap_secret');
        expect(h.requests.first.body, {'name': 'Claude Code'});
        expect(h.requests.last.path, '/api/v1/api-tokens/t1');
      },
    );
  });

  group('ChatApi', () {
    test('listSessions parses summaries with and without a title', () async {
      final h = await Harness.create(
        (request) async => jsonResponse({
          'sessions': [
            {
              'id': 's1',
              'modelId': 'gpt-4o-mini',
              'updatedAt': '2026-12-05T10:00:00.000Z',
              'title': 'Hello',
            },
            {
              'id': 's2',
              'modelId': 'gpt-5.2',
              'updatedAt': '2026-12-04T10:00:00.000Z',
              'title': null,
            },
          ],
        }),
        useBearer: false,
      );

      final sessions = await ChatApi(h.api).listSessions();

      expect(sessions.first.title, 'Hello');
      expect(sessions.last.title, isNull);
      expect(sessions.first.updatedAt, DateTime.utc(2026, 12, 5, 10));
      expect(h.requests.single.path, '/api/chat/sessions');
    });

    test('getMessages returns raw maps and encodes the session id', () async {
      final h = await Harness.create(
        (request) async => jsonResponse({
          'messages': [
            {
              'id': 'm1',
              'role': 'user',
              'content': 'Hi',
              'parts': [
                {'type': 'text', 'content': 'Hi'},
              ],
            },
          ],
        }),
        useBearer: false,
      );

      final messages = await ChatApi(h.api).getMessages('a b&c');

      expect(messages.single['role'], 'user');
      expect(
        h.requests.single.request.url.queryParameters['sessionId'],
        'a b&c',
      );
    });

    test('deleteSession and listModels', () async {
      final h = await Harness.create((request) async {
        if (request.method == 'DELETE') return jsonResponse({'ok': true});
        return jsonResponse({
          'models': [
            {'id': 'gpt-4o-mini', 'label': 'GPT-4o mini', 'provider': 'openai'},
            {
              'id': 'claude-haiku-4-5',
              'label': 'Claude Haiku 4.5',
              'provider': 'anthropic',
            },
          ],
          'defaultModel': 'gpt-4o-mini',
        });
      }, useBearer: false);
      final api = ChatApi(h.api);

      await api.deleteSession('s1');
      final models = await api.listModels();

      expect(h.requests.first.path, '/api/chat/sessions/s1');
      expect(models.defaultModel, 'gpt-4o-mini');
      expect(models.models.map((m) => m.provider), ['openai', 'anthropic']);
    });
  });
}
