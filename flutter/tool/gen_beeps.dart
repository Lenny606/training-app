// Generates the workout beeps as 16-bit PCM mono WAV files.
//
// Run from the `flutter/` directory: `dart run tool/gen_beeps.dart`.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

const sampleRate = 44100;

/// One sine tone with an exponential gain ramp from [gainStart] to [gainEnd]
/// over [rampSeconds], then held, like the Web Audio envelope it replaces.
class Tone {
  const Tone({
    required this.frequency,
    required this.startSeconds,
    required this.durationSeconds,
    required this.gainStart,
    required this.gainEnd,
    required this.rampSeconds,
  });

  final double frequency;
  final double startSeconds;
  final double durationSeconds;
  final double gainStart;
  final double gainEnd;
  final double rampSeconds;
}

const beepLow = [
  Tone(
    frequency: 880,
    startSeconds: 0,
    durationSeconds: 0.35,
    gainStart: 0.12,
    gainEnd: 0.01,
    rampSeconds: 0.3,
  ),
];

const beepHigh = [
  Tone(
    frequency: 1200,
    startSeconds: 0,
    durationSeconds: 0.35,
    gainStart: 0.12,
    gainEnd: 0.01,
    rampSeconds: 0.3,
  ),
];

const complete = [
  Tone(
    frequency: 987.77,
    startSeconds: 0,
    durationSeconds: 0.18,
    gainStart: 0.1,
    gainEnd: 0.005,
    rampSeconds: 0.15,
  ),
  Tone(
    frequency: 1046.5,
    startSeconds: 0.2,
    durationSeconds: 0.18,
    gainStart: 0.1,
    gainEnd: 0.005,
    rampSeconds: 0.15,
  ),
  Tone(
    frequency: 1318.51,
    startSeconds: 0.4,
    durationSeconds: 0.18,
    gainStart: 0.1,
    gainEnd: 0.005,
    rampSeconds: 0.15,
  ),
];

/// Mixes [tones] into samples in the range -1..1.
List<double> synthesize(List<Tone> tones) {
  var end = 0.0;
  for (final tone in tones) {
    end = math.max(end, tone.startSeconds + tone.durationSeconds);
  }
  final samples = List<double>.filled((end * sampleRate).ceil(), 0);
  for (final tone in tones) {
    final first = (tone.startSeconds * sampleRate).round();
    final count = (tone.durationSeconds * sampleRate).round();
    for (var i = 0; i < count && first + i < samples.length; i++) {
      final t = i / sampleRate;
      final ramp = math.min(t, tone.rampSeconds) / tone.rampSeconds;
      final gain =
          tone.gainStart * math.pow(tone.gainEnd / tone.gainStart, ramp);
      samples[first + i] += math.sin(2 * math.pi * tone.frequency * t) * gain;
    }
  }
  return samples;
}

Uint8List encodeWav(List<double> samples) {
  const bytesPerSample = 2;
  final dataSize = samples.length * bytesPerSample;
  final bytes = ByteData(44 + dataSize);
  void ascii(int offset, String text) {
    for (var i = 0; i < text.length; i++) {
      bytes.setUint8(offset + i, text.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  bytes.setUint32(4, 36 + dataSize, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little);
  bytes.setUint16(20, 1, Endian.little);
  bytes.setUint16(22, 1, Endian.little);
  bytes.setUint32(24, sampleRate, Endian.little);
  bytes.setUint32(28, sampleRate * bytesPerSample, Endian.little);
  bytes.setUint16(32, bytesPerSample, Endian.little);
  bytes.setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  bytes.setUint32(40, dataSize, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    final value = (samples[i].clamp(-1.0, 1.0) * 32767).round();
    bytes.setInt16(44 + i * bytesPerSample, value, Endian.little);
  }
  return bytes.buffer.asUint8List();
}

Map<String, Uint8List> buildSounds() => {
  'beep_low.wav': encodeWav(synthesize(beepLow)),
  'beep_high.wav': encodeWav(synthesize(beepHigh)),
  'complete.wav': encodeWav(synthesize(complete)),
};

void main() {
  final outDir = Directory.fromUri(Platform.script.resolve('../assets/sounds/'))
    ..createSync(recursive: true);
  buildSounds().forEach((name, wav) {
    File.fromUri(outDir.uri.resolve(name)).writeAsBytesSync(wav);
    stdout.writeln('$name: ${wav.length} bytes');
  });
}
