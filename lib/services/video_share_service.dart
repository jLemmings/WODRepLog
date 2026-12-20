import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

/// Hands a finished recording to YouTube for upload. Title, description and
/// privacy are set in the YouTube app, so the app needs no Google sign-in.
class VideoShareService {
  const VideoShareService({
    this.channel = const MethodChannel('ch.joshuahemmings.wodreplog/share'),
  });

  final MethodChannel channel;

  /// Opens the YouTube app's upload screen with [path]. Where YouTube cannot
  /// be targeted directly (it is not installed, or on iOS) the system share
  /// sheet opens instead, which lists YouTube when it is available.
  Future<void> shareToYouTube(String path, {String? title}) async {
    var opened = false;
    try {
      opened =
          await channel.invokeMethod<bool>('shareToYouTube', {
            'path': path,
            'title': ?title,
          }) ??
          false;
    } on MissingPluginException {
      opened = false;
    } on PlatformException {
      opened = false;
    }
    if (opened) return;
    await shareWithSystemSheet(path, title: title);
  }

  /// The platform share sheet; separate so tests can replace it.
  Future<void> shareWithSystemSheet(String path, {String? title}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path, mimeType: 'video/mp4')],
        title: title,
        subject: title,
      ),
    );
  }
}
