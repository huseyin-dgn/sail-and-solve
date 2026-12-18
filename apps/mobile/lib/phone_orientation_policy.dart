import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// App-lifetime policy, based on the display rather than a letterboxed window.
/// Large displays and web retain their existing operating-system policy.
class PhoneOrientationPolicy with WidgetsBindingObserver {
  PhoneOrientationPolicy(this.binding);

  final WidgetsBinding binding;
  bool? _phone;

  bool get _mobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> initialize() async {
    binding.addObserver(this);
    await _apply();
  }

  Future<void> _apply({bool force = false}) async {
    if (!_mobile) return;
    final display = binding.platformDispatcher.implicitView?.display;
    if (display == null || display.size.isEmpty) return;
    final phone = display.size.shortestSide / display.devicePixelRatio < 600;
    if (!force && phone == _phone) return;
    _phone = phone;
    await SystemChrome.setPreferredOrientations(
      phone ? [DeviceOrientation.portraitUp] : [],
    );
  }

  @override
  void didChangeMetrics() => unawaited(_apply());

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_apply(force: true));
  }

  void dispose() => binding.removeObserver(this);
}
