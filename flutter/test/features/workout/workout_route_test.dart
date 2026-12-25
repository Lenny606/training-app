import 'package:apex/app.dart';
import 'package:apex/data/app_services.dart';
import 'package:apex/data/auth_service.dart';
import 'package:apex/data/local_store.dart';
import 'package:apex/features/workout/workout_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/support.dart';

Future<AppServices> _services(
  WidgetTester tester,
  Future<http.Response> Function(http.Request) plans,
) async {
  SharedPreferences.setMockInitialValues({});
  final services = await AppServices.create(
    client: MockClient((request) async {
      if (request.url.path == '/api/v1/plans') return plans(request);
      return jsonResponse(tokenSession());
    }),
    tokenStore: FakeTokenStore('refresh-1'),
    localStore: LocalStore(await SharedPreferences.getInstance()),
    baseUri: baseUri,
    useBearer: true,
  );
  await tester.runAsync(services.auth.bootstrap);
  expect(services.auth.status, AuthStatus.signedIn);
  return services;
}

Map<String, dynamic> _plan(String id, String name) => {
  ...planJson(id: id),
  'name': name,
};

void main() {
  testWidgets('the workout route loads plans and honours ?plan=', (
    tester,
  ) async {
    final services = await _services(
      tester,
      (_) async => jsonResponse({
        'plans': [_plan('p1', 'Push day'), _plan('p2', 'Pull day')],
      }),
    );
    await tester.pumpWidget(ApexApp(services: services));
    await tester.pumpAndSettle();
    expect(find.text('Push day'), findsWidgets);

    GoRouter.of(tester.element(find.byType(WorkoutScreen))).go('/?plan=p2');
    await tester.pumpAndSettle();

    expect(find.text('Pull day'), findsWidgets);
    expect(find.text('Push day'), findsNothing);
  });

  testWidgets('a failed plan request offers a retry', (tester) async {
    var calls = 0;
    final services = await _services(tester, (_) async {
      calls++;
      if (calls == 1) {
        return jsonResponse({
          'error': {'code': 'internal'},
        }, 500);
      }
      return jsonResponse({
        'plans': [_plan('p1', 'Push day')],
      });
    });
    await tester.pumpWidget(ApexApp(services: services));
    await tester.pumpAndSettle();

    expect(find.text('Try again'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Try again'), findsNothing);
    expect(find.text('Push day'), findsWidgets);
  });
}
