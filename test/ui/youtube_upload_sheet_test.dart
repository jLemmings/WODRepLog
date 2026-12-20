import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wodreplog/ui/workout/youtube_upload_sheet.dart';

import '../support/test_app.dart';

void main() {
  /// Opens the sheet and returns a getter for what it returned.
  Future<YouTubeUploadChoice? Function()> openSheet(
    WidgetTester tester, {
    required bool hasOverlayVersion,
    String language = 'en',
    Size? size,
  }) async {
    YouTubeUploadChoice? choice;
    final app = await createTestApp(tester);
    await pumpScreen(
      tester,
      app,
      Launcher((context) async {
        choice = await showYouTubeUploadSheet(
          context,
          hasOverlayVersion: hasOverlayVersion,
        );
      }),
      locale: Locale(language),
    );
    if (size != null) {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
    }
    await tester.tap(find.text('launch'));
    await tester.pumpAndSettle();
    return () => choice;
  }

  testWidgets('offers both versions when there is an overlay', (tester) async {
    final choice = await openSheet(tester, hasOverlayVersion: true);
    expect(find.text('Upload to YouTube'), findsOneWidget);
    expect(find.textContaining('YouTube app'), findsOneWidget);

    await tester.tap(find.text('Without overlay'));
    await tester.pumpAndSettle();
    expect(choice(), YouTubeUploadChoice.withoutOverlay);
    expect(find.text('Upload to YouTube'), findsNothing);
  });

  testWidgets('with overlay returns that choice', (tester) async {
    final choice = await openSheet(tester, hasOverlayVersion: true);
    await tester.tap(find.text('With overlay'));
    await tester.pumpAndSettle();
    expect(choice(), YouTubeUploadChoice.withOverlay);
  });

  testWidgets('a single version has one upload button', (tester) async {
    final choice = await openSheet(tester, hasOverlayVersion: false);
    expect(find.text('With overlay'), findsNothing);
    expect(find.text('Without overlay'), findsNothing);
    await tester.tap(find.text('Upload video'));
    await tester.pumpAndSettle();
    expect(choice(), YouTubeUploadChoice.withOverlay);
  });

  testWidgets('not now returns nothing', (tester) async {
    final choice = await openSheet(tester, hasOverlayVersion: true);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(choice(), isNull);
    expect(find.text('Upload to YouTube'), findsNothing);
  });

  testWidgets('is translated', (tester) async {
    await openSheet(tester, hasOverlayVersion: true, language: 'de');
    expect(find.text('Auf YouTube hochladen'), findsOneWidget);
    expect(find.text('Mit Overlay'), findsOneWidget);
    expect(find.text('Ohne Overlay'), findsOneWidget);
    expect(find.text('Nicht jetzt'), findsOneWidget);
  });

  group('fits a small phone', () {
    setUpAll(loadAppFonts);

    for (final language in ['en', 'de']) {
      for (final hasOverlay in [true, false]) {
        testWidgets('$language, overlay: $hasOverlay', (tester) async {
          await openSheet(
            tester,
            hasOverlayVersion: hasOverlay,
            language: language,
            size: const Size(320, 640),
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
