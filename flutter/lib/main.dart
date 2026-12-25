import 'dart:async';

import 'package:flutter/material.dart';

import 'app.dart';
import 'data/app_services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final services = await AppServices.create();
  // Not awaited: the splash state covers the wait and an offline start must not block runApp.
  unawaited(services.auth.bootstrap());
  runApp(ApexApp(services: services));
}
