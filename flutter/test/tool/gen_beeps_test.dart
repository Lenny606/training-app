import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/gen_beeps.dart';

int _u16(ByteData d, int o) => d.getUint16(o, Endian.little);

int _u32(ByteData d, int o) => d.getUint32(o, Endian.little);

String _tag(Uint8List b, int o) => String.fromCharCodes(b.sublist(o, o + 4));

int _crossings(ByteData d) {
  var count = 0;
  var previous = 0;
  for (var o = 44; o < d.lengthInBytes; o += 2) {
    final value = d.getInt16(o, Endian.little);
    if (previous < 0 && value >= 0) count++;
    previous = value;
  }
  return count;
}

void main() {
  final sounds = buildSounds();

  test('builds the three expected files', () {
    expect(sounds.keys, ['beep_low.wav', 'beep_high.wav', 'complete.wav']);
  });

  for (final entry in sounds.entries) {
    test('${entry.key} has a valid 16-bit mono PCM header', () {
      final bytes = entry.value;
      final data = ByteData.sublistView(bytes);

      expect(_tag(bytes, 0), 'RIFF');
      expect(_tag(bytes, 8), 'WAVE');
      expect(_tag(bytes, 12), 'fmt ');
      expect(_u32(data, 16), 16);
      expect(_u16(data, 20), 1, reason: 'PCM');
      expect(_u16(data, 22), 1, reason: 'mono');
      expect(_u32(data, 24), 44100);
      expect(_u32(data, 28), 44100 * 2);
      expect(_u16(data, 32), 2);
      expect(_u16(data, 34), 16);
      expect(_tag(bytes, 36), 'data');
      expect(_u32(data, 40), bytes.length - 44);
      expect(_u32(data, 4), bytes.length - 8);
    });
  }

  test('lengths and pitch match the Web Audio originals', () {
    final low = ByteData.sublistView(sounds['beep_low.wav']!);
    final high = ByteData.sublistView(sounds['beep_high.wav']!);
    final complete = ByteData.sublistView(sounds['complete.wav']!);

    expect((low.lengthInBytes - 44) / 2 / 44100, closeTo(0.35, 0.001));
    expect((complete.lengthInBytes - 44) / 2 / 44100, closeTo(0.58, 0.001));
    expect(_crossings(low) / 0.35, closeTo(880, 15));
    expect(_crossings(high) / 0.35, closeTo(1200, 15));
  });

  test('starts at 12 % and decays to 1 %', () {
    final low = ByteData.sublistView(sounds['beep_low.wav']!);
    var firstPeak = 0;
    for (var o = 44; o < 44 + 2 * 100; o += 2) {
      final v = low.getInt16(o, Endian.little).abs();
      if (v > firstPeak) firstPeak = v;
    }
    var lastPeak = 0;
    for (var o = low.lengthInBytes - 200; o < low.lengthInBytes; o += 2) {
      final v = low.getInt16(o, Endian.little).abs();
      if (v > lastPeak) lastPeak = v;
    }

    expect(firstPeak / 32767, closeTo(0.12, 0.01));
    expect(lastPeak / 32767, closeTo(0.01, 0.002));
  });

  test('committed assets match the generator output', () {
    for (final entry in sounds.entries) {
      final file = File('assets/sounds/${entry.key}');
      expect(file.existsSync(), isTrue, reason: entry.key);
      expect(file.readAsBytesSync(), entry.value, reason: entry.key);
    }
  });
}
