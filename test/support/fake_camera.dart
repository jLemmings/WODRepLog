import 'dart:async';
import 'dart:io';

import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

const backCamera = CameraDescription(
  name: 'back',
  lensDirection: CameraLensDirection.back,
  sensorOrientation: 90,
);

const frontCamera = CameraDescription(
  name: 'front',
  lensDirection: CameraLensDirection.front,
  sensorOrientation: 270,
);

/// A camera plugin that runs in memory. It tracks how many cameras are open
/// at once, because the real CameraX rejects a second one.
class FakeCameraPlatform extends CameraPlatform {
  FakeCameraPlatform({required this.recordingsDirectory});

  final Directory recordingsDirectory;

  /// Errors thrown by the next `initializeCamera` calls, in order.
  final initErrors = <PlatformException>[];

  /// When set, `initializeCamera` waits for it (like a permission prompt).
  Completer<void>? initGate;

  /// Error thrown by the next `startVideoCapturing` call.
  PlatformException? startError;

  final created = <int, CameraDescription>{};
  final presets = <ResolutionPreset?>[];
  final disposed = <int>{};
  int initializeCalls = 0;
  int maxOpen = 0;
  int recordings = 0;
  bool isRecording = false;
  int _nextId = 1;

  int get openCameras => created.length - disposed.length;

  /// The camera currently open, if any.
  CameraDescription? get activeCamera {
    final open = created.keys.where((id) => !disposed.contains(id));
    return open.isEmpty ? null : created[open.last];
  }

  @override
  Future<int> createCameraWithSettings(
    CameraDescription cameraDescription,
    MediaSettings mediaSettings,
  ) async {
    final id = _nextId++;
    created[id] = cameraDescription;
    presets.add(mediaSettings.resolutionPreset);
    if (openCameras > maxOpen) maxOpen = openCameras;
    return id;
  }

  final _initialized = <int, StreamController<CameraInitializedEvent>>{};

  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int cameraId) =>
      (_initialized[cameraId] ??= StreamController.broadcast()).stream;

  @override
  Future<void> initializeCamera(
    int cameraId, {
    ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown,
  }) async {
    initializeCalls++;
    final gate = initGate;
    if (gate != null) await gate.future;
    if (initErrors.isNotEmpty) throw initErrors.removeAt(0);
    (_initialized[cameraId] ??= StreamController.broadcast()).add(
      CameraInitializedEvent(
        cameraId,
        1280,
        720,
        ExposureMode.auto,
        true,
        FocusMode.auto,
        true,
      ),
    );
  }

  // Never emit: the controller only listens for the first event.
  final _errors = StreamController<CameraErrorEvent>.broadcast();
  final _orientation =
      StreamController<DeviceOrientationChangedEvent>.broadcast();

  @override
  Stream<CameraErrorEvent> onCameraError(int cameraId) => _errors.stream;

  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() =>
      _orientation.stream;

  @override
  Future<void> startVideoCapturing(VideoCaptureOptions options) async {
    final error = startError;
    if (error != null) {
      startError = null;
      throw error;
    }
    isRecording = true;
  }

  @override
  Future<XFile> stopVideoRecording(int cameraId) async {
    isRecording = false;
    recordings++;
    final file = File(
      p.join(recordingsDirectory.path, 'camera_$recordings.mp4'),
    );
    await file.writeAsString('video $recordings');
    return XFile(file.path);
  }

  @override
  Widget buildPreview(int cameraId) =>
      ColoredBox(key: ValueKey('preview-$cameraId'), color: Colors.grey);

  @override
  Future<void> dispose(int cameraId) async => disposed.add(cameraId);
}
