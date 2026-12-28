import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fvp/fvp.dart' as fvp;
import 'package:video_player/video_player.dart';

/// Extracts a preview image (first frame) from video files or URLs on desktop
/// using `video_player` backed by `fvp` (`libmdk`).
class VideoThumbnailService {
  const VideoThumbnailService._();

  static bool _registered = false;

  static void _ensureRegistered() {
    if (_registered) return;
    fvp.registerWith();
    _registered = true;
  }

  /// Returns PNG bytes for the first frame of [source] (a local file path, or
  /// a remote URL when [isUri] is `true`), or `null` if extraction fails.
  static Future<Uint8List?> extractFirstFrame(
    String source, {
    bool isUri = false,
  }) async {
    VideoPlayerController? controller;
    try {
      _ensureRegistered();
      controller = isUri
          ? VideoPlayerController.networkUrl(Uri.parse(source))
          : VideoPlayerController.file(File(source));

      await controller.initialize();
      await controller.seekTo(Duration.zero);

      final size = controller.value.size;
      if (size.width <= 0 || size.height <= 0) return null;

      final scale = math.min(
        1.0,
        math.min(512.0 / size.width, 512.0 / size.height),
      );
      final targetWidth = math.max(1, (size.width * scale).round());
      final targetHeight = math.max(1, (size.height * scale).round());

      final rgbaBytes = await controller.snapshot(
        width: targetWidth,
        height: targetHeight,
      );
      if (rgbaBytes == null || rgbaBytes.isEmpty) return null;

      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        rgbaBytes,
        targetWidth,
        targetHeight,
        ui.PixelFormat.rgba8888,
        completer.complete,
      );
      final image = await completer.future;
      try {
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        return byteData?.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    } catch (_) {
      return null;
    } finally {
      await controller?.dispose();
    }
  }
}
