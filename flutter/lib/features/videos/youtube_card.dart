import 'package:flutter/material.dart';

import '../../domain/video.dart';
import '../../domain/youtube.dart';
import '../../theme.dart';

typedef YouTubePlayerBuilder =
    Widget Function(BuildContext context, String youtubeId);

/// Click-to-load card: only the thumbnail until played, so a page of videos
/// does not start one iframe per card.
class YouTubeCard extends StatelessWidget {
  const YouTubeCard({
    super.key,
    required this.video,
    required this.playing,
    required this.onPlay,
    required this.onOpen,
    required this.playerBuilder,
  });

  final Video video;
  final bool playing;
  final VoidCallback onPlay;
  final VoidCallback onOpen;
  final YouTubePlayerBuilder playerBuilder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final apex = theme.extension<ApexColors>()!;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: apex.line),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: ColoredBox(
                  color: Colors.black,
                  child: playing
                      ? playerBuilder(context, video.youtubeId)
                      : _Thumbnail(video: video, onPlay: onPlay),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 0, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        video.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    key: ValueKey('open-${video.id}'),
                    onPressed: onOpen,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      foregroundColor: apex.inkSoft,
                    ),
                    icon: const Icon(Icons.open_in_new, size: 16),
                    iconAlignment: IconAlignment.end,
                    label: Semantics(
                      label: 'Open ${video.title} on YouTube',
                      excludeSemantics: true,
                      child: const Text('YouTube'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.video, required this.onPlay});

  final Video video;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Play ${video.title}',
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('play-${video.id}'),
        onTap: onPlay,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              youTubeThumbnailUrl(video.youtubeId),
              fit: BoxFit.cover,
              opacity: const AlwaysStoppedAnimation(0.9),
              errorBuilder: (context, error, stack) => const Center(
                child: Icon(Icons.videocam_off_outlined, color: Colors.white54),
              ),
            ),
            Center(
              child: Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: Color(0xB3000000),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow,
                  color: Colors.white,
                  size: 32,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
