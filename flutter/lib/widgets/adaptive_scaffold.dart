import 'package:flutter/material.dart';

import 'window_class.dart';

class AppDestination {
  const AppDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.path,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final String path;
}

const appDestinations = <AppDestination>[
  AppDestination(
    icon: Icons.timer_outlined,
    selectedIcon: Icons.timer,
    label: 'Workout',
    path: '/',
  ),
  AppDestination(
    icon: Icons.assignment_outlined,
    selectedIcon: Icons.assignment,
    label: 'Administration',
    path: '/admin',
  ),
  AppDestination(
    icon: Icons.videocam_outlined,
    selectedIcon: Icons.videocam,
    label: 'Videos',
    path: '/videos',
  ),
  AppDestination(
    icon: Icons.auto_awesome_outlined,
    selectedIcon: Icons.auto_awesome,
    label: 'Assistant',
    path: '/assistant',
  ),
  AppDestination(
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings,
    label: 'Settings',
    path: '/settings',
  ),
];

class AdaptiveScaffold extends StatelessWidget {
  const AdaptiveScaffold({
    super.key,
    required this.currentIndex,
    required this.onSelected,
    required this.body,
    this.onSignOut,
    this.destinations = appDestinations,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;
  final Widget body;

  /// Shown at the bottom of the rail; compact layouts sign out from Settings.
  final VoidCallback? onSignOut;
  final List<AppDestination> destinations;

  @override
  Widget build(BuildContext context) {
    final windowClass = windowClassOf(context);
    if (windowClass == WindowClass.compact) {
      return Scaffold(
        body: SafeArea(bottom: false, child: body),
        bottomNavigationBar: NavigationBar(
          selectedIndex: currentIndex,
          onDestinationSelected: onSelected,
          destinations: [
            for (final d in destinations)
              NavigationDestination(
                icon: Icon(d.icon),
                selectedIcon: Icon(d.selectedIcon),
                label: d.label,
              ),
          ],
        ),
      );
    }
    final extended = windowClass == WindowClass.expanded;
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            NavigationRail(
              extended: extended,
              selectedIndex: currentIndex,
              onDestinationSelected: onSelected,
              labelType: extended ? null : NavigationRailLabelType.none,
              trailing: onSignOut == null
                  ? null
                  : Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: extended
                              ? TextButton.icon(
                                  onPressed: onSignOut,
                                  icon: const Icon(Icons.logout),
                                  label: const Text('Sign out'),
                                )
                              : IconButton(
                                  tooltip: 'Sign out',
                                  onPressed: onSignOut,
                                  icon: const Icon(Icons.logout),
                                ),
                        ),
                      ),
                    ),
              destinations: [
                for (final d in destinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: Text(d.label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}
