import 'package:flutter/material.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

/// The only file that touches the iframe plugin, so widget tests can swap the
/// player for a stub.
class YouTubePlayerView extends StatefulWidget {
  const YouTubePlayerView({super.key, required this.youtubeId});

  final String youtubeId;

  @override
  State<YouTubePlayerView> createState() => _YouTubePlayerViewState();
}

class _YouTubePlayerViewState extends State<YouTubePlayerView> {
  late final YoutubePlayerController _controller =
      YoutubePlayerController.fromVideoId(
        videoId: widget.youtubeId,
        autoPlay: true,
        // Muted start lets autoplay through on mobile and browsers.
        params: const YoutubePlayerParams(
          mute: true,
          showFullscreenButton: true,
          playsInline: true,
          strictRelatedVideos: true,
        ),
      );

  @override
  void dispose() {
    _controller.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => YoutubePlayer(controller: _controller);
}
