import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Displays the first frame of a local video file or remote video URL using
/// `video_player` (backed by `fvp` on desktop) with optional playback controls.
class VideoFirstFramePreview extends StatefulWidget {
  const VideoFirstFramePreview({
    super.key,
    this.filePath,
    this.mediaUrl,
    this.fit = BoxFit.contain,
    this.allowPlaybackControls = false,
    this.fallback,
  }) : assert(filePath != null || mediaUrl != null);

  final String? filePath;
  final String? mediaUrl;
  final BoxFit fit;
  final bool allowPlaybackControls;
  final Widget? fallback;

  @override
  State<VideoFirstFramePreview> createState() => _VideoFirstFramePreviewState();
}

class _VideoFirstFramePreviewState extends State<VideoFirstFramePreview> {
  VideoPlayerController? _controller;
  bool _isLoading = true;
  bool _hasError = false;
  bool _isMuted = true;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  @override
  void didUpdateWidget(covariant VideoFirstFramePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filePath != widget.filePath ||
        oldWidget.mediaUrl != widget.mediaUrl) {
      _disposeController();
      _initController();
    }
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }

  void _onControllerUpdate() {
    if (mounted) setState(() {});
  }

  void _disposeController() {
    final old = _controller;
    _controller = null;
    old?.removeListener(_onControllerUpdate);
    old?.dispose();
  }

  Future<void> _initController() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    final VideoPlayerController controller;
    try {
      if (widget.filePath != null) {
        controller = VideoPlayerController.file(File(widget.filePath!));
      } else {
        controller = VideoPlayerController.networkUrl(
          Uri.parse(widget.mediaUrl!),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasError = true;
      });
      return;
    }

    _controller = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(_isMuted ? 0 : 1);
      if (!mounted || _controller != controller) return;
      controller.addListener(_onControllerUpdate);
      setState(() {
        _isLoading = false;
        _hasError = controller.value.hasError || controller.value.size.isEmpty;
      });
    } catch (_) {
      if (!mounted || _controller != controller) return;
      setState(() {
        _isLoading = false;
        _hasError = true;
      });
    }
  }

  Future<void> _togglePlayback() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }
  }

  Future<void> _toggleMute() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    _isMuted = !_isMuted;
    await controller.setVolume(_isMuted ? 0 : 1);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    final controller = _controller;
    if (_hasError || controller == null || !controller.value.isInitialized) {
      return widget.fallback ??
          Center(
            child: Icon(
              Icons.movie_outlined,
              size: 40,
              color: Theme.of(context).colorScheme.primary,
            ),
          );
    }

    final size = controller.value.size;
    final videoWidget = ClipRect(
      child: FittedBox(
        fit: widget.fit,
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: VideoPlayer(controller),
        ),
      ),
    );

    if (!widget.allowPlaybackControls) {
      return videoWidget;
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        videoWidget,
        Positioned(
          top: 8,
          left: 8,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: controller.value.isPlaying ? 'Pause' : 'Play',
                  onPressed: _togglePlayback,
                  iconSize: 20,
                  visualDensity: VisualDensity.compact,
                  color: Colors.white,
                  icon: Icon(
                    controller.value.isPlaying ? Icons.pause : Icons.play_arrow,
                  ),
                ),
                IconButton(
                  tooltip: _isMuted ? 'Unmute' : 'Mute',
                  onPressed: _toggleMute,
                  iconSize: 18,
                  visualDensity: VisualDensity.compact,
                  color: Colors.white,
                  icon: Icon(_isMuted ? Icons.volume_off : Icons.volume_up),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
