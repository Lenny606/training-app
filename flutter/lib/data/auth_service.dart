import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/user.dart';
import 'api_client.dart';
import 'api_exception.dart';
import 'local_store.dart';
import 'token_store.dart';

enum AuthStatus { unknown, signedOut, signedIn }

class AuthService extends ChangeNotifier implements TokenProvider {
  AuthService({
    required this._api,
    required this._tokenStore,
    required this._localStore,
  });

  final ApiClient _api;
  final TokenStore _tokenStore;
  final LocalStore _localStore;

  AuthStatus _status = AuthStatus.unknown;
  PublicUser? _user;
  String? _accessToken;
  DateTime? _accessTokenExpiresAt;
  Future<void>? _refreshing;

  AuthStatus get status => _status;

  PublicUser? get user => _user;

  @override
  String? get accessToken => _accessToken;

  DateTime? get accessTokenExpiresAt => _accessTokenExpiresAt;

  bool get _bearer => _api.usesBearer;

  String get _transport => _bearer ? 'token' : 'cookie';

  /// Resolves the initial status. A failed attempt (offline, server error)
  /// ends as signed out but keeps the stored refresh token, so the next
  /// start can still restore the session.
  Future<void> bootstrap() async {
    try {
      if (_bearer) {
        if (await _tokenStore.readRefreshToken() == null) {
          _setStatus(AuthStatus.signedOut);
          return;
        }
        await refresh();
      } else {
        final json = await _api.getJson('/api/v1/me', authenticated: false);
        _user = PublicUser.fromJson(json['user'] as Map<String, dynamic>);
        _setStatus(AuthStatus.signedIn);
      }
    } on Exception {
      if (_status == AuthStatus.unknown) _setStatus(AuthStatus.signedOut);
    }
  }

  Future<void> login(String email, String password) =>
      _authenticate('/api/v1/auth/login', email: email, password: password);

  Future<void> register(String email, String password) =>
      _authenticate('/api/v1/auth/register', email: email, password: password);

  Future<void> _authenticate(
    String path, {
    required String email,
    required String password,
  }) async {
    final json = await _api.postJson(
      path,
      body: {'email': email, 'password': password, 'transport': _transport},
      authenticated: false,
    );
    await _applySession(json);
  }

  /// Single-flight: concurrent callers share one request, because the server
  /// rotates the refresh token and treats a second use of the old one as theft.
  @override
  Future<void> refresh() {
    return _refreshing ??= _refreshOnce().whenComplete(() {
      _refreshing = null;
    });
  }

  Future<void> _refreshOnce() async {
    final Map<String, dynamic> body;
    if (_bearer) {
      final stored = await _tokenStore.readRefreshToken();
      if (stored == null) {
        await _expire();
        throw const AuthExpiredException();
      }
      body = {'transport': 'token', 'refreshToken': stored};
    } else {
      body = {'transport': 'cookie'};
    }

    final Map<String, dynamic> json;
    try {
      json = await _api.postJson(
        '/api/v1/auth/refresh',
        body: body,
        authenticated: false,
      );
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        await _expire();
        throw const AuthExpiredException();
      }
      rethrow;
    }
    await _applySession(json);
  }

  Future<void> logout() async {
    try {
      if (_bearer) {
        final stored = await _tokenStore.readRefreshToken();
        if (stored != null) {
          await _api.postJson(
            '/api/v1/auth/logout',
            body: {'refreshToken': stored},
            authenticated: false,
          );
        }
      } else {
        await _api.postJson('/api/v1/auth/logout', authenticated: false);
      }
    } on Exception {
      // Signing out locally must work offline; the token expires on its own.
    }
    await _expire();
  }

  /// Needs the server, unlike [logout]: on any failure the account still
  /// exists, so the session is kept and the error is rethrown.
  Future<void> deleteAccount(String password) async {
    await _api.postJson(
      '/api/v1/auth/delete-account',
      body: {'email': _user!.email, 'password': password},
      authenticated: false,
    );
    await _expire();
  }

  @override
  void handleAuthExpired() => unawaited(_expire());

  /// Headers for requests that bypass [ApiClient], such as image widgets.
  Map<String, String> mediaHeaders() {
    final token = _accessToken;
    if (!_bearer || token == null) return const {};
    return {'Authorization': 'Bearer $token'};
  }

  Future<void> _applySession(Map<String, dynamic> json) async {
    final user = PublicUser.fromJson(json['user'] as Map<String, dynamic>);
    if (_bearer) {
      await _tokenStore.writeRefreshToken(json['refreshToken'] as String);
      _accessToken = json['accessToken'] as String;
      _accessTokenExpiresAt = DateTime.parse(
        json['accessTokenExpiresAt'] as String,
      );
    }
    _user = user;
    _setStatus(AuthStatus.signedIn);
  }

  Future<void> _expire() async {
    _user = null;
    _accessToken = null;
    _accessTokenExpiresAt = null;
    _setStatus(AuthStatus.signedOut);
    await _tokenStore.clear();
    await _localStore.clearUserData();
  }

  void _setStatus(AuthStatus status) {
    _status = status;
    notifyListeners();
  }
}
