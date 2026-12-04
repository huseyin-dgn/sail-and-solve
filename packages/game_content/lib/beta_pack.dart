import 'dart:convert';

import 'beta_data.dart';
import 'content_pack.dart';

ContentPack loadBetaPack() => ContentPack(
  id: 'journey-beta-v1',
  version: 1,
  economyVersion: 1,
  entries: (jsonDecode(betaPackJson) as List).map(
    (e) => ContentEntry.fromJson(Map<String, Object?>.from(e as Map)),
  ),
);
