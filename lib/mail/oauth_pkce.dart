import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// OAuth 2.0 PKCE helpers (no Flutter plugins).
class PkcePair {
  const PkcePair({required this.verifier, required this.challenge});

  final String verifier;
  final String challenge;

  factory PkcePair.generate([Random? random]) {
    final rng = random ?? Random.secure();
    final bytes = Uint8List.fromList(List.generate(32, (_) => rng.nextInt(256)));
    final verifier = base64Url.encode(bytes).replaceAll('=', '');
    final digest = sha256.convert(utf8.encode(verifier));
    final challenge = base64Url.encode(digest.bytes).replaceAll('=', '');
    return PkcePair(verifier: verifier, challenge: challenge);
  }
}

String randomState([Random? random]) {
  final rng = random ?? Random.secure();
  final bytes = Uint8List.fromList(List.generate(16, (_) => rng.nextInt(256)));
  return base64Url.encode(bytes).replaceAll('=', '');
}
