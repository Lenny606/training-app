import 'dart:convert';

import 'package:apex/app.dart';
import 'package:apex/data/app_services.dart';
import 'package:apex/data/auth_service.dart';
import 'package:apex/data/local_store.dart';
import 'package:apex/features/auth/login_screen.dart';
import 'package:apex/features/settings/settings_screen.dart';
import 'package:apex/theme.dart';
import 'package:apex/widgets/services_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/support.dart';
import '../../helpers/responsive.dart';

Map<String, dynamic> _token(String id, String name, {String? lastUsedAt}) => {
  'id': id,
  'name': name,
  'lastUsedAt': lastUsedAt,
  'createdAt': '2026-11-20T09:30:00.000Z',
};

class _Server {
  _Server(List<Map<String, dynamic>> tokens) : tokens = [...tokens];

  final List<Map<String, dynamic>> tokens;
  final requests = <http.Request>[];
  bool failList = false;
  bool rejectDelete = false;

  Future<http.Response> handle(http.Request request) async {
    requests.add(request);
    final path = request.url.path;
    if (path == '/api/v1/auth/delete-account') {
      return rejectDelete
          ? jsonResponse({
              'error': {
                'code': 'unauthorized',
                'message': 'Invalid email or password.',
              },
            }, 401)
          : jsonResponse({'ok': true});
    }
    if (path.startsWith('/api/v1/auth')) {
      return jsonResponse(tokenSession());
    }
    if (path == '/api/v1/api-tokens' && request.method == 'GET') {
      if (failList) {
        return jsonResponse({
          'error': {'message': 'Boom'},
        }, 500);
      }
      return jsonResponse({'tokens': tokens});
    }
    if (path == '/api/v1/api-tokens' && request.method == 'POST') {
      final name = (jsonDecode(request.body) as Map)['name'] as String;
      tokens.add(_token('new', name));
      return jsonResponse({'id': 'new', 'token': 'tap_secret'}, 201);
    }
    if (request.method == 'DELETE') {
      tokens.removeWhere((t) => path.endsWith('/${t['id']}'));
      return jsonResponse({'id': path.split('/').last});
    }
    return jsonResponse({}, 404);
  }

  List<http.Request> where(String method) =>
      requests.where((r) => r.method == method).toList();
}

Future<AppServices> _services(WidgetTester tester, _Server server) async {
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
  return services;
}

Widget _app(AppServices services) => ServicesScope(
  services: services,
  child: ListenableBuilder(
    listenable: services.theme,
    builder: (context, _) => MaterialApp(
      theme: lightTheme(),
      darkTheme: darkTheme(),
      themeMode: services.theme.mode,
      home: const Scaffold(body: SettingsScreen(origin: 'https://apex.test')),
    ),
  ),
);

void main() {
  testWidgets('shows the empty state, the default name and the account', (
    tester,
  ) async {
    final services = await _services(tester, _Server([]));
    await tester.pumpWidget(_app(services));
    await tester.pumpAndSettle();

    expect(find.text('No active tokens.'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Claude Code'), findsOneWidget);
    expect(find.text('a@b.cz'), findsOneWidget);
    expect(find.textContaining('Copy now'), findsNothing);
  });

  testWidgets('lists tokens with created and last used', (tester) async {
    final server = _Server([
      _token('t1', 'Laptop', lastUsedAt: '2026-12-01T18:05:00.000Z'),
      _token('t2', 'CI'),
    ]);
    final services = await _services(tester, server);
    await tester.pumpWidget(_app(services));
    await tester.pumpAndSettle();

    expect(find.text('Laptop'), findsOneWidget);
    expect(find.text('CI'), findsOneWidget);
    expect(
      find.textContaining('last used never', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.textContaining('last used 12/', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('created 11/'), findsNWidgets(2));
  });

  testWidgets('shows an error with a retry when loading fails', (tester) async {
    final server = _Server([_token('t1', 'Laptop')])..failList = true;
    final services = await _services(tester, server);
    await tester.pumpWidget(_app(services));
    await tester.pumpAndSettle();

    expect(find.text('Boom'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);

    server.failList = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Laptop'), findsOneWidget);
  });

  testWidgets('creating a token shows the one-time command and copies it', (
    tester,
  ) async {
    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final server = _Server([]);
    final services = await _services(tester, server);
    await tester.pumpWidget(_app(services));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), '  Work laptop ');
    await tester.tap(find.text('Create token'));
    await tester.pumpAndSettle();

    final post = server.where('POST').last;
    expect(jsonDecode(post.body), {'name': 'Work laptop'});
    const command =
        'claude mcp add --transport http training https://apex.test/api/mcp '
        '--header "Authorization: Bearer tap_secret"';
    expect(find.text('Copy now — shown only once.'), findsOneWidget);
    expect(find.text(command), findsOneWidget);
    expect(find.text('Work laptop'), findsWidgets);

    await tester.tap(find.text('Copy'));
    await tester.pump();
    expect(clipboard, command);
    expect(find.text('Copied'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('Copied'), findsNothing);
  });

  testWidgets('rejects an empty name without calling the API', (tester) async {
    final server = _Server([]);
    final services = await _services(tester, server);
    await tester.pumpWidget(_app(services));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), '   ');
    await tester.tap(find.text('Create token'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a name for the token.'), findsOneWidget);
    expect(
      server.where('POST').where((r) => r.url.path.endsWith('api-tokens')),
      isEmpty,
    );
  });

  testWidgets('shows the server message when creating fails', (tester) async {
    final server = _Server([]);
    final services = await _services(tester, server);
    final failing = MockClient((request) async {
      if (request.method == 'POST' && request.url.path.contains('api-tokens')) {
        return jsonResponse({
          'error': {'code': 'validation', 'message': 'Name is too long'},
        }, 400);
      }
      return server.handle(request);
    });
    final scoped = await AppServices.create(
      client: failing,
      tokenStore: FakeTokenStore('refresh-1'),
      localStore: services.localStore,
      baseUri: baseUri,
      useBearer: true,
    );
    await tester.runAsync(scoped.auth.bootstrap);
    await tester.pumpWidget(_app(scoped));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create token'));
    await tester.pumpAndSettle();

    expect(find.text('Name is too long'), findsOneWidget);
    expect(find.textContaining('Copy now'), findsNothing);
  });

  testWidgets('revoke asks first and calls the API only after confirming', (
    tester,
  ) async {
    final server = _Server([_token('t1', 'Laptop')]);
    final services = await _services(tester, server);
    await tester.pumpWidget(_app(services));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Revoke token Laptop'));
    await tester.pumpAndSettle();
    expect(find.text('Revoke “Laptop”?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(server.where('DELETE'), isEmpty);
    expect(find.text('Laptop'), findsOneWidget);

    await tester.tap(find.byTooltip('Revoke token Laptop'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Revoke'));
    await tester.pumpAndSettle();

    expect(server.where('DELETE').single.url.path, '/api/v1/api-tokens/t1');
    expect(find.text('Laptop'), findsNothing);
    expect(find.text('No active tokens.'), findsOneWidget);
  });

  testWidgets('switching the theme stores the value', (tester) async {
    final services = await _services(tester, _Server([]));
    await tester.pumpWidget(_app(services));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(services.localStore.theme, 'dark');
    expect(services.theme.mode, ThemeMode.dark);
    expect(
      Theme.of(tester.element(find.byType(SettingsScreen))).brightness,
      Brightness.dark,
    );

    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(services.localStore.theme, 'light');

    await tester.tap(find.text('Auto'));
    await tester.pumpAndSettle();
    expect(services.localStore.theme, 'auto');
    expect(services.theme.mode, ThemeMode.system);
  });

  testWidgets('sign out ends the session', (tester) async {
    final server = _Server([]);
    final services = await _services(tester, server);
    await tester.pumpWidget(_app(services));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();

    expect(services.auth.status, AuthStatus.signedOut);
    expect(
      server.requests.any((r) => r.url.path == '/api/v1/auth/logout'),
      isTrue,
    );
  });

  group('delete account', () {
    Future<void> openAndSubmit(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Delete account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'secret-pass',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
    }

    testWidgets('sends the password, signs out and closes', (tester) async {
      final server = _Server([]);
      final services = await _services(tester, server);
      await tester.pumpWidget(_app(services));
      await tester.pumpAndSettle();

      await openAndSubmit(tester);

      final request = server.requests.singleWhere(
        (r) => r.url.path == '/api/v1/auth/delete-account',
      );
      expect(jsonDecode(request.body), {
        'email': 'a@b.cz',
        'password': 'secret-pass',
      });
      expect(services.auth.status, AuthStatus.signedOut);
      expect(find.text('Delete account?'), findsNothing);
    });

    testWidgets('lands on the login screen in the real app', (tester) async {
      final services = await _services(tester, _Server([]));
      await tester.pumpWidget(ApexApp(services: services));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();

      await openAndSubmit(tester);

      expect(tester.takeException(), isNull);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Delete account?'), findsNothing);
    });

    testWidgets('a wrong password keeps the session', (tester) async {
      final server = _Server([])..rejectDelete = true;
      final services = await _services(tester, server);
      await tester.pumpWidget(_app(services));
      await tester.pumpAndSettle();

      await openAndSubmit(tester);

      expect(find.text('Invalid email or password.'), findsOneWidget);
      expect(services.auth.status, AuthStatus.signedIn);
    });
  });

  for (final width in [360.0, 600.0, 840.0, 1280.0]) {
    testWidgets('renders at $width dp with text scale 1.3', (tester) async {
      final server = _Server([
        _token('t1', 'A rather long token name that has to be shortened'),
        _token('t2', 'CI', lastUsedAt: '2026-12-01T18:05:00.000Z'),
      ]);
      final services = await _services(tester, server);
      await pumpAtWidth(tester, _app(services), width, textScale: 1.3);
      await tester.enterText(find.byType(TextFormField), 'Laptop');
      await tester.tap(find.text('Create token'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Copy now'), findsOneWidget);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Sign out'), findsOneWidget);
    });
  }
}
