import 'package:apex/domain/media_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('mimeTypeFor', () {
    test('prefers the reported type', () {
      expect(
        mimeTypeFor(reported: 'image/png', fileName: 'a.jpg'),
        'image/png',
      );
    });

    test('falls back to the extension, case-insensitively', () {
      expect(mimeTypeFor(fileName: 'IMG_1.JPG'), 'image/jpeg');
      expect(
        mimeTypeFor(reported: '', fileName: 'clip.mov'),
        'video/quicktime',
      );
      expect(mimeTypeFor(fileName: 'a.b.webm'), 'video/webm');
    });

    test('is null for unknown or missing extensions', () {
      expect(mimeTypeFor(fileName: 'notes.txt'), isNull);
      expect(mimeTypeFor(fileName: 'noext'), isNull);
      expect(mimeTypeFor(fileName: 'trailing.'), isNull);
    });
  });

  group('uploadRejection', () {
    test('accepts images and videos up to 50 MB', () {
      expect(
        uploadRejection(fileName: 'a.png', mimeType: 'image/png', size: 10),
        isNull,
      );
      expect(
        uploadRejection(
          fileName: 'a.mp4',
          mimeType: 'video/mp4',
          size: maxUploadBytes,
        ),
        isNull,
      );
    });

    test('rejects other types with the web wording', () {
      expect(
        uploadRejection(
          fileName: 'a.pdf',
          mimeType: 'application/pdf',
          size: 1,
        ),
        'File "a.pdf" is not supported. Please upload an image or a video.',
      );
      expect(
        uploadRejection(fileName: 'a', mimeType: null, size: 1),
        contains('is not supported'),
      );
    });

    test('rejects files over 50 MB', () {
      expect(
        uploadRejection(
          fileName: 'big.mp4',
          mimeType: 'video/mp4',
          size: maxUploadBytes + 1,
        ),
        'File "big.mp4" is too large. Max size is 50MB.',
      );
    });
  });
}
