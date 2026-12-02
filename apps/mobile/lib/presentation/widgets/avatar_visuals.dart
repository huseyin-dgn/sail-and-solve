// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../application/local_app_data.dart';
import '../localization.dart';

extension AvatarVisuals on PlayerAvatar {
  String label(BuildContext context) => switch (this) {
    PlayerAvatar.captain => context.l10n.avatarCaptain,
    PlayerAvatar.sailor => context.l10n.avatarSailor,
    PlayerAvatar.anchor => context.l10n.avatarAnchor,
    PlayerAvatar.ship => context.l10n.avatarShip,
    PlayerAvatar.compass => context.l10n.avatarCompass,
    PlayerAvatar.lighthouse => context.l10n.avatarLighthouse,
    PlayerAvatar.container => context.l10n.avatarContainer,
    PlayerAvatar.crane => context.l10n.avatarCrane,
  };
  String get artAsset => 'assets/art/$name.webp';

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
