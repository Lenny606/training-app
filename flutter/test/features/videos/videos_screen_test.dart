import 'package:apex/data/api_exception.dart';
import 'package:apex/domain/video.dart';
import 'package:apex/features/videos/videos_screen.dart';
import 'package:apex/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/responsive.dart';

Video _video(int n, {String? title}) => Video(
  id: 'v$n',
  youtubeId: 'abcdefghi${n.toString().padLeft(2, '0')}',
  title: title ?? 'Video $n',
  url: 'https://youtu.be/abcdefghi${n.toString().padLeft(2, '0')}',
  createdAt: DateTime.utc(2026, 12, 1),
);

Widget _app({
  required Future<List<Video>> Function() load,
  List<String>? opened,
  List<String>? built,
  Key? key,
}) => MaterialApp(
  theme: lightTheme(),
  home: Scaffold(
    body: VideosScreen(
      key: key,
      loadVideos: load,
      openUrl: (id) async => opened?.add(id),
      playerBuilder: (context, id) {
        built?.add(id);
        return Text('player $id');
      },
      onOpenAdmin: () {},
    ),
  ),
);

Future<void> _scrollToEnd(WidgetTester tester) async {
  await tester.drag(find.byType(Scrollable).first, const Offset(0, -1000));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the empty state with a link to Administration', (
    tester,
  ) async {
    await tester.pumpWidget(_app(load: () async => []));
    await tester.pumpAndSettle();

    expect(find.text('Videos'), findsOneWidget);
    expect(find.textContaining('No videos yet'), findsOneWidget);
    expect(find.text('Open Administration'), findsOneWidget);
    expect(find.text('0 videos'), findsNothing);
  });

  testWidgets('shows a singular and a plural count', (tester) async {
    await tester.pumpWidget(_app(load: () async => [_video(1)]));
    await tester.pumpAndSettle();
    expect(find.text('1 video'), findsOneWidget);

    await tester.pumpWidget(
      _app(
        key: UniqueKey(),
        load: () async => [_video(1), _video(2), _video(3)],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('3 videos'), findsOneWidget);
  });

  testWidgets('shows an error with a retry that reloads', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      _app(
        load: () async {
          if (++calls == 1) throw const NetworkException('offline');
          return [_video(1)];
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not reach the server'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Video 1'), findsOneWidget);
  });

  testWidgets('creates the player only after Play, one at a time', (
    tester,
  ) async {
    final built = <String>[];
    await tester.pumpWidget(
      _app(load: () async => [_video(1), _video(2)], built: built),
    );
    await tester.pumpAndSettle();
    expect(built, isEmpty);

    await tester.tap(find.byKey(const ValueKey('play-v1')));
    await tester.pumpAndSettle();
    expect(find.text('player abcdefghi01'), findsOneWidget);

    await _scrollToEnd(tester);
    await tester.tap(find.byKey(const ValueKey('play-v2')));
    await tester.pumpAndSettle();
    expect(find.text('player abcdefghi01'), findsNothing);
    expect(find.text('player abcdefghi02'), findsOneWidget);
    expect(find.byKey(const ValueKey('play-v1')), findsOneWidget);
  });

  testWidgets('the YouTube link opens the watch page of that video', (
    tester,
  ) async {
    final opened = <String>[];
    await tester.pumpWidget(
      _app(load: () async => [_video(1), _video(2)], opened: opened),
    );
    await tester.pumpAndSettle();

    await _scrollToEnd(tester);
    await tester.tap(find.byKey(const ValueKey('open-v2')));
    await tester.pump();

    expect(opened, ['abcdefghi02']);
  });

  group('responsive', () {
    final longTitle = 'A very long video title that has to wrap ' * 4;
    for (final width in [360.0, 600.0, 840.0, 1280.0]) {
      for (final scale in [1.0, 1.3]) {
        testWidgets('renders at $width dp, text scale $scale', (tester) async {
          await pumpAtWidth(
            tester,
            _app(load: () async => [_video(1, title: longTitle), _video(2)]),
            width,
            textScale: scale,
          );

          expect(tester.takeException(), isNull);
          expect(find.text('2 videos'), findsOneWidget);
          final play = tester.getSize(find.byKey(const ValueKey('play-v2')));
          expect(play.shortestSide, greaterThanOrEqualTo(48));
          final link = tester.getSize(find.byKey(const ValueKey('open-v2')));
          expect(link.height, greaterThanOrEqualTo(48));
        });
      }
    }

    testWidgets('uses two columns only from 840 dp', (tester) async {
      Future<double> secondDx(double width) async {
        await pumpAtWidth(
          tester,
          _app(load: () async => [_video(1), _video(2)]),
          width,
        );
        return tester.getTopLeft(find.text('Video 2')).dx;
      }

      expect(await secondDx(840), greaterThan(420));
      expect(await secondDx(600), lessThan(100));
    });
  });
}
