import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'data/app_services.dart';
import 'router.dart';
import 'theme.dart';

class ApexApp extends StatefulWidget {
  const ApexApp({super.key, this.themeMode = ThemeMode.system, this.services});

  final ThemeMode themeMode;

  /// `null` in widget tests that do not touch the network.
  final AppServices? services;

  @override
  State<ApexApp> createState() => _ApexAppState();
}

class _ApexAppState extends State<ApexApp> {
  late final GoRouter _router = buildRouter();

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Apex',
      theme: lightTheme(),
      darkTheme: darkTheme(),
      themeMode: widget.themeMode,
      routerConfig: _router,
    );
  }
}
