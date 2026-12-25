import 'dart:convert';

import 'package:apex/data/content_signals.dart';
import 'package:apex/data/plans_api.dart';
import 'package:apex/domain/admin_rules.dart';
import 'package:apex/state/admin_plans_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../data/support.dart';

class _Server {
  _Server() {
    for (final id in ['p1', 'p2', 'p3']) {
      plans.add(_plan(id));
    }
  }

  final plans = <Map<String, dynamic>>[];
  final requests = <http.Request>[];
  bool failReorder = false;
  bool failCreate = false;
  int created = 0;

  static Map<String, dynamic> _plan(String id) => {
    ...planJson(id: id),
    'name': 'Plan $id',
  };

  Future<http.Response> handle(http.Request request) async {
    requests.add(request);
    final path = request.url.path;
    if (path == '/api/v1/plans' && request.method == 'GET') {
      return jsonResponse({'plans': plans});
    }
    if (path == '/api/v1/plans' && request.method == 'POST') {
      if (failCreate) {
        return jsonResponse({
          'error': {'code': 'validation', 'message': 'Nope'},
        }, 400);
      }
      final plan = {
        ...(jsonDecode(request.body) as Map<String, dynamic>),
        'id': 'new${++created}',
      };
      plans.add(plan);
      return jsonResponse({'plan': plan}, 201);
    }
    if (path == '/api/v1/plans/reorder') {
      if (failReorder) return jsonResponse({}, 500);
      final ids = ((jsonDecode(request.body) as Map)['orderedIds'] as List)
          .cast<String>();
      plans.sort(
        (a, b) => ids.indexOf(a['id']).compareTo(ids.indexOf(b['id'])),
      );
      return jsonResponse({'ok': true});
    }
    final id = path.split('/').last;
    if (request.method == 'DELETE') {
      plans.removeWhere((p) => p['id'] == id);
      return jsonResponse({'id': id});
    }
    if (request.method == 'PATCH') {
      final patch = jsonDecode(request.body) as Map<String, dynamic>;
      final index = plans.indexWhere((p) => p['id'] == id);
      plans[index] = {...plans[index], ...patch};
      return jsonResponse({'plan': plans[index]});
    }
    return jsonResponse({}, 404);
  }
}

Future<(AdminPlansController, _Server, ContentSignals)> _create() async {
  final server = _Server();
  final h = await Harness.create(server.handle, storedRefreshToken: 'r');
  final signals = ContentSignals();
  final controller = AdminPlansController(
    api: PlansApi(h.api),
    signals: signals,
  );
  addTearDown(controller.dispose);
  return (controller, server, signals);
}

void main() {
  test('loads the plans and selects nothing', () async {
    final (controller, _, _) = await _create();
    await controller.load();
    expect(controller.status, AdminLoadStatus.ready);
    expect(controller.plans.map((p) => p.id), ['p1', 'p2', 'p3']);
    expect(controller.selectedId, isNull);
    expect(controller.editor, isNull);
  });

  test('select opens an editor on a copy of the plan', () async {
    final (controller, _, _) = await _create();
    await controller.load();
    controller.select('p2');
    expect(controller.selectedId, 'p2');
    expect(controller.editor?.draft.name, 'Plan p2');

    controller.select('missing');
    expect(controller.selectedId, isNull);
    expect(controller.editor, isNull);
  });

  test('a failed load is an error that can be retried', () async {
    var fail = true;
    final h = await Harness.create((request) async {
      if (fail) return jsonResponse({}, 500);
      return jsonResponse({'plans': <Object>[]});
    }, storedRefreshToken: 'r');
    final controller = AdminPlansController(
      api: PlansApi(h.api),
      signals: ContentSignals(),
    );
    addTearDown(controller.dispose);

    await controller.load();
    expect(controller.status, AdminLoadStatus.error);
    fail = false;
    await controller.load();
    expect(controller.status, AdminLoadStatus.ready);
  });

  test('create posts the default plan, selects it and signals', () async {
    final (controller, server, signals) = await _create();
    await controller.load();

    final id = await controller.create();

    expect(id, 'new1');
    expect(controller.selectedId, 'new1');
    expect(controller.plans.map((p) => p.id), ['p1', 'p2', 'p3', 'new1']);
    final body =
        jsonDecode(server.requests.firstWhere((r) => r.method == 'POST').body)
            as Map<String, dynamic>;
    expect(body['name'], defaultNewPlan()['name']);
    expect(signals.plans.value, greaterThan(0));
  });

  test('a failed create reports it and changes nothing', () async {
    final (controller, server, signals) = await _create();
    await controller.load();
    server.failCreate = true;

    expect(await controller.create(), isNull);
    expect(controller.actionError, 'Nope');
    expect(controller.plans, hasLength(3));
    expect(signals.plans.value, 0);
  });

  test('deleting the selected plan selects the first remaining one', () async {
    final (controller, _, signals) = await _create();
    await controller.load();
    controller.select('p2');

    expect(await controller.delete('p2'), isTrue);

    expect(controller.plans.map((p) => p.id), ['p1', 'p3']);
    expect(controller.selectedId, 'p1');
    expect(signals.plans.value, greaterThan(0));
  });

  test('deleting another plan keeps the selection and its draft', () async {
    final (controller, _, _) = await _create();
    await controller.load();
    controller.select('p1');
    controller.editor!.updateMeta(name: 'Edited');

    await controller.delete('p3');

    expect(controller.selectedId, 'p1');
    expect(controller.editor!.draft.name, 'Edited');
  });

  group('reorder', () {
    test('is optimistic and persists the new order', () async {
      final (controller, server, signals) = await _create();
      await controller.load();

      final pending = controller.reorder(0, 2);
      expect(controller.plans.map((p) => p.id), ['p2', 'p3', 'p1']);
      await pending;

      final call = server.requests.firstWhere(
        (r) => r.url.path == '/api/v1/plans/reorder',
      );
      expect(jsonDecode(call.body), {
        'orderedIds': ['p2', 'p3', 'p1'],
      });
      expect(signals.plans.value, 1);
    });

    test('reloads the list when the write fails', () async {
      final (controller, server, _) = await _create();
      await controller.load();
      server.failReorder = true;

      await controller.reorder(0, 2);

      expect(controller.plans.map((p) => p.id), ['p1', 'p2', 'p3']);
      expect(controller.actionError, isNotNull);
    });

    test('does not touch the draft of the open plan', () async {
      final (controller, _, _) = await _create();
      await controller.load();
      controller.select('p1');
      controller.editor!.updateMeta(name: 'Edited');

      await controller.reorder(0, 1);

      expect(controller.editor!.draft.name, 'Edited');
      expect(controller.selectedId, 'p1');
    });

    test('ignores out of range indexes', () async {
      final (controller, server, _) = await _create();
      await controller.load();
      await controller.reorder(0, 5);
      await controller.reorder(-1, 1);
      expect(
        server.requests.where((r) => r.url.path.endsWith('/reorder')),
        isEmpty,
      );
    });
  });

  test('saving updates the list entry and signals', () async {
    final (controller, _, signals) = await _create();
    await controller.load();
    controller.select('p1');
    controller.editor!.updateMeta(name: 'Saved name');

    expect(await controller.editor!.save(), isTrue);

    expect(controller.plans.first.name, 'Saved name');
    expect(controller.hasUnsavedChanges, isFalse);
    expect(signals.plans.value, 1);
  });

  test('a silent reload keeps the draft of the open plan', () async {
    final (controller, server, _) = await _create();
    await controller.load();
    controller.select('p1');
    controller.editor!.updateMeta(name: 'Edited');
    server.plans[0] = {...server.plans[0], 'description': 'Changed elsewhere'};

    await controller.load(silent: true);

    expect(controller.editor!.draft.name, 'Edited');
    expect(controller.editor!.original.description, 'Changed elsewhere');
    expect(controller.status, AdminLoadStatus.ready);
  });

  test('reset forgets the plans, the selection and the draft', () async {
    final (controller, _, _) = await _create();
    await controller.load();
    controller.select('p1');

    controller.reset();

    expect(controller.status, AdminLoadStatus.idle);
    expect(controller.plans, isEmpty);
    expect(controller.selectedId, isNull);
    expect(controller.editor, isNull);
  });
}
