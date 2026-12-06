import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'widgets/adaptive_scaffold.dart';

class _PlaceholderScreen extends StatelessWidget {
  const _PlaceholderScreen(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Center(child: Text(title));
}

GoRouter buildRouter() {
  return GoRouter(
    initialLocation: '/',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AdaptiveScaffold(
          currentIndex: shell.currentIndex,
          onSelected: (index) => shell.goBranch(
            index,
            initialLocation: index == shell.currentIndex,
          ),
          body: shell,
        ),
        branches: [
          for (final d in appDestinations)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: d.path,
                  builder: (context, state) => _PlaceholderScreen(d.label),
                ),
              ],
            ),
        ],
      ),
    ],
  );
}
