import 'dart:io';

import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wodreplog/domain/overlay_lines.dart';
import 'package:wodreplog/domain/timer_cues.dart';
import 'package:wodreplog/services/audio_cues.dart';
import 'package:wodreplog/services/platform_services.dart';
import 'package:wodreplog/services/recording_processor.dart';

import '../support/fake_camera.dart';

class _CamerasPlatform extends FakeCameraPlatform {
  _CamerasPlatform(this.result)
    : super(recordingsDirectory: Directory.systemTemp);

  final Object result;

  @override
  Future<List<CameraDescription>> availableCameras() async {
    if (result is CameraException) throw result;
    return result as List<CameraDescription>;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  const beepChannel = MethodChannel('test/beep');
  const infoChannel = MethodChannel('test/app_info');

  tearDown(() {
    messenger.setMockMethodCallHandler(beepChannel, null);
    messenger.setMockMethodCallHandler(infoChannel, null);
  });

  List<MethodCall> recordCalls(MethodChannel channel) {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    return calls;
  }

  group('NativeBeepService', () {
    test('sends the duration in milliseconds', () async {
      final calls = recordCalls(beepChannel);
      const service = NativeBeepService(channel: beepChannel);

      await service.play(const Duration(milliseconds: 180));
      await service.stop();

      expect(calls.map((call) => call.method), ['playBeep', 'stopBeep']);
      expect(calls.first.arguments, {'durationMs': 180});
    });

    test('a missing or failing platform is ignored', () async {
      const service = NativeBeepService(channel: beepChannel);
      // No handler: MissingPluginException.
      await service.play(const Duration(seconds: 1));
      await service.stop();

      messenger.setMockMethodCallHandler(beepChannel, (call) async {
        throw PlatformException(code: 'audio');
      });
      await service.play(const Duration(seconds: 1));
      await service.stop();
    });
  });

  group('CuePlayer', () {
    Future<List<int>> durationsFor(TimerCue cue) async {
      final calls = recordCalls(beepChannel);
      await const CuePlayer(NativeBeepService(channel: beepChannel)).play(cue);
      return [
        for (final call in calls)
          (call.arguments as Map<Object?, Object?>)['durationMs']! as int,
      ];
    }

    test('maps each cue to its beep pattern', () async {
      expect(await durationsFor(TimerCue.countdownTick), [180]);
      expect(await durationsFor(TimerCue.phaseWarning), [180]);
      expect(await durationsFor(TimerCue.go), [1500]);
      expect(await durationsFor(TimerCue.workStart), [1500]);
      expect(await durationsFor(TimerCue.restStart), [600]);
      expect(await durationsFor(TimerCue.finish), [1500]);
      // Two short beeps mark halfway.
      expect(await durationsFor(TimerCue.halfway), [180, 180]);
    });

    test('stop is forwarded to the platform', () async {
      final calls = recordCalls(beepChannel);
      await const CuePlayer(NativeBeepService(channel: beepChannel)).stop();
      expect(calls.single.method, 'stopBeep');
    });
  });

  group('AppInfoService', () {
    test('returns the platform version', () async {
      messenger.setMockMethodCallHandler(infoChannel, (call) async {
        expect(call.method, 'getVersionName');
        return '1.4.0';
      });
      expect(
        await const AppInfoService(channel: infoChannel).versionName(),
        '1.4.0',
      );
    });

    test('returns null when the platform cannot answer', () async {
      const service = AppInfoService(channel: infoChannel);
      expect(await service.versionName(), isNull);

      messenger.setMockMethodCallHandler(infoChannel, (call) async {
        throw PlatformException(code: 'boom');
      });
      expect(await service.versionName(), isNull);
    });
  });

  group('CameraService', () {
    late CameraPlatform original;
    setUp(() => original = CameraPlatform.instance);
    tearDown(() => CameraPlatform.instance = original);

    test('lists the device cameras', () async {
      CameraPlatform.instance = _CamerasPlatform(const [backCamera]);
      expect(await const CameraService().availableDeviceCameras(), [
        backCamera,
      ]);
    });

    test('a camera error means no cameras', () async {
      CameraPlatform.instance = _CamerasPlatform(
        CameraException('CameraAccessDenied', 'denied'),
      );
      expect(await const CameraService().availableDeviceCameras(), isEmpty);
    });
  });

  group('VideoOverlayService', () {
    const overlayChannel = MethodChannel('test/overlay');
    tearDown(() => messenger.setMockMethodCallHandler(overlayChannel, null));

    const request = VideoOverlayRequest(
      inputPath: '/in.mp4',
      outputPath: '/out.mp4',
      metadataLines: [OverlayLine('Athlete', 'Sam')],
      timerFrames: [
        [OverlayLine('AMRAP', '10:00 remaining')],
      ],
    );

    test('sends the request and returns the rendered path', () async {
      MethodCall? received;
      messenger.setMockMethodCallHandler(overlayChannel, (call) async {
        received = call;
        return '/rendered.mp4';
      });
      final path = await const VideoOverlayService(channel: overlayChannel)
          .embedOverlay(request);

      expect(path, '/rendered.mp4');
      expect(received!.method, 'embedOverlay');
      expect(received!.arguments, request.toChannelArguments());
    });

    test('falls back to the requested output path', () async {
      messenger.setMockMethodCallHandler(overlayChannel, (call) async => null);
      expect(
        await const VideoOverlayService(channel: overlayChannel)
            .embedOverlay(request),
        '/out.mp4',
      );
    });

    test('rendering errors reach the caller', () async {
      messenger.setMockMethodCallHandler(overlayChannel, (call) async {
        throw PlatformException(code: 'encoder');
      });
      expect(
        const VideoOverlayService(channel: overlayChannel)
            .embedOverlay(request),
        throwsA(isA<PlatformException>()),
      );
    });
  });

  test('wakelock failures are not fatal', () async {
    const service = WakelockService();
    await service.enable();
    await service.disable();
  });
}
