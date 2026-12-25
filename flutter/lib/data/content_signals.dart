import 'package:flutter/foundation.dart';

/// Tells screens that keep their own copy of the data (Workout, Videos) that
/// Administration changed it. Each shell branch keeps its state alive, so
/// without this they would show stale plans and videos.
class ContentSignals {
  final ValueNotifier<int> plans = ValueNotifier(0);
  final ValueNotifier<int> videos = ValueNotifier(0);

  void plansChanged() => plans.value++;

  void videosChanged() => videos.value++;
}
