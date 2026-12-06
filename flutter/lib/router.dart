import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'data/auth_service.dart';
import 'features/admin/admin_screen.dart';
import 'features/admin/plan_editor_pane.dart' show confirmDiscardChanges;
import 'features/auth/login_screen.dart';
import 'features/auth/register_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/videos/videos_screen.dart';
import 'features/workout/workout_screen.dart';
import 'widgets/adaptive_scaffold.dart';
import 'widgets/services_scope.dart';

const splashPath = '/splash';
const loginPath = '/login';
const registerPath = '/register';

bool _isAuthPath(String path) => path == loginPath || path == registerPath;

/// Accepts only in-app paths. `//host` and `/\host` are read by browsers as
/// absolute URLs, so they would turn `redirect` into an open redirect.
String? safeRedirectTarget(String? raw) {
  if (raw == null || !raw.startsWith('/') || raw.startsWith('//')) return null;
  if (raw.contains(r'\') || raw.codeUnits.any((c) => c < 0x20 || c == 0x7f)) {
    return null;
  }
  final uri = Uri.tryParse(raw);
  if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
  return raw;
}

/// Returns the location to redirect to, or `null` to stay on [location].
String? authRedirect({required AuthStatus status, required Uri location}) {
  final path = location.path;
  final isSplash = path == splashPath;
  final carried = safeRedirectTarget(
    location.queryParameters[isSplash ? 'from' : 'redirect'],
  );

  switch (status) {
    case AuthStatus.unknown:
      if (isSplash) return null;
      return Uri(
        path: splashPath,
        queryParameters: {'from': location.toString()},
      ).toString();
    case AuthStatus.signedOut:
      if (_isAuthPath(path)) return null;
      final target = isSplash ? carried : location.toString();
      if (target != null && _isAuthPath(Uri.parse(target).path)) return target;
      if (target == null || target == '/') return loginPath;
      return Uri(
        path: loginPath,
        queryParameters: {'redirect': target},
      ).toString();
    case AuthStatus.signedIn:
      if (!_isAuthPath(path) && !isSplash) return null;
      if (carried == null) return '/';
      final carriedPath = Uri.parse(carried).path;
      return _isAuthPath(carriedPath) || carriedPath == splashPath
          ? '/'
          : carried;
  }
}

String _withRedirect(String path, GoRouterState state) {
  final redirect = safeRedirectTarget(state.uri.queryParameters['redirect']);
  if (redirect == null) return path;
  return Uri(path: path, queryParameters: {'redirect': redirect}).toString();
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class _PlaceholderScreen extends StatelessWidget {
  const _PlaceholderScreen(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Center(child: Text(title));
  }
}

GoRouter buildRouter(AuthService auth) {
  return GoRouter(
    initialLocation: '/',
    refreshListenable: auth,
    redirect: (context, state) =>
        authRedirect(status: auth.status, location: state.uri),
    routes: [
      GoRoute(
        path: splashPath,
        builder: (context, state) => const _SplashScreen(),
      ),
      GoRoute(
        path: loginPath,
        builder: (context, state) => LoginScreen(
          auth: auth,
          onShowRegister: () => context.go(_withRedirect(registerPath, state)),
        ),
      ),
      GoRoute(
        path: registerPath,
        builder: (context, state) => RegisterScreen(
          auth: auth,
          onShowLogin: () => context.go(_withRedirect(loginPath, state)),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AdaptiveScaffold(
          currentIndex: shell.currentIndex,
          onSelected: (index) async {
            final admin = ServicesScope.maybeOf(context)?.admin;
            if (index != shell.currentIndex &&
                admin != null &&
                admin.hasUnsavedChanges) {
              if (!await confirmDiscardChanges(context)) return;
              admin.editor?.discard();
            }
            shell.goBranch(index, initialLocation: index == shell.currentIndex);
          },
          onSignOut: auth.logout,
          body: shell,
        ),
        branches: [
          for (final d in appDestinations)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: d.path,
                  builder: (context, state) => d.path == '/'
                      ? WorkoutScreen(
                          planParam: state.uri.queryParameters['plan'],
                        )
                      : d.path == '/videos'
                      ? const VideosScreen()
                      : d.path == '/admin'
                      ? const AdminScreen()
                      : d.path == '/settings'
                      ? SettingsScreen(onSignOut: auth.logout)
                      : _PlaceholderScreen(d.label),
                  routes: [
                    if (d.path == '/admin')
                      GoRoute(
                        path: 'plans/:planId',
                        builder: (context, state) => PlanEditorScreen(
                          planId: state.pathParameters['planId']!,
                        ),
                      ),
                  ],
                ),
              ],
            ),
        ],
      ),
    ],
  );
}
