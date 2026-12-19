// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Uses the usable phone viewport, not device identities or fixed resolutions.
final class GameplayViewportPolicy {
  GameplayViewportPolicy(MediaQueryData media)
    : available = Size(
        media.size.width - media.padding.horizontal,
        media.size.height - media.padding.vertical - media.viewInsets.bottom,
      ),
      textScale = media.textScaler.scale(14) / 14;

  final Size available;
  final double textScale;
  bool get compact =>
      available.width < 600 &&
      available.height > available.width &&
      available.height < 700 + 24 * (textScale.clamp(1, 2) - 1);
}
