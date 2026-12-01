// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/local_app_data.dart';

extension AvatarVisuals on PlayerAvatar {
  String get label => switch (this) {
    PlayerAvatar.captain => 'Kaptan',
    PlayerAvatar.sailor => 'Denizci',
    PlayerAvatar.anchor => 'Çapa',
    PlayerAvatar.ship => 'Gemi',
    PlayerAvatar.compass => 'Pusula',
    PlayerAvatar.lighthouse => 'Deniz feneri',
    PlayerAvatar.container => 'Konteyner',
    PlayerAvatar.crane => 'Vinç',
  };
  IconData get icon => switch (this) {
    PlayerAvatar.captain => Icons.badge_outlined,
    PlayerAvatar.sailor => Icons.person_outline_rounded,
    PlayerAvatar.anchor => Icons.anchor_rounded,
    PlayerAvatar.ship => Icons.sailing_rounded,
    PlayerAvatar.compass => Icons.explore_outlined,
    PlayerAvatar.lighthouse => Icons.cell_tower_rounded,
    PlayerAvatar.container => Icons.inventory_2_outlined,
    PlayerAvatar.crane => Icons.construction_rounded,
  };
}
