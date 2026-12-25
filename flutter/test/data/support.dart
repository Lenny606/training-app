import 'dart:convert';

import 'package:apex/data/api_client.dart';
import 'package:apex/data/auth_service.dart';
import 'package:apex/data/local_store.dart';
import 'package:apex/data/token_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final baseUri = Uri.parse('http://api.test');

http.Response jsonResponse(
  Object body, [
  int status = 200,
  Map<String, String> headers = const {},
]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8', ...headers},
);

const invalidTokenHeader = {'www-authenticate': 'Bearer error="invalid_token"'};

const userJson = {'id': 'user-1', 'email': 'a@b.cz', 'role': 'user'};

Map<String, dynamic> tokenSession({
  String access = 'access-1',
  String refresh = 'refresh-1',
}) => {
  'user': userJson,
  'accessToken': access,
  'accessTokenExpiresAt': '2026-12-06T10:15:00.000Z',
  'refreshToken': refresh,
  'refreshTokenExpiresAt': '2027-01-06T10:00:00.000Z',
};

Map<String, dynamic> planJson({String id = 'plan-1'}) => {
  'id': id,
  'name': 'Push day',
  'description': 'Chest and triceps',
  'daysPerWeek': 3,
  'activities': [
    {
      'id': 'act-1',
      'name': 'Bench press',
      'duration': 120,
      'type': 'exercise',
      'sets': 3,
      'reps': '8-10',
      'weight': '80 kg',
      'media': [
        {
          'id': 'media-1',
          'fileName': 'file-1.webp',
          'originalName': 'x.jpg',
          'mimeType': 'image/webp',
          'fileSize': 12345,
        },
      ],
    },
    {'id': 'act-2', 'name': 'Rest', 'duration': 60, 'type': 'rest'},
  ],
};

class FakeTokenStore implements TokenStore {
  FakeTokenStore([this.token]);

  String? token;
  int clears = 0;

  @override
  Future<String?> readRefreshToken() async => token;

  @override
  Future<void> writeRefreshToken(String value) async => token = value;

  @override
  Future<void> clear() async {
    clears++;
    token = null;
  }
}

class Recorded {
  Recorded(this.request);

  final http.Request request;

  String get path => request.url.path;

  Map<String, dynamic> get body =>
      jsonDecode(request.body) as Map<String, dynamic>;
}

/// An [ApiClient] and [AuthService] wired to a [MockClient] that records
/// every request.
class Harness {
  Harness._(this.api, this.auth, this.tokenStore, this.local, this.requests);

  final ApiClient api;
  final AuthService auth;
  final FakeTokenStore tokenStore;
  final LocalStore local;
  final List<Recorded> requests;

  int count(String path) => requests.where((r) => r.path == path).length;

  static Future<Harness> create(
    Future<http.Response> Function(http.Request request) handler, {
    bool useBearer = true,
    String? storedRefreshToken,
    Map<String, Object> prefs = const {},
    Duration timeout = const Duration(seconds: 15),
  }) async {
    SharedPreferences.setMockInitialValues(prefs);
    final requests = <Recorded>[];
    final client = MockClient((request) {
      requests.add(Recorded(request));
      return handler(request);
    });
    final tokenStore = FakeTokenStore(storedRefreshToken);
    final local = LocalStore(await SharedPreferences.getInstance());
    late final AuthService auth;
    final api = ApiClient(
      baseUri: baseUri,
      client: client,
      tokens: LazyTokenProvider(() => auth),
      useBearer: useBearer,
      jsonTimeout: timeout,
    );
    auth = AuthService(api: api, tokenStore: tokenStore, localStore: local);
    return Harness._(api, auth, tokenStore, local, requests);
  }
}
