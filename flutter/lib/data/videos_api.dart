import '../domain/video.dart';
import 'api_client.dart';

class VideosApi {
  const VideosApi(this._api);

  final ApiClient _api;

  Future<List<Video>> list() async {
    final json = await _api.getJson('/api/v1/videos');
    return (json['videos'] as List<dynamic>)
        .map((v) => Video.fromJson(v as Map<String, dynamic>))
        .toList();
  }

  Future<Video> create({required String url, required String title}) async {
    final json = await _api.postJson(
      '/api/v1/videos',
      body: {'url': url, 'title': title},
    );
    return Video.fromJson(json['video'] as Map<String, dynamic>);
  }

  Future<Video> update(String videoId, {String? url, String? title}) async {
    final json = await _api.patchJson(
      '/api/v1/videos/${Uri.encodeComponent(videoId)}',
      {'url': ?url, 'title': ?title},
    );
    return Video.fromJson(json['video'] as Map<String, dynamic>);
  }

  Future<void> remove(String videoId) async {
    await _api.delete('/api/v1/videos/${Uri.encodeComponent(videoId)}');
  }
}
