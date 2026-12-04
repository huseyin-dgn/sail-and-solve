import 'dart:convert';
import 'dart:typed_data';

import 'package:basic_utils/basic_utils.dart';
import 'package:game_server/provider_verification.dart';

final class FixtureSsvKeys implements SsvKeys {
  FixtureSsvKeys() : pair = CryptoUtils.generateEcKeyPair();
  final AsymmetricKeyPair pair;
  @override
  bool get fixture => true;
  @override
  Future<ECPublicKey?> key(String id) async =>
      id == '7' ? pair.publicKey as ECPublicKey : null;
  String sign(
    String nonce, {
    String? transaction,
    DateTime? now,
    String unit = 'fixture-unit',
  }) {
    final raw =
        'ad_network=fixture&ad_unit=$unit&custom_data=$nonce&reward_amount=1&reward_item=coins&timestamp=${(now ?? DateTime.now()).millisecondsSinceEpoch}&transaction_id=${transaction ?? DateTime.now().microsecondsSinceEpoch.toString()}';
    final sig = CryptoUtils.ecSign(
      pair.privateKey as ECPrivateKey,
      Uint8List.fromList(utf8.encode(raw)),
      algorithmName: 'SHA-256/ECDSA',
    );
    final encoded = base64Url
        .encode(base64.decode(CryptoUtils.ecSignatureToBase64(sig)))
        .replaceAll('=', '');
    return '$raw&signature=$encoded&key_id=7';
  }
}
