import 'package:flutter/material.dart';

class PlaybackControls extends StatelessWidget {
  const PlaybackControls({
    super.key,
    required this.isPlaying,
    required this.canSkipBackward,
    required this.canSkipForward,
    required this.soundEnabled,
    required this.onSkipBackward,
    required this.onPlayPause,
    required this.onStop,
    required this.onSkipForward,
    required this.onToggleSound,
  });

  final bool isPlaying;
  final bool canSkipBackward;
  final bool canSkipForward;
  final bool soundEnabled;
  final VoidCallback onSkipBackward;
  final VoidCallback onPlayPause;
  final VoidCallback onStop;
  final VoidCallback onSkipForward;
  final VoidCallback onToggleSound;

  static const _tap = Size(48, 48);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final playLabel = isPlaying ? 'Pause Session' : 'Start Session';
    final soundLabel = soundEnabled ? 'Mute Beeps' : 'Enable Beeps';

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          tooltip: 'Stop / Reset Workout',
          onPressed: onStop,
          style: IconButton.styleFrom(
            minimumSize: _tap,
            foregroundColor: scheme.onSurfaceVariant,
          ),
          icon: const Icon(Icons.restart_alt),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton.outlined(
              tooltip: 'Previous Activity',
              onPressed: canSkipBackward ? onSkipBackward : null,
              style: IconButton.styleFrom(minimumSize: _tap),
              icon: const Icon(Icons.skip_previous),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: playLabel,
              onPressed: onPlayPause,
              style: IconButton.styleFrom(
                minimumSize: const Size(80, 80),
                backgroundColor: isPlaying
                    ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
                    : scheme.primary,
                foregroundColor: isPlaying
                    ? const Color(0xFFD97706)
                    : scheme.onPrimary,
                side: isPlaying
                    ? const BorderSide(color: Color(0xFFF59E0B))
                    : null,
              ),
              iconSize: 40,
              icon: Icon(isPlaying ? Icons.pause : Icons.play_arrow),
            ),
            const SizedBox(width: 8),
            IconButton.outlined(
              tooltip: 'Next Activity',
              onPressed: canSkipForward ? onSkipForward : null,
              style: IconButton.styleFrom(minimumSize: _tap),
              icon: const Icon(Icons.skip_next),
            ),
          ],
        ),
        IconButton(
          tooltip: soundLabel,
          isSelected: soundEnabled,
          onPressed: onToggleSound,
          style: IconButton.styleFrom(
            minimumSize: _tap,
            foregroundColor: soundEnabled
                ? scheme.primary
                : scheme.onSurfaceVariant,
          ),
          icon: Icon(soundEnabled ? Icons.volume_up : Icons.volume_off),
        ),
      ],
    );
  }
}
