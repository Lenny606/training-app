import 'package:flutter/foundation.dart';

/// Online/offline flag derived from the outcome of API calls, so no platform
/// plugin is needed.
class ConnectivityState extends ChangeNotifier {
  bool _online = true;

  bool get isOnline => _online;

  void markOnline() => _set(true);

  void markOffline() => _set(false);

  void _set(bool value) {
    if (_online == value) return;
    _online = value;
    notifyListeners();
  }
}
