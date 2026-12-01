import 'package:flutter/foundation.dart';

/// Memory only; persistent storage is deferred to UI-10.
class AppSession extends ChangeNotifier {
  bool _isGuest = false;
  bool get isGuest => _isGuest;
  void startGuest() {
    _isGuest = true;
    notifyListeners();
  }

  void endGuest() {
    _isGuest = false;
    notifyListeners();
  }
}
