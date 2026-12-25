import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'data/app_services.dart';
import 'router.dart';
import 'theme.dart';
import 'widgets/services_scope.dart';

class ApexApp extends StatefulWidget {
  const ApexApp({super.key, required this.services});

  final AppServices services;

  @override
  State<ApexApp> createState() => _ApexAppState();
}

class _ApexAppState extends State<ApexApp> {
  late final GoRouter _router = buildRouter(widget.services.auth);

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ServicesScope(
      services: widget.services,
      child: ListenableBuilder(
        listenable: widget.services.theme,
        builder: (context, _) => MaterialApp.router(
          title: 'Apex',
          theme: lightTheme(),
          darkTheme: darkTheme(),
          themeMode: widget.services.theme.mode,
          routerConfig: _router,
        ),
      ),
    );
  }
}
