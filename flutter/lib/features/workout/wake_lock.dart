import 'package:wakelock_plus/wakelock_plus.dart';

/// Keeps the screen on; a thin seam over the plugin so tests stay off platform channels.
abstract interface class WakeLock {
  Future<void> enable();

  Future<void> disable();
}

class WakelockPlusLock implements WakeLock {
  const WakelockPlusLock();

  @override
  Future<void> enable() => WakelockPlus.enable();

  @override
  Future<void> disable() => WakelockPlus.disable();
}
