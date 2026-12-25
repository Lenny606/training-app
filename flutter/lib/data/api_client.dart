import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/env.dart';
import 'api_exception.dart';
import 'connectivity_state.dart';

/// What [ApiClient] needs from the auth layer. Kept as an interface so the
/// client does not depend on [AuthService], which itself uses the client.
abstract interface class TokenProvider {
  /// Current access token, `null` before sign-in and in cookie mode.
  String? get accessToken;

  /// Obtains a new access token. Must be single-flight and must throw
  /// [AuthExpiredException] when the session cannot be renewed.
  Future<void> refresh();

  /// Called when the server keeps rejecting the credentials.
  void handleAuthExpired();
}

/// Resolves the provider on first use, which breaks the construction cycle
/// between [ApiClient] and the service that owns the tokens.
class LazyTokenProvider implements TokenProvider {
  LazyTokenProvider(this._resolve);

  final TokenProvider Function() _resolve;

  @override
  String? get accessToken => _resolve().accessToken;

  @override
  Future<void> refresh() => _resolve().refresh();

  @override
  void handleAuthExpired() => _resolve().handleAuthExpired();
}

class ApiClient {
  ApiClient({
    Uri? baseUri,
    required this._client,
    required this._tokens,
    ConnectivityState? connectivity,
    bool? useBearer,
    this.jsonTimeout = const Duration(seconds: 15),
    this.uploadTimeout = const Duration(seconds: 60),
  }) : baseUri = baseUri ?? apiBaseUri(),
       usesBearer = useBearer ?? !kIsWeb,
       _connectivity = connectivity ?? ConnectivityState();

  final Uri baseUri;

  /// Token transport (Android) versus cookie transport (web).
  final bool usesBearer;
  final Duration jsonTimeout;
  final Duration uploadTimeout;

  final http.Client _client;
  final TokenProvider _tokens;
  final ConnectivityState _connectivity;

  ConnectivityState get connectivity => _connectivity;

  /// `path` may carry a query string. Always absolute (`/api/...`), the base
  /// URI is expected to be an origin.
  Uri uriFor(String path) => baseUri.resolve(path);

  Future<Map<String, dynamic>> getJson(
    String path, {
    bool authenticated = true,
  }) => _json('GET', path, null, authenticated, jsonTimeout);

  /// [timeout] replaces the default for slow endpoints (AI image generation).
  Future<Map<String, dynamic>> postJson(
    String path, {
    Object? body,
    bool authenticated = true,
    Duration? timeout,
  }) => _json(
    'POST',
    path,
    body ?? const <String, dynamic>{},
    authenticated,
    timeout ?? jsonTimeout,
  );

  Future<Map<String, dynamic>> patchJson(
    String path,
    Object body, {
    bool authenticated = true,
  }) => _json('PATCH', path, body, authenticated, jsonTimeout);

  Future<Map<String, dynamic>> delete(
    String path, {
    bool authenticated = true,
  }) => _json('DELETE', path, null, authenticated, jsonTimeout);

  /// For SSE and multipart. `build` is called again for the retry after a
  /// token refresh, because a sent request cannot be reused. [timeout] only
  /// covers the arrival of the response headers.
  Future<http.StreamedResponse> send(
    http.BaseRequest Function() build, {
    Duration? timeout,
    bool authenticated = true,
  }) => _dispatch(build, authenticated, timeout ?? uploadTimeout);

  /// Like [send] but reads the reply as a JSON object (multipart uploads).
  /// [timeout] covers both the response headers and the body.
  Future<Map<String, dynamic>> sendJson(
    http.BaseRequest Function() build, {
    Duration? timeout,
    bool authenticated = true,
  }) {
    final limit = timeout ?? uploadTimeout;
    return _readJson(() => _dispatch(build, authenticated, limit), limit, null);
  }

  Future<Map<String, dynamic>> _json(
    String method,
    String path,
    Object? body,
    bool authenticated,
    Duration timeout,
  ) {
    http.BaseRequest build() {
      final request = http.Request(method, uriFor(path));
      request.headers['accept'] = 'application/json';
      if (body != null) {
        request.headers['content-type'] = 'application/json; charset=utf-8';
        request.body = jsonEncode(body);
      }
      return request;
    }

    return _readJson(
      () => _dispatch(build, authenticated, timeout),
      timeout,
      '$method ${uriFor(path).path}',
    );
  }

  Future<Map<String, dynamic>> _readJson(
    Future<http.StreamedResponse> Function() dispatch,
    Duration timeout,
    String? logLabel,
  ) async {
    final streamed = await dispatch();
    final http.Response response;
    try {
      response = await http.Response.fromStream(streamed).timeout(timeout);
    } on Exception catch (error) {
      throw _asNetworkException(error);
    }
    if (kDebugMode && logLabel != null) {
      debugPrint('$logLabel -> ${response.statusCode}');
    }

    final decoded = _decode(response);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (decoded is Map<String, dynamic>) return decoded;
      throw ApiException(
        statusCode: response.statusCode,
        code: 'invalid_response',
        message: 'The server sent an unexpected response.',
      );
    }
    throw ApiException.fromResponse(response.statusCode, decoded);
  }

  Object? _decode(http.Response response) {
    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    try {
      return jsonDecode(text);
    } on FormatException {
      return text;
    }
  }

  Future<http.StreamedResponse> _dispatch(
    http.BaseRequest Function() build,
    bool authenticated,
    Duration headersTimeout,
  ) async {
    var retried = false;
    while (true) {
      final request = build();
      final sentToken = _attachAuth(request, authenticated);
      final response = await _sendOnce(request, headersTimeout);
      if (response.statusCode != 401 || !authenticated) return response;

      final canRefresh =
          usesBearer &&
          !retried &&
          sentToken != null &&
          _isTokenRejection(response);
      await response.stream.drain<void>();
      if (!canRefresh) {
        _tokens.handleAuthExpired();
        throw const AuthExpiredException();
      }

      // Another request may have refreshed already; refreshing again would
      // rotate the token twice and trip reuse detection on the server.
      if (_tokens.accessToken == sentToken) await _tokens.refresh();
      retried = true;
    }
  }

  String? _attachAuth(http.BaseRequest request, bool authenticated) {
    if (!authenticated || !usesBearer) return null;
    final token = _tokens.accessToken;
    if (token == null) return null;
    request.headers['Authorization'] = 'Bearer $token';
    return token;
  }

  // Routes outside `/api/v1` answer 401 with plain text and no
  // `WWW-Authenticate`, so a missing header counts as a rejected token too.
  bool _isTokenRejection(http.StreamedResponse response) {
    final challenge = response.headers['www-authenticate'];
    return challenge == null || challenge.contains('invalid_token');
  }

  Future<http.StreamedResponse> _sendOnce(
    http.BaseRequest request,
    Duration timeout,
  ) async {
    try {
      final response = await _client.send(request).timeout(timeout);
      _connectivity.markOnline();
      return response;
    } on Exception catch (error) {
      throw _asNetworkException(error);
    }
  }

  Exception _asNetworkException(Exception error) {
    if (error is TimeoutException ||
        error is SocketException ||
        error is http.ClientException) {
      _connectivity.markOffline();
      return const NetworkException();
    }
    return error;
  }
}
