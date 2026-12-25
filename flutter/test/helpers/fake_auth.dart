import 'package:apex/data/app_services.dart';
import 'package:apex/data/auth_service.dart';
import 'package:apex/domain/user.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:apex/data/local_store.dart';

import '../data/support.dart';

class FakeAuth extends ChangeNotifier implements AuthService {
  FakeAuth([this._status = AuthStatus.unknown]);

  AuthStatus _status;
  int logouts = 0;
  Future<void> Function(String email, String password)? onLogin;
  Future<void> Function(String email, String password)? onRegister;

  @override
  AuthStatus get status => _status;

  set status(AuthStatus value) {
    _status = value;
    notifyListeners();
  }

  @override
  PublicUser? get user => null;

  @override
  String? get accessToken => null;

  @override
  DateTime? get accessTokenExpiresAt => null;

  @override
  Future<void> bootstrap() async {}

  @override
  Future<void> login(String email, String password) async {
    await onLogin?.call(email, password);
    status = AuthStatus.signedIn;
  }

  @override
  Future<void> register(String email, String password) async {
    await onRegister?.call(email, password);
    status = AuthStatus.signedIn;
  }

  @override
  Future<void> refresh() async {}

  @override
  Future<void> logout() async {
    logouts++;
    status = AuthStatus.signedOut;
  }

  @override
  Future<void> deleteAccount(String password) async {
    status = AuthStatus.signedOut;
  }

  @override
  void handleAuthExpired() {}

  @override
  Map<String, String> mediaHeaders() => const {};
}

/// Real services over a mock server, signed in through a stored refresh token.
Future<AppServices> signedInServices(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final services = await AppServices.create(
    client: MockClient((request) async => jsonResponse(tokenSession())),
    tokenStore: FakeTokenStore('refresh-1'),
    localStore: LocalStore(prefs),
    baseUri: baseUri,
    useBearer: true,
  );
  await tester.runAsync(services.auth.bootstrap);
  expect(services.auth.status, AuthStatus.signedIn);
  return services;
}
