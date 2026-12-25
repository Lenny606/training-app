import 'package:apex/data/app_services.dart';
import 'package:apex/features/admin/videos_admin_pane.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/responsive.dart';
import 'admin_harness.dart';

Finder _dialogButton(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

Future<(AdminServer, List<String>, AppServices)> _open(
  WidgetTester tester, {
  AdminServer? server,
  double width = 600,
}) async {
  final s = server ?? AdminServer();
  final opened = <String>[];
  final services = await adminServices(tester, s);
  await pumpAtWidth(tester, adminApp(services, opened: opened), width);
  await tester.tap(find.widgetWithText(Tab, 'Videos'));
  await tester.pumpAndSettle();
  return (s, opened, services);
}

Finder get _titleField => find.widgetWithText(TextField, 'Title').first;
Finder get _urlField => find.widgetWithText(TextField, 'YouTube URL').first;
Finder get _add => find.widgetWithText(FilledButton, 'Add');

void main() {
  testWidgets('lists the videos with their YouTube id', (tester) async {
    await _open(tester);
    expect(find.text('Mobility'), findsOneWidget);
    expect(find.text('abcdefghi01 ↗'), findsOneWidget);
    expect(
      find.text('YouTube links shown on the Videos page.'),
      findsOneWidget,
    );
  });

  testWidgets('shows an empty state', (tester) async {
    await _open(tester, server: AdminServer(videos: []));
    expect(find.text('No videos yet.'), findsOneWidget);
  });

  testWidgets('the link opens the video on YouTube', (tester) async {
    final (_, opened, _) = await _open(tester);
    await tester.tap(find.text('abcdefghi01 ↗'));
    expect(opened, ['abcdefghi01']);
  });

  testWidgets('Add stays disabled until there is a title', (tester) async {
    await _open(tester);
    expect(tester.widget<FilledButton>(_add).onPressed, isNull);
    await tester.enterText(_titleField, 'Stretching');
    await tester.pump();
    expect(tester.widget<FilledButton>(_add).onPressed, isNotNull);
  });

  testWidgets('a URL that is not YouTube is refused without a request', (
    tester,
  ) async {
    final (server, _, _) = await _open(tester);
    await tester.enterText(_titleField, 'Stretching');
    await tester.enterText(_urlField, 'https://vimeo.com/123');
    await tester.pump();
    await tester.tap(_add);
    await tester.pumpAndSettle();

    expect(find.text('Not a valid YouTube URL.'), findsOneWidget);
    expect(server.where('POST', '/api/v1/videos'), isEmpty);
  });

  testWidgets('adding posts the trimmed values and refreshes the list', (
    tester,
  ) async {
    final (server, _, _) = await _open(tester);
    await tester.enterText(_titleField, '  Stretching ');
    await tester.enterText(_urlField, ' https://youtu.be/dQw4w9WgXcQ ');
    await tester.pump();
    await tester.tap(_add);
    await tester.pumpAndSettle();

    expect(server.body(server.where('POST', '/api/v1/videos').single), {
      'title': 'Stretching',
      'url': 'https://youtu.be/dQw4w9WgXcQ',
    });
    expect(find.text('Stretching'), findsOneWidget);
    expect(tester.widget<TextField>(_urlField).controller!.text, isEmpty);
    expect(tester.widget<TextField>(_titleField).controller!.text, isEmpty);
  });

  testWidgets('every change tells the Videos screen to reload', (tester) async {
    final (_, _, services) = await _open(tester);
    final signal = services.content.videos;
    final start = signal.value;

    await tester.enterText(_titleField, 'Stretching');
    await tester.enterText(_urlField, 'https://youtu.be/dQw4w9WgXcQ');
    await tester.pump();
    await tester.tap(_add);
    await tester.pumpAndSettle();
    expect(signal.value, start + 1);

    await tester.tap(find.byTooltip('Delete video Stretching'));
    await tester.pumpAndSettle();
    await tester.tap(_dialogButton('Delete'));
    await tester.pumpAndSettle();
    expect(signal.value, start + 2);
  });

  testWidgets('a server rejection is shown under the form', (tester) async {
    final server = AdminServer()..videoError = 'Not a valid YouTube URL.';
    await _open(tester, server: server);
    await tester.enterText(_titleField, 'Stretching');
    await tester.enterText(_urlField, 'https://youtu.be/dQw4w9WgXcQ');
    await tester.pump();
    await tester.tap(_add);
    await tester.pumpAndSettle();
    expect(find.text('Not a valid YouTube URL.'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(Card), matching: find.text('Stretching')),
      findsNothing,
    );
  });

  testWidgets('editing saves the new title and URL', (tester) async {
    final (server, _, _) = await _open(tester);
    await tester.tap(find.byTooltip('Edit video Mobility'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(2), 'Mobility flow');
    await tester.enterText(fields.at(3), 'https://youtu.be/dQw4w9WgXcQ');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(server.body(server.where('PATCH').single), {
      'title': 'Mobility flow',
      'url': 'https://youtu.be/dQw4w9WgXcQ',
    });
    expect(find.text('Mobility flow'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Save'), findsNothing);
  });

  testWidgets('editing with a bad URL stays open with the message', (
    tester,
  ) async {
    final (server, _, _) = await _open(tester);
    await tester.tap(find.byTooltip('Edit video Mobility'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(3), 'nope');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(find.text(invalidYouTubeUrlMessage), findsOneWidget);
    expect(server.where('PATCH'), isEmpty);

    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Mobility'), findsOneWidget);
  });

  testWidgets('delete asks first', (tester) async {
    final (server, _, _) = await _open(tester);

    await tester.tap(find.byTooltip('Delete video Mobility'));
    await tester.pumpAndSettle();
    expect(find.text('Delete “Mobility”?'), findsOneWidget);
    await tester.tap(_dialogButton('Cancel'));
    await tester.pumpAndSettle();
    expect(server.where('DELETE'), isEmpty);

    await tester.tap(find.byTooltip('Delete video Mobility'));
    await tester.pumpAndSettle();
    await tester.tap(_dialogButton('Delete'));
    await tester.pumpAndSettle();
    expect(server.where('DELETE').single.url.path, '/api/v1/videos/1');
    expect(find.text('Mobility'), findsNothing);
    expect(find.text('No videos yet.'), findsOneWidget);
  });
}
