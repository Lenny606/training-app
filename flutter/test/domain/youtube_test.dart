import 'package:apex/domain/youtube.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const id = 'dQw4w9WgXcQ';

  group('parseYouTubeId', () {
    for (final input in [
      id,
      'https://www.youtube.com/watch?v=$id',
      'https://youtube.com/watch?feature=share&v=$id&t=42s',
      'https://m.youtube.com/watch?v=$id',
      'https://music.youtube.com/watch?v=$id',
      'https://youtu.be/$id?si=abc',
      'https://www.youtube.com/shorts/$id',
      'https://www.youtube.com/embed/$id',
      'https://www.youtube-nocookie.com/embed/$id',
      'https://www.youtube.com/live/$id',
      'youtube.com/watch?v=$id',
      '  https://youtu.be/$id  ',
    ]) {
      test('parses "$input"', () {
        expect(parseYouTubeId(input), id);
      });
    }

    for (final input in [
      '',
      'not a url',
      'https://vimeo.com/123456',
      'https://www.youtube.com/watch?v=short',
      'https://www.youtube.com/channel/UC123',
      'https://evil.com/watch?v=$id',
    ]) {
      test('rejects "$input"', () {
        expect(parseYouTubeId(input), isNull);
      });
    }

    test('supports the /v/ path and ids with dash and underscore', () {
      expect(
        parseYouTubeId('https://youtube.com/v/a-b_c-d_e-f'),
        'a-b_c-d_e-f',
      );
    });
  });

  test('youTubeWatchUrl and youTubeThumbnailUrl', () {
    expect(youTubeWatchUrl(id), 'https://www.youtube.com/watch?v=$id');
    expect(youTubeThumbnailUrl(id), 'https://i.ytimg.com/vi/$id/hqdefault.jpg');
  });
}
