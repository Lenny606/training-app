import 'dart:convert';
import 'dart:typed_data';

import 'package:apex/data/app_services.dart';
import 'package:apex/data/auth_service.dart';
import 'package:apex/data/local_store.dart';
import 'package:apex/features/admin/admin_screen.dart';
import 'package:apex/features/admin/media_picker.dart';
import 'package:apex/theme.dart';
import 'package:apex/widgets/auth_image.dart';
import 'package:apex/widgets/services_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/support.dart';

Map<String, dynamic> media(String id, {String mime = 'image/webp'}) => {
  'id': id,
  'fileName': '$id.webp',
  'originalName': '$id.jpg',
  'mimeType': mime,
  'fileSize': 100,
};

Map<String, dynamic> planWith(
  String id, {
  String? name,
  List<Map<String, dynamic>>? activities,
}) => {
  'id': id,
  'name': name ?? 'Plan $id',
  'description': 'About $id',
  'daysPerWeek': 3,
  'activities':
      activities ??
      [
        {
          'id': '$id-a1',
          'name': 'Squat $id',
          'duration': 120,
          'type': 'exercise',
          'sets': 3,
          'reps': '5',
          'weight': '100 kg',
        },
        {'id': '$id-a2', 'name': 'Rest $id', 'duration': 60, 'type': 'rest'},
      ],
};

Map<String, dynamic> videoJson(String id, String title) => {
  'id': id,
  'youtubeId': 'abcdefghi${id.padLeft(2, '0')}',
  'title': title,
  'url': 'https://youtu.be/abcdefghi${id.padLeft(2, '0')}',
  'createdAt': '2026-12-01T10:00:00.000Z',
};

class AdminServer {
  AdminServer({
    List<Map<String, dynamic>>? plans,
    List<Map<String, dynamic>>? videos,
  }) : plans = plans ?? [planWith('p1'), planWith('p2'), planWith('p3')],
       videos = videos ?? [videoJson('1', 'Mobility')];

  final List<Map<String, dynamic>> plans;
  final List<Map<String, dynamic>> videos;
  final requests = <http.Request>[];
  bool failPlansList = false;
  String? uploadError;
  String? videoError;
  String? reportError;
  int nextMedia = 1;

  Iterable<http.Request> where(String method, [String? path]) => requests.where(
    (r) => r.method == method && (path == null || r.url.path == path),
  );

  Map<String, dynamic> body(http.Request request) =>
      jsonDecode(request.body) as Map<String, dynamic>;

  Future<http.Response> handle(http.Request request) async {
    requests.add(request);
    final path = request.url.path;
    final method = request.method;
    if (path.startsWith('/api/v1/auth')) return jsonResponse(tokenSession());
    if (path == '/api/v1/plans' && method == 'GET') {
      if (failPlansList) {
        return jsonResponse({
          'error': {'code': 'internal', 'message': 'Boom'},
        }, 500);
      }
      return jsonResponse({'plans': plans});
    }
    if (path == '/api/v1/plans' && method == 'POST') {
      final plan = {...body(request), 'id': 'new${plans.length}'};
      plans.add(plan);
      return jsonResponse({'plan': plan}, 201);
    }
    if (path == '/api/v1/plans/reorder') {
      final ids = (body(request)['orderedIds'] as List).cast<String>();
      plans.sort(
        (a, b) => ids.indexOf(a['id']).compareTo(ids.indexOf(b['id'])),
      );
      return jsonResponse({'ok': true});
    }
    if (path.startsWith('/api/v1/plans/')) {
      final id = path.split('/').last;
      if (method == 'DELETE') {
        plans.removeWhere((p) => p['id'] == id);
        return jsonResponse({'id': id});
      }
      if (method == 'PATCH') {
        final index = plans.indexWhere((p) => p['id'] == id);
        plans[index] = {...plans[index], ...body(request)};
        return jsonResponse({'plan': plans[index]});
      }
    }
    if (path == '/api/v1/videos' && method == 'GET') {
      return jsonResponse({'videos': videos});
    }
    if (path == '/api/v1/videos' && method == 'POST') {
      if (videoError != null) {
        return jsonResponse({
          'error': {'code': 'validation', 'message': videoError},
        }, 400);
      }
      final b = body(request);
      final video = videoJson('${videos.length + 10}', b['title'] as String);
      videos.add(video);
      return jsonResponse({'video': video}, 201);
    }
    if (path.startsWith('/api/v1/videos/')) {
      final id = path.split('/').last;
      if (method == 'DELETE') {
        videos.removeWhere((v) => v['id'] == id);
        return jsonResponse({'id': id});
      }
      if (method == 'PATCH') {
        final index = videos.indexWhere((v) => v['id'] == id);
        videos[index] = {...videos[index], ...body(request)};
        return jsonResponse({'video': videos[index]});
      }
    }
    if (path == '/api/upload') {
      if (uploadError != null) return http.Response(uploadError!, 400);
      return jsonResponse(media('up${nextMedia++}'));
    }
    if (path == '/api/generate-image') {
      final id = 'ai${nextMedia++}';
      return jsonResponse({
        ...media(id),
        'originalName': 'Squat (AI Generated).webp',
      });
    }
    if (path == '/api/v1/reports') {
      if (reportError != null) {
        return jsonResponse({
          'error': {'code': 'rate_limited', 'message': reportError},
        }, 429);
      }
      return jsonResponse({'id': 'report-1'}, 201);
    }
    return jsonResponse({}, 404);
  }
}

class FakePicker implements MediaPicker {
  FakePicker({this.supportsCamera = true});

  @override
  bool supportsCamera;
  List<XFile> files = [];
  XFile? photo;
  XFile? video;

  @override
  Future<List<XFile>> pickFiles() async => files;

  @override
  Future<XFile?> takePhoto() async => photo;

  @override
  Future<XFile?> recordVideo() async => video;
}

XFile xfile(String name, {String? mime, int size = 8}) => XFile.fromData(
  Uint8List.fromList(List.filled(size, 66)),
  name: name,
  path: '/tmp/$name',
  mimeType: mime,
);

MediaAccess testAccess(AppServices services) => MediaAccess(
  report: services.media.report,
  baseUri: baseUri,
  headers: () => const {},
  videoBuilder: (context, url, headers, interactive) =>
      const ColoredBox(color: Colors.black, child: SizedBox.expand()),
);

Future<AppServices> adminServices(
  WidgetTester tester,
  AdminServer server,
) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final services = await AppServices.create(
    client: MockClient(server.handle),
    tokenStore: FakeTokenStore('refresh-1'),
    localStore: LocalStore(prefs),
    baseUri: baseUri,
    useBearer: true,
  );
  await tester.runAsync(services.auth.bootstrap);
  expect(services.auth.status, AuthStatus.signedIn);
  addTearDown(services.admin.dispose);
  return services;
}

/// `/admin` with the editor as a sub-route, the same shape as in the app.
Widget adminApp(
  AppServices services, {
  FakePicker? picker,
  List<String>? opened,
  String initialLocation = '/admin',
}) {
  final fake = picker ?? FakePicker();
  final router = GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/admin',
        builder: (context, state) => Scaffold(
          body: AdminScreen(
            mediaPicker: fake,
            mediaAccess: testAccess(services),
            showVideoThumbnails: false,
            openUrl: (id) async => opened?.add(id),
          ),
        ),
        routes: [
          GoRoute(
            path: 'plans/:planId',
            builder: (context, state) => Scaffold(
              body: PlanEditorScreen(
                planId: state.pathParameters['planId']!,
                mediaPicker: fake,
                mediaAccess: testAccess(services),
              ),
            ),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  return ServicesScope(
    services: services,
    child: MaterialApp.router(theme: lightTheme(), routerConfig: router),
  );
}
