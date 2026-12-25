import 'package:apex/domain/plan.dart';
import 'package:apex/features/workout/workout_controller.dart';
import 'package:apex/features/workout/workout_screen.dart';
import 'package:apex/theme.dart';
import 'package:apex/widgets/auth_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/responsive.dart';
import 'workout_fakes.dart';

final _reports = <String>[];

final _access = MediaAccess(
  report: (media, reason, details) async => _reports.add('${media.id} $reason'),
  baseUri: Uri.parse('http://api.test'),
  headers: () => const {'Authorization': 'Bearer token-1'},
  videoBuilder: (context, url, headers, interactive) =>
      Text('video ${interactive ? 'player' : 'preview'}'),
);

Media _media(String id, String name, String mime) => Media(
  id: id,
  fileName: '$id.bin',
  originalName: name,
  mimeType: mime,
  fileSize: 10,
);

Widget _app(WorkoutController controller, {Widget? above}) => MaterialApp(
  theme: lightTheme(),
  home: Scaffold(
    body: Column(
      children: [
        ?above,
        Expanded(
          child: WorkoutScreen(controller: controller, access: _access),
        ),
      ],
    ),
  ),
);

Future<Harness> _pumpScreen(
  WidgetTester tester, {
  List<TrainingPlan>? plans,
  double? width,
  double textScale = 1.0,
  Widget? above,
}) async {
  final h = await Harness.create(plans: plans);
  addTearDown(h.controller.dispose);
  await h.controller.load();
  if (width == null) {
    await tester.pumpWidget(_app(h.controller, above: above));
    await tester.pumpAndSettle();
  } else {
    await pumpAtWidth(
      tester,
      _app(h.controller, above: above),
      width,
      textScale: textScale,
    );
  }
  return h;
}

void main() {
  testWidgets('play and pause swap the icon and the label', (tester) async {
    await _pumpScreen(tester);

    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    expect(find.byTooltip('Start Session'), findsOneWidget);

    await tester.tap(find.byTooltip('Start Session'));
    await tester.pump();
    expect(find.byIcon(Icons.pause), findsOneWidget);
    expect(find.byTooltip('Pause Session'), findsOneWidget);

    await tester.tap(find.byTooltip('Pause Session'));
    await tester.pump();
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
  });

  testWidgets('shows the current step, time and next activity', (tester) async {
    await _pumpScreen(
      tester,
      plans: [
        plan('p1', [
          activity('a', duration: 90, sets: 3, reps: '8-10', weight: '80 kg'),
          activity('b', duration: 30, type: ActivityType.rest),
        ]),
      ],
    );

    expect(find.text('01:30'), findsOneWidget);
    expect(find.text('Step 1 of 2'), findsOneWidget);
    expect(find.text('Activity a'), findsOneWidget);
    expect(find.text('3 Sets'), findsOneWidget);
    expect(find.text('8-10 Reps'), findsOneWidget);
    expect(find.text('80 kg'), findsOneWidget);
    expect(find.text('NEXT UP'), findsOneWidget);
    expect(find.text('Activity b'), findsOneWidget);
    expect(find.text('00:30'), findsOneWidget);
    expect(find.text('WORK'), findsOneWidget);
  });

  testWidgets('skip buttons respect the first and last step', (tester) async {
    await _pumpScreen(tester);

    IconButton button(String tooltip) => tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, switch (tooltip) {
        'Previous Activity' => Icons.skip_previous,
        _ => Icons.skip_next,
      }),
    );

    expect(button('Previous Activity').onPressed, isNull);
    expect(button('Next Activity').onPressed, isNotNull);

    await tester.tap(find.byTooltip('Next Activity'));
    await tester.pump();
    expect(find.text('Step 2 of 3'), findsOneWidget);
    expect(button('Previous Activity').onPressed, isNotNull);
  });

  testWidgets('a plan without activities shows the empty state', (
    tester,
  ) async {
    await _pumpScreen(tester, plans: [plan('empty', const [])]);

    expect(find.text('No activities yet'), findsOneWidget);
    expect(find.text('Go to Plan Builder'), findsOneWidget);
    expect(find.byTooltip('Start Session'), findsNothing);
  });

  testWidgets('no plans at all shows the empty state', (tester) async {
    await _pumpScreen(tester, plans: const []);

    expect(find.text('No activities yet'), findsOneWidget);
    expect(find.byTooltip('Configure Plans'), findsNothing);
  });

  testWidgets('finishing the last step shows Session complete', (tester) async {
    final h = await _pumpScreen(
      tester,
      plans: [
        plan('p1', [activity('a'), activity('b')], name: 'Morning'),
      ],
    );

    await tester.tap(find.byTooltip('Start Session'));
    await tester.pump();
    h.clock.now = 3000;
    h.controller.tickNow();
    await tester.pump();
    expect(find.text('Session complete'), findsNothing);
    h.clock.now = 6000;
    h.controller.tickNow();
    await tester.pumpAndSettle();

    expect(find.text('Session complete'), findsOneWidget);
    expect(find.text('Nice work finishing Morning.'), findsOneWidget);
    expect(find.text('DONE'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('NEXT UP'), findsNothing);
    final next = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.skip_next),
    );
    expect(next.onPressed, isNull);
  });

  testWidgets('the space bar toggles play and pause', (tester) async {
    await _pumpScreen(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(find.byIcon(Icons.pause), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
  });

  testWidgets('the space bar types into a text field instead', (tester) async {
    final field = TextEditingController();
    addTearDown(field.dispose);
    await _pumpScreen(tester, above: TextField(controller: field));

    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();

    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    expect(find.byIcon(Icons.pause), findsNothing);
  });

  testWidgets('tapping the empty background gives Space back to the timer', (
    tester,
  ) async {
    final field = TextEditingController();
    addTearDown(field.dispose);
    await _pumpScreen(tester, above: TextField(controller: field));
    await tester.tap(find.byType(TextField));
    await tester.pump();

    await tester.tapAt(const Offset(5, 500));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();

    expect(find.byIcon(Icons.pause), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
  });

  testWidgets('the sound button flips its label', (tester) async {
    final h = await _pumpScreen(tester);

    expect(find.byTooltip('Mute Beeps'), findsOneWidget);
    await tester.tap(find.byTooltip('Mute Beeps'));
    await tester.pump();

    expect(find.byTooltip('Enable Beeps'), findsOneWidget);
    expect(h.controller.soundEnabled, isFalse);
  });

  testWidgets('every control is at least 48 dp', (tester) async {
    await _pumpScreen(tester);

    for (final tooltip in [
      'Stop / Reset Workout',
      'Previous Activity',
      'Start Session',
      'Next Activity',
      'Mute Beeps',
      'Configure Plans',
    ]) {
      final size = tester.getSize(find.byTooltip(tooltip));
      expect(size.width, greaterThanOrEqualTo(48), reason: tooltip);
      expect(size.height, greaterThanOrEqualTo(48), reason: tooltip);
    }
  });

  testWidgets('the plan dropdown switches plans and resets the timer', (
    tester,
  ) async {
    final h = await _pumpScreen(
      tester,
      plans: [
        plan('p1', [activity('a')], name: 'First'),
        plan('p2', [activity('x', duration: 45)], name: 'Second'),
      ],
    );
    await tester.tap(find.byTooltip('Start Session'));
    await tester.pump();

    await tester.ensureVisible(find.byKey(const ValueKey('plan-select')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('plan-select')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Second').last);
    await tester.pumpAndSettle();

    expect(h.controller.selectedPlanId, 'p2');
    expect(find.text('00:45'), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
  });

  group('media', () {
    final media = [
      _media('m1', 'bench.jpg', 'image/jpeg'),
      _media('m2', 'clip.mp4', 'video/mp4'),
    ];

    testWidgets('thumbnails are labelled and use the bearer header', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        plans: [
          plan('p1', [activity('a', media: media)]),
        ],
      );

      expect(find.bySemanticsLabel('View image bench.jpg'), findsOneWidget);
      expect(find.bySemanticsLabel('Preview video clip.mp4'), findsOneWidget);
      expect(find.text('video preview'), findsOneWidget);

      final image = tester.widget<Image>(find.byType(Image));
      final provider = image.image as NetworkImage;
      expect(provider.url, 'http://api.test/uploads/m1.bin');
      expect(provider.headers, {'Authorization': 'Bearer token-1'});
    });

    testWidgets('the lightbox steps through media and closes', (tester) async {
      await _pumpScreen(
        tester,
        plans: [
          plan('p1', [activity('a', media: media)]),
        ],
      );

      await tester.tap(find.bySemanticsLabel('View image bench.jpg'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Close lightbox'), findsOneWidget);
      expect(find.text('bench.jpg'), findsOneWidget);

      await tester.tap(find.byTooltip('Next media'));
      await tester.pumpAndSettle();
      expect(find.text('clip.mp4'), findsOneWidget);
      expect(find.text('video player'), findsOneWidget);

      await tester.tap(find.byTooltip('Next media'));
      await tester.pumpAndSettle();
      expect(find.text('bench.jpg'), findsOneWidget);

      await tester.tap(find.byTooltip('Previous media'));
      await tester.pumpAndSettle();
      expect(find.text('clip.mp4'), findsOneWidget);

      await tester.tap(find.byTooltip('Close lightbox'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Close lightbox'), findsNothing);
    });

    testWidgets('only an AI image can be reported from the lightbox', (
      tester,
    ) async {
      _reports.clear();
      await _pumpScreen(
        tester,
        plans: [
          plan('p1', [
            activity(
              'a',
              media: [
                media.first,
                _media('m3', 'Squat (AI Generated).webp', 'image/webp'),
              ],
            ),
          ]),
        ],
        width: 360,
      );

      await tester.tap(find.bySemanticsLabel('View image bench.jpg'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Report AI image'), findsNothing);

      await tester.tap(find.byTooltip('Next media'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Report AI image'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Something else'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send report'));
      await tester.pumpAndSettle();
      expect(_reports, ['m3 other']);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Close lightbox'), findsOneWidget);
    });

    testWidgets('a single item has no previous or next buttons', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        plans: [
          plan('p1', [
            activity('a', media: [media.first]),
          ]),
        ],
      );

      await tester.tap(find.bySemanticsLabel('View image bench.jpg'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Next media'), findsNothing);
      expect(find.byTooltip('Previous media'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Close lightbox'), findsNothing);
    });
  });

  group('responsive smoke', () {
    final richPlan = plan(
      'p1',
      [
        activity(
          'a',
          duration: 600,
          sets: 3,
          reps: '8-10',
          weight: '80 kg',
          media: [
            _media('m1', 'a-rather-long-picture-name.jpg', 'image/jpeg'),
            _media('m2', 'clip.mp4', 'video/mp4'),
            _media('m3', 'third.png', 'image/png'),
            _media('m4', 'fourth.png', 'image/png'),
          ],
        ),
        activity(
          'b',
          duration: 30,
          type: ActivityType.learning,
          description: 'Read the instructions carefully before you continue.',
        ),
        activity('c', duration: 45, type: ActivityType.rest),
      ],
      name: 'A very long plan name that has to be truncated somewhere',
      description: 'A long description of the plan that wraps over lines.',
    );

    for (final width in [360.0, 600.0, 840.0, 1280.0]) {
      for (final scale in [1.0, 1.3]) {
        testWidgets('renders at $width dp, text scale $scale', (tester) async {
          final h = await _pumpScreen(
            tester,
            plans: [richPlan],
            width: width,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);

          h.controller.playPause();
          h.controller.skipForward();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          h.controller.skipForward();
          h.controller.skipForward();
          await tester.pumpAndSettle();
          expect(find.text('Session complete'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('empty state renders at 360 dp, text scale 1.3', (
      tester,
    ) async {
      await _pumpScreen(
        tester,
        plans: [plan('empty', const [])],
        width: 360,
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
