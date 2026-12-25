import '../domain/api_token.dart';
import 'api_client.dart';

class CreatedApiToken {
  const CreatedApiToken({required this.id, required this.token});

  final String id;

  /// Plaintext, the server shows it only once.
  final String token;
}

class ApiTokensApi {
  const ApiTokensApi(this._api);

  final ApiClient _api;

  Future<List<ApiTokenSummary>> list() async {
    final json = await _api.getJson('/api/v1/api-tokens');
    return (json['tokens'] as List<dynamic>)
        .map((t) => ApiTokenSummary.fromJson(t as Map<String, dynamic>))
        .toList();
  }

  Future<CreatedApiToken> create(String name) async {
    final json = await _api.postJson(
      '/api/v1/api-tokens',
      body: {'name': name},
    );
    return CreatedApiToken(
      id: json['id'] as String,
      token: json['token'] as String,
    );
  }

  Future<void> revoke(String tokenId) async {
    await _api.delete('/api/v1/api-tokens/${Uri.encodeComponent(tokenId)}');
  }
}
