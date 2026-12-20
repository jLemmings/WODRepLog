import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wodreplog/services/video_share_service.dart';

/// Records fallbacks instead of opening the platform share sheet.
class _RecordingShareService extends VideoShareService {
  const _RecordingShareService(this.fallbacks);

  final List<(String, String?)> fallbacks;

  @override
  Future<void> shareWithSystemSheet(String path, {String? title}) async {
    fallbacks.add((path, title));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('ch.joshuahemmings.wodreplog/share');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> calls;
  late List<(String, String?)> fallbacks;

  setUp(() {
    calls = [];
    fallbacks = [];
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  void answer(Object? Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return handler(call);
    });
  }

  test('opens YouTube directly when the platform can', () async {
    answer((_) => true);
    await _RecordingShareService(fallbacks)
        .shareToYouTube('/videos/wod.mp4', title: 'Cindy');

    expect(calls.single.method, 'shareToYouTube');
    expect(calls.single.arguments, {
      'path': '/videos/wod.mp4',
      'title': 'Cindy',
    });
    expect(fallbacks, isEmpty);
  });

  test('leaves the title out when there is none', () async {
    answer((_) => true);
    await _RecordingShareService(fallbacks).shareToYouTube('/videos/wod.mp4');
    expect(calls.single.arguments, {'path': '/videos/wod.mp4'});
  });

  test('falls back to the share sheet without the YouTube app', () async {
    answer((_) => false);
    await _RecordingShareService(fallbacks)
        .shareToYouTube('/videos/wod.mp4', title: 'Cindy');
    expect(fallbacks, [('/videos/wod.mp4', 'Cindy')]);
  });

  test('falls back where there is no native handler (iOS)', () async {
    await _RecordingShareService(fallbacks).shareToYouTube('/videos/wod.mp4');
    expect(fallbacks, [('/videos/wod.mp4', null)]);
  });

  test('falls back when the native share fails', () async {
    answer((_) => throw PlatformException(code: 'share_failed'));
    await _RecordingShareService(fallbacks).shareToYouTube('/videos/wod.mp4');
    expect(fallbacks, hasLength(1));
  });
}
