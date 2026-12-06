import 'dart:math';

import 'package:apex/domain/uuid.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final pattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  test('has the canonical format with version 4 and RFC 4122 variant', () {
    for (var i = 0; i < 200; i++) {
      expect(uuidV4(), matches(pattern));
    }
  });

  test('version and variant bits survive extreme random bytes', () {
    expect(uuidV4(_FixedRandom(0)), matches(pattern));
    expect(uuidV4(_FixedRandom(255)), matches(pattern));
  });

  test('generates distinct values', () {
    expect({for (var i = 0; i < 100; i++) uuidV4()}.length, 100);
  });
}

class _FixedRandom implements Random {
  _FixedRandom(this.value);

  final int value;

  @override
  bool nextBool() => value != 0;

  @override
  double nextDouble() => value / 255;

  @override
  int nextInt(int max) => value;
}
