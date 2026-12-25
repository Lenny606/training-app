import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// The production [MediaVideoBuilder]: a still first frame in the gallery and
/// a looping player with controls in the lightbox.
Widget networkVideoBuilder(
  BuildContext context,
  Uri url,
  Map<String, String> headers,
  bool interactive,
) => NetworkVideo(
  key: ValueKey('$url#$interactive'),
  url: url,
  headers: headers,
  interactive: interactive,
);

class NetworkVideo extends StatefulWidget {
  const NetworkVideo({
    super.key,
    required this.url,
    required this.headers,
    required this.interactive,
  });

  final Uri url;
  final Map<String, String> headers;
  final bool interactive;

  @override
  State<NetworkVideo> createState() => _NetworkVideoState();
}

class _NetworkVideoState extends State<NetworkVideo> {
  late final VideoPlayerController _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(
      widget.url,
      httpHeaders: widget.headers,
    );
    _start();
  }

  Future<void> _start() async {
    try {
      await _controller.initialize();
      if (!mounted) return;
      if (widget.interactive) {
        await _controller.setLooping(true);
        await _controller.play();
      } else {
        // Previews stay still: autoplaying every thumbnail costs data and battery.
        await _controller.setVolume(0);
      }
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (_failed) {
      return ColoredBox(
        color: scheme.surfaceContainerHighest,
        child: Center(
          child: Icon(Icons.videocam_off_outlined, color: scheme.outline),
        ),
      );
    }
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: _controller,
      builder: (context, value, _) {
        if (!value.isInitialized) {
          return const Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        final size = value.size;
        final video = widget.interactive
            ? AspectRatio(
                aspectRatio: value.aspectRatio,
                child: VideoPlayer(_controller),
              )
            : FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(
                  width: size.width,
                  height: size.height,
                  child: VideoPlayer(_controller),
                ),
              );
        if (!widget.interactive) return video;
        return Stack(
          alignment: Alignment.bottomCenter,
          children: [
            video,
            Container(
              color: Colors.black45,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  IconButton(
                    tooltip: value.isPlaying ? 'Pause video' : 'Play video',
                    color: Colors.white,
                    constraints: const BoxConstraints.tightFor(
                      width: 48,
                      height: 48,
                    ),
                    onPressed: () => value.isPlaying
                        ? _controller.pause()
                        : _controller.play(),
                    icon: Icon(
                      value.isPlaying ? Icons.pause : Icons.play_arrow,
                    ),
                  ),
                  Expanded(
                    child: VideoProgressIndicator(
                      _controller,
                      allowScrubbing: true,
                      padding: const EdgeInsets.symmetric(vertical: 20),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
