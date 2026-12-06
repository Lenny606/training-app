import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../../domain/workout_session.dart';

/// The one thing [SoundPlayer] needs from an audio plugin, so tests never
/// reach a platform channel.
abstract interface class SoundBackend {
  Future<void> play(WorkoutSound sound);

  Future<void> dispose();
}

class SoundPlayer {
  SoundPlayer(this._backend, {this.enabled = true});

  final SoundBackend _backend;
  bool enabled;

  Future<void> play(WorkoutSound sound) async {
    if (!enabled) return;
    try {
      await _backend.play(sound);
    } on Object {
      // Playback is a nicety: a missing audio device or a browser that has not
      // had a user gesture yet must never break the timer.
    }
  }

  Future<void> dispose() async {
    try {
      await _backend.dispose();
    } on Object {
      // Nothing useful to do when the plugin is already gone.
    }
  }
}

/// One player per sound, so `high` and `complete` can overlap when a workout
/// ends instead of cutting each other off.
class AudioplayersBackend implements SoundBackend {
  AudioplayersBackend({
    Future<void> Function()? applyContext,
    bool isWeb = kIsWeb,
  }) : _applyContext = applyContext ?? _applyDuckingContext,
       _skipGlobalContext = isWeb;

  final Future<void> Function() _applyContext;
  final bool _skipGlobalContext;
  final Map<WorkoutSound, AudioPlayer> _players = {};
  bool _configured = false;

  static const _assets = {
    WorkoutSound.low: 'sounds/beep_low.wav',
    WorkoutSound.high: 'sounds/beep_high.wav',
    WorkoutSound.complete: 'sounds/complete.wav',
  };

  @override
  Future<void> play(WorkoutSound sound) async {
    await ensureConfigured();
    final player = _players[sound] ??= AudioPlayer();
    await player.stop();
    await player.play(AssetSource(_assets[sound]!));
  }

  // Beeps must not pause the user's music, only dip it. The web plugin has no
  // global audio context, and touching it fails on a stream that a try/catch
  // around the call cannot catch.
  @visibleForTesting
  Future<void> ensureConfigured() async {
    if (_configured) return;
    _configured = true;
    if (_skipGlobalContext) return;
    try {
      await _applyContext();
    } on Object {
      // Not supported on every platform.
    }
  }

  static Future<void> _applyDuckingContext() =>
      AudioPlayer.global.setAudioContext(
        AudioContextConfig(focus: AudioContextConfigFocus.duckOthers).build(),
      );

  @override
  Future<void> dispose() async {
    final players = _players.values.toList();
    _players.clear();
    for (final player in players) {
      await player.dispose();
    }
  }
}
