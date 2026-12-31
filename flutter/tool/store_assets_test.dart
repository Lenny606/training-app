// Renders the Google Play graphics from the real app with demo data:
//   flutter test tool/store_assets_test.dart
//   find store/graphics -name "*.png" -exec magick mogrify -alpha off -strip {} +
// The second command drops the alpha channel, which Google Play rejects.
// Lives outside test/ so that a plain `flutter test` does not write files.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:apex/app.dart';
import 'package:apex/data/app_services.dart';
import 'package:apex/data/auth_service.dart';
import 'package:apex/data/local_store.dart';
import 'package:apex/domain/workout_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/data/support.dart';

const _out = 'store/graphics';

const _taglines = {
  'en-US': 'Plan your training.\nFollow the timer.',
  'cs-CZ': 'Naplánujte si trénink.\nČasovač vás povede.',
  'sk': 'Naplánujte si tréning.\nČasovač vás povedie.',
  'de-DE': 'Training planen.\nDem Timer folgen.',
  'pl-PL': 'Zaplanuj trening.\nTimer Cię poprowadzi.',
  'es-ES': 'Planifica tu entreno.\nSigue el temporizador.',
  'fr-FR': 'Planifiez vos séances.\nSuivez le minuteur.',
};

Map<String, dynamic> _exercise(
  String id,
  String name,
  int duration,
  int sets,
  String reps, [
  String? weight,
]) => {
  'id': id,
  'name': name,
  'duration': duration,
  'type': 'exercise',
  'sets': sets,
  'reps': reps,
  'weight': ?weight,
};

Map<String, dynamic> _rest(String id, int duration) => {
  'id': id,
  'name': 'Rest',
  'duration': duration,
  'type': 'rest',
};

final _plans = [
  {
    'id': 'p1',
    'name': 'Full Body Strength',
    'description': 'Compound lifts with controlled rest',
    'daysPerWeek': 3,
    'activities': [
      _exercise('a1', 'Goblet Squat', 90, 3, '10', '20 kg'),
      _rest('a2', 60),
      _exercise('a3', 'Dumbbell Bench Press', 90, 3, '8-10', '18 kg'),
      _rest('a4', 60),
      _exercise('a5', 'Bent-over Row', 90, 3, '10', '24 kg'),
      _rest('a6', 60),
      _exercise('a7', 'Plank', 45, 3, '1'),
    ],
  },
  {
    'id': 'p2',
    'name': 'Morning Mobility',
    'description': 'Ten easy minutes to start the day',
    'daysPerWeek': 5,
    'activities': [
      _exercise('b1', 'Cat-Cow', 60, 1, '12'),
      _exercise('b2', 'Hip Opener', 60, 2, '8'),
      {
        'id': 'b3',
        'name': 'Breathing technique',
        'duration': 120,
        'type': 'learning',
        'description': 'Breathe in for four counts, out for six.',
      },
    ],
  },
  {
    'id': 'p3',
    'name': 'Core & Conditioning',
    'description': 'Short intervals without equipment',
    'daysPerWeek': 2,
    'activities': [
      _exercise('c1', 'Mountain Climbers', 40, 4, '20'),
      _rest('c2', 20),
      _exercise('c3', 'Hollow Hold', 30, 3, '1'),
    ],
  },
];

Future<void> _loadFonts() async {
  final sdk = Platform.environment['FLUTTER_ROOT']!;
  final roboto = FontLoader('Roboto');
  for (final weight in ['Regular', 'Medium', 'Bold', 'Black']) {
    final bytes = File(
      '$sdk/bin/cache/artifacts/material_fonts/Roboto-$weight.ttf',
    ).readAsBytesSync();
    roboto.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await roboto.load();
  final icons = File(
    '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ).readAsBytesSync();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(Future.value(ByteData.sublistView(icons)))).load();
}

Future<void> _capture(WidgetTester tester, Finder finder, String path) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(finder);
  await tester.runAsync(() async {
    final image = await boundary.toImage(
      pixelRatio: tester.view.devicePixelRatio,
    );
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/$path')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
    image.dispose();
  });
}

class _Device {
  const _Device(this.name, this.size, this.ratio);

  final String name;
  final Size size;
  final double ratio;
}

const _devices = [
  _Device('phone', Size(1080, 1920), 2.625),
  _Device('tablet', Size(2560, 1440), 2),
];

typedef _Step = Future<void> Function(WidgetTester tester);

Future<void> _tapNav(WidgetTester tester, IconData icon) async {
  await tester.tap(find.byIcon(icon).first);
  await tester.pumpAndSettle();
}

final _shots = <({String name, String theme, int step, int left, _Step? open})>[
  (name: '1-timer', theme: 'light', step: 2, left: 52, open: null),
  (name: '2-timer-dark', theme: 'dark', step: 2, left: 52, open: null),
  (name: '3-rest', theme: 'light', step: 3, left: 38, open: null),
  (
    name: '4-plans',
    theme: 'light',
    step: 0,
    left: 90,
    open: (tester) => _tapNav(tester, Icons.assignment_outlined),
  ),
  (
    name: '5-plan-editor',
    theme: 'light',
    step: 0,
    left: 90,
    open: (tester) async {
      await _tapNav(tester, Icons.assignment_outlined);
      await tester.tap(find.text('Full Body Strength').last);
      await tester.pumpAndSettle();
    },
  ),
];

void main() {
  WidgetsApp.debugAllowBannerOverride = false;
  setUpAll(_loadFonts);

  for (final device in _devices) {
    for (final shot in _shots) {
      testWidgets('${device.name} ${shot.name}', (tester) async {
        debugDisableShadows = false;
        tester.view.physicalSize = device.size;
        tester.view.devicePixelRatio = device.ratio;
        addTearDown(tester.view.reset);
        // This is a widget test, only outside test/.
        // ignore: invalid_use_of_visible_for_testing_member
        SharedPreferences.setMockInitialValues({
          LocalStore.themeKey: shot.theme,
          LocalStore.workoutSessionKey: jsonEncode(
            PersistedSession(
              planId: 'p1',
              activityIndex: shot.step,
              isPlaying: false,
              isCompleted: false,
              endsAt: null,
              remaining: shot.left,
            ).toJson(),
          ),
        });
        final services = await AppServices.create(
          client: MockClient((request) async {
            final path = request.url.path;
            if (path == '/api/v1/plans') return jsonResponse({'plans': _plans});
            if (path.startsWith('/api/v1/plans/')) {
              return jsonResponse({
                'plan': _plans.firstWhere((p) => path.endsWith('/${p['id']}')),
              });
            }
            if (path == '/api/v1/videos') {
              return jsonResponse({'videos': <Object>[]});
            }
            return jsonResponse(tokenSession());
          }),
          tokenStore: FakeTokenStore('refresh-1'),
          localStore: LocalStore(await SharedPreferences.getInstance()),
          baseUri: baseUri,
          useBearer: true,
        );
        await tester.runAsync(services.auth.bootstrap);
        expect(services.auth.status, AuthStatus.signedIn);

        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: ApexApp(services: services),
          ),
        );
        await tester.pumpAndSettle();
        await shot.open?.call(tester);
        await _capture(
          tester,
          find.byKey(key),
          '${device.name}/${shot.name}.png',
        );
        debugDisableShadows = true;
      });
    }
  }

  for (final MapEntry(key: locale, value: tagline) in _taglines.entries) {
    testWidgets('feature graphic $locale', (tester) async {
      tester.view.physicalSize = const Size(1024, 500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final icon = MemoryImage(File('store/icon-512.png').readAsBytesSync());
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: _FeatureGraphic(icon: icon, tagline: tagline),
        ),
      );
      await tester.runAsync(
        () => precacheImage(icon, tester.element(find.byType(Image))),
      );
      await tester.pumpAndSettle();
      await _capture(tester, find.byKey(key), 'feature/$locale.png');
    });
  }
}

class _FeatureGraphic extends StatelessWidget {
  const _FeatureGraphic({required this.icon, required this.tagline});

  final ImageProvider icon;
  final String tagline;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: DefaultTextStyle(
      style: const TextStyle(fontFamily: 'Roboto', color: Color(0xFFF8FAFC)),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF111A33), Color(0xFF0B0F19), Color(0xFF04060C)],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 88),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(56),
                child: Image(image: icon, width: 260, height: 260),
              ),
              const SizedBox(width: 56),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Apex',
                      style: TextStyle(
                        fontSize: 104,
                        height: 1,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 20),
                    FittedBox(
                      child: Text(
                        tagline,
                        style: const TextStyle(
                          fontSize: 42,
                          height: 1.25,
                          color: Color(0xFF00F0FF),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
