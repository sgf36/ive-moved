import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:ive_moved/models.dart';

/// Stable non-secret reference for correlating a login across imports/exports.
///
/// Derived from host + username only — never from a password.
String computeVaultRef({
  required String host,
  required String username,
}) {
  final key =
      '${registrableHost(host.trim().toLowerCase())}|${username.trim().toLowerCase()}';
  final digest = sha256.convert(utf8.encode(key));
  return 'im_${digest.toString().substring(0, 12)}';
}
