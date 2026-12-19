import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

const purchaseProductId = 'com.ivemoved.app.run';

/// Store transaction + mailbox hash + expiry. Mail stays on device.
class RunEntitlement {
  const RunEntitlement({
    required this.transactionId,
    required this.mailboxHash,
    required this.purchasedOn,
    required this.expiresOn,
    this.productId = purchaseProductId,
  });

  final String transactionId;
  final String mailboxHash;
  final DateTime purchasedOn;
  final DateTime expiresOn;
  final String productId;

  bool isActiveOn(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    final end = DateTime(expiresOn.year, expiresOn.month, expiresOn.day);
    return !d.isAfter(end);
  }

  Map<String, Object?> toJson() => {
        'transactionId': transactionId,
        'mailboxHash': mailboxHash,
        'purchasedOn': purchasedOn.toIso8601String(),
        'expiresOn': expiresOn.toIso8601String(),
        'productId': productId,
      };

  factory RunEntitlement.fromJson(Map<String, Object?> json) {
    return RunEntitlement(
      transactionId: json['transactionId'] as String? ?? '',
      mailboxHash: json['mailboxHash'] as String? ?? '',
      purchasedOn:
          DateTime.tryParse(json['purchasedOn'] as String? ?? '') ??
              DateTime.fromMillisecondsSinceEpoch(0),
      expiresOn: DateTime.tryParse(json['expiresOn'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      productId: json['productId'] as String? ?? purchaseProductId,
    );
  }
}

/// Stable hash of the old mailbox address for resume-across-reinstall matching.
String mailboxHash(String email) {
  final normalized = email.trim().toLowerCase();
  final digest = sha256.convert(utf8.encode(normalized));
  return base64Url.encode(Uint8List.fromList(digest.bytes)).replaceAll('=', '');
}
