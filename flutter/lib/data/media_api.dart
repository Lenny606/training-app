import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import '../domain/media_rules.dart';
import '../domain/plan.dart';
import 'api_client.dart';
import 'api_exception.dart';

/// Upload and AI generation. The files are linked to an activity only when the
/// plan is saved, so a failed or abandoned edit leaves orphaned uploads on the
/// server, as on the web.
class MediaApi {
  const MediaApi(this._api);

  final ApiClient _api;

  /// Throws [ApiException] with the web's wording when the file is not an
  /// image or video or is over 50 MB, before anything is sent.
  Future<Media> upload(XFile file) async {
    final name = file.name.isEmpty ? 'upload' : file.name;
    final mime = mimeTypeFor(reported: file.mimeType, fileName: name);
    final size = await file.length();
    final rejection = uploadRejection(
      fileName: name,
      mimeType: mime,
      size: size,
    );
    if (rejection != null) {
      throw ApiException(
        statusCode: 400,
        code: 'validation',
        message: rejection,
      );
    }

    http.BaseRequest build() {
      final request = http.MultipartRequest('POST', _api.uriFor('/api/upload'));
      request.files.add(
        http.MultipartFile(
          'file',
          file.openRead(),
          size,
          filename: name,
          contentType: MediaType.parse(mime!),
        ),
      );
      return request;
    }

    final json = await _api.sendJson(build);
    return Media.fromJson(json);
  }

  Future<Media> generateImage({
    required String name,
    String? description,
  }) async {
    final json = await _api.postJson(
      '/api/generate-image',
      body: {
        'name': name,
        if (description != null && description.isNotEmpty)
          'description': description,
      },
      timeout: const Duration(seconds: 60),
    );
    return Media.fromJson(json);
  }

  Future<void> report(Media media, String reason, String details) async {
    await _api.postJson(
      '/api/v1/reports',
      body: {
        'mediaId': media.id,
        'reason': reason,
        if (details.isNotEmpty) 'details': details,
      },
    );
  }
}
