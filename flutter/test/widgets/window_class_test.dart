import 'package:apex/widgets/window_class.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('windowClassFor respects the breakpoints', () {
    expect(windowClassFor(0), WindowClass.compact);
    expect(windowClassFor(599), WindowClass.compact);
    expect(windowClassFor(600), WindowClass.medium);
    expect(windowClassFor(839), WindowClass.medium);
    expect(windowClassFor(840), WindowClass.expanded);
    expect(windowClassFor(1920), WindowClass.expanded);
  });
}
