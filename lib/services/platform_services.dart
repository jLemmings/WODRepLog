import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class CameraService {
  const CameraService();

  Future<List<CameraDescription>> availableDeviceCameras() async {
    try {
      return await availableCameras();
    } on CameraException {
      return const [];
    }
  }
}

class AppInfoService {
  const AppInfoService({
    this.channel = const MethodChannel('ch.joshuahemmings.wodreplog/app_info'),
  });

  final MethodChannel channel;

  Future<String?> versionName() async {
    try {
      return await channel.invokeMethod<String>('getVersionName');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}

class GalleryService {
  const GalleryService();

  Future<void> saveVideo(String path) => Gal.putVideo(path);
}

/// Keeps the screen on while a workout is running.
class WakelockService {
  const WakelockService();

  Future<void> enable() async {
    try {
      await WakelockPlus.enable();
    } on MissingPluginException {
      // Not critical.
    } on PlatformException {
      // Not critical.
    }
  }

  Future<void> disable() async {
    try {
      await WakelockPlus.disable();
    } on MissingPluginException {
      // Not critical.
    } on PlatformException {
      // Not critical.
    }
  }
}
