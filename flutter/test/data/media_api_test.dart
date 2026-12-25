import 'dart:convert';
import 'dart:typed_data';

import 'package:apex/data/api_exception.dart';
import 'package:apex/data/media_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart' show XFile;

import 'support.dart';

const _mediaJson = {
  'id': 'media-9',
  'fileName': 'file-9.webp',
  'originalName': 'a.jpg',
  'mimeType': 'image/webp',
  'fileSize': 321,
};

XFile _file(String name, {String? mime, int size = 4}) => XFile.fromData(
  Uint8List.fromList(List.filled(size, 65)),
  name: name,
  path: '/tmp/$name',
  mimeType: mime,
);

Future<(MediaApi, List<Recorded>)> _api(
  Future<http.Response> Function(http.Request) handler,
) async {
  final h = await Harness.create(handler, storedRefreshToken: 'r');
  return (MediaApi(h.api), h.requests);
}

void main() {
  group('upload', () {
    test('sends a multipart request with the file field', () async {
      final (api, requests) = await _api(
        (request) async => jsonResponse(_mediaJson),
      );

      final media = await api.upload(_file('a.jpg', mime: 'image/jpeg'));

      expect(media.id, 'media-9');
      final sent = requests.single.request;
      expect(sent.method, 'POST');
      expect(sent.url.path, '/api/upload');
      expect(sent.headers['content-type'], startsWith('multipart/form-data'));
      expect(sent.body, contains('name="file"'));
      expect(sent.body, contains('filename="a.jpg"'));
      expect(sent.body.toLowerCase(), contains('content-type: image/jpeg'));
    });

    test('derives the content type from the extension', () async {
      final (api, requests) = await _api(
        (request) async => jsonResponse(_mediaJson),
      );
      await api.upload(_file('clip.MOV'));
      expect(
        requests.single.request.body.toLowerCase(),
        contains('content-type: video/quicktime'),
      );
    });

    test('rejects a file that is not an image or video before sending', () async {
      final (api, requests) = await _api(
        (request) async => jsonResponse(_mediaJson),
      );
      await expectLater(
        api.upload(_file('notes.txt', mime: 'text/plain')),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'File "notes.txt" is not supported. Please upload an image or a video.',
          ),
        ),
      );
      expect(requests, isEmpty);
    });

    test('rejects a file over 50 MB before sending', () async {
      final (api, requests) = await _api(
        (request) async => jsonResponse(_mediaJson),
      );
      final big = _file(
        'big.mp4',
        mime: 'video/mp4',
        size: 50 * 1024 * 1024 + 1,
      );
      await expectLater(
        api.upload(big),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'File "big.mp4" is too large. Max size is 50MB.',
          ),
        ),
      );
      expect(requests, isEmpty);
    });

    test('surfaces a plain-text server error', () async {
      final (api, _) = await _api(
        (request) async => http.Response('Invalid form data.', 400),
      );
      await expectLater(
        api.upload(_file('a.jpg', mime: 'image/jpeg')),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Invalid form data.',
          ),
        ),
      );
    });
  });

  group('generateImage', () {
    test('posts the name and description', () async {
      final (api, requests) = await _api(
        (request) async => jsonResponse(_mediaJson),
      );
      final media = await api.generateImage(
        name: 'Squat',
        description: 'Keep a flat back',
      );
      expect(media.fileName, 'file-9.webp');
      expect(requests.single.path, '/api/generate-image');
      expect(requests.single.body, {
        'name': 'Squat',
        'description': 'Keep a flat back',
      });
    });

    test('omits an empty description', () async {
      final (api, requests) = await _api(
        (request) async => jsonResponse(_mediaJson),
      );
      await api.generateImage(name: 'Squat', description: '');
      expect(jsonDecode(requests.single.request.body), {'name': 'Squat'});
    });

    test('surfaces the server message', () async {
      final (api, _) = await _api(
        (request) async => http.Response(
          'AI generation is not configured on the server.',
          500,
        ),
      );
      await expectLater(
        api.generateImage(name: 'Squat'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'AI generation is not configured on the server.',
          ),
        ),
      );
    });
  });
}
