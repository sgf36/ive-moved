import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/purchase/entitlement.dart';
import 'package:ive_moved/purchase/store_billing.dart';
import 'package:ive_moved/store.dart';

abstract class PurchaseService {
  /// Store display price when available; null until StoreKit / MS Store wired.
  Future<String?> storeDisplayPrice();

  /// True when a real store billing channel is ready (not debug grant).
  Future<bool> storeAvailable();

  Future<RunEntitlement?> purchaseRun({
    required String oldEmail,
    required DateTime startedOn,
  });

  Future<List<RunEntitlement>> loadEntitlements();

  Future<void> saveEntitlement(RunEntitlement entitlement);

  Future<bool> hasActiveEntitlement({
    required String oldEmail,
    required DateTime onDay,
  });
}

class MemoryPurchaseService implements PurchaseService {
  MemoryPurchaseService({this.autoGrantInDebug = true});

  final bool autoGrantInDebug;
  final List<RunEntitlement> entitlements = [];

  @override
  Future<String?> storeDisplayPrice() async => null;

  @override
  Future<bool> storeAvailable() async => false;

  @override
  Future<RunEntitlement?> purchaseRun({
    required String oldEmail,
    required DateTime startedOn,
  }) async {
    if (kReleaseMode && !autoGrantInDebug) return null;
    final entitlement = RunEntitlement(
      transactionId: 'dev-${startedOn.microsecondsSinceEpoch}',
      mailboxHash: mailboxHash(oldEmail),
      purchasedOn: dateOnly(startedOn),
      expiresOn: dateOnly(startedOn).add(const Duration(days: moveWindowDays)),
    );
    entitlements.add(entitlement);
    return entitlement;
  }

  @override
  Future<List<RunEntitlement>> loadEntitlements() async =>
      List.of(entitlements);

  @override
  Future<void> saveEntitlement(RunEntitlement entitlement) async {
    entitlements.removeWhere(
      (e) =>
          e.mailboxHash == entitlement.mailboxHash &&
          e.transactionId == entitlement.transactionId,
    );
    entitlements.add(entitlement);
  }

  @override
  Future<bool> hasActiveEntitlement({
    required String oldEmail,
    required DateTime onDay,
  }) async {
    final hash = mailboxHash(oldEmail);
    for (final e in entitlements) {
      if (e.mailboxHash == hash && e.isActiveOn(onDay)) return true;
    }
    return false;
  }
}

/// Persists entitlements locally and routes purchase through StoreKit /
/// Microsoft Store when billing is available. Debug builds can grant when the
/// store is not connected; release does not pretend a charge succeeded.
class FilePurchaseService implements PurchaseService {
  FilePurchaseService({
    Directory? directory,
    this.debugGrant = !kReleaseMode,
    StoreBilling? billing,
    this.appleProductId = purchaseProductId,
    this.microsoftStoreProductId = '',
    // `directory:` stays public so tests outside this library can pass it.
  })  : _directory = directory, // ignore: prefer_initializing_formals
        _billing = billing ?? FlutterStoreBilling();

  final Directory? _directory;
  final bool debugGrant;
  final StoreBilling _billing;
  final String appleProductId;
  final String microsoftStoreProductId;

  String? _cachedDisplayPrice;
  bool? _cachedAvailable;
  Set<String>? _cachedOwned;

  String get _productId => storeProductIdForPlatform(
        appleProductId: appleProductId,
        microsoftStoreProductId: microsoftStoreProductId,
      );

  Future<bool> _ownsProduct() async {
    if (_productId.isEmpty) return false;
    try {
      _cachedOwned ??= await _billing.ownedProductIds();
    } catch (_) {
      _cachedOwned = {};
    }
    return _cachedOwned!.contains(_productId);
  }

  RunEntitlement _localGrant({
    required String oldEmail,
    required DateTime startedOn,
    required String transactionId,
  }) {
    return RunEntitlement(
      transactionId: transactionId,
      mailboxHash: mailboxHash(oldEmail),
      purchasedOn: dateOnly(startedOn),
      expiresOn: dateOnly(startedOn).add(const Duration(days: moveWindowDays)),
      productId: _productId.isEmpty ? purchaseProductId : _productId,
    );
  }

  Future<Directory> _folder() async {
    final directory = resolveIveMovedDataDir(_directory);
    await directory.create(recursive: true);
    return directory;
  }

  File _file(Directory folder) => iveMovedDataFile(folder, 'entitlements.json');

  Future<bool> _refreshAvailability() async {
    if (_productId.isEmpty) {
      _cachedAvailable = false;
      _cachedDisplayPrice = null;
      return false;
    }
    try {
      final available = await _billing.isAvailable();
      if (!available) {
        _cachedAvailable = false;
        _cachedDisplayPrice = null;
        return false;
      }
      final product = await _billing.loadProduct(_productId);
      _cachedAvailable = product != null;
      _cachedDisplayPrice = product?.price;
      return _cachedAvailable!;
    } catch (_) {
      _cachedAvailable = false;
      _cachedDisplayPrice = null;
      return false;
    }
  }

  @override
  Future<String?> storeDisplayPrice() async {
    if (_cachedDisplayPrice != null) return _cachedDisplayPrice;
    await _refreshAvailability();
    return _cachedDisplayPrice;
  }

  @override
  Future<bool> storeAvailable() async {
    if (_cachedAvailable != null) return _cachedAvailable!;
    return _refreshAvailability();
  }

  @override
  Future<RunEntitlement?> purchaseRun({
    required String oldEmail,
    required DateTime startedOn,
  }) async {
    if (await _ownsProduct()) {
      final entitlement = _localGrant(
        oldEmail: oldEmail,
        startedOn: startedOn,
        transactionId: 'store-owned-${startedOn.microsecondsSinceEpoch}',
      );
      await saveEntitlement(entitlement);
      return entitlement;
    }

    final available = await storeAvailable();
    if (available) {
      final product = await _billing.loadProduct(_productId);
      if (product == null) return null;
      final purchase = await _billing.buy(product);
      if (purchase == null) return null;
      _cachedOwned = {_productId, ...?_cachedOwned};
      final entitlement = _localGrant(
        oldEmail: oldEmail,
        startedOn: startedOn,
        transactionId: purchase.purchaseID?.isNotEmpty == true
            ? purchase.purchaseID!
            : 'store-${startedOn.microsecondsSinceEpoch}',
      );
      await saveEntitlement(entitlement);
      _cachedDisplayPrice = product.price;
      return entitlement;
    }

    if (!debugGrant) return null;

    final entitlement = _localGrant(
      oldEmail: oldEmail,
      startedOn: startedOn,
      transactionId: 'dev-${startedOn.microsecondsSinceEpoch}',
    );
    await saveEntitlement(entitlement);
    return entitlement;
  }

  @override
  Future<List<RunEntitlement>> loadEntitlements() async {
    final file = _file(await _folder());
    if (!file.existsSync()) return [];
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! List) return [];
      return [
        for (final item in decoded)
          if (item is Map)
            RunEntitlement.fromJson(item.cast<String, Object?>()),
      ];
    } on FormatException {
      return [];
    }
  }

  @override
  Future<void> saveEntitlement(RunEntitlement entitlement) async {
    final all = await loadEntitlements();
    all.removeWhere(
      (e) =>
          e.mailboxHash == entitlement.mailboxHash &&
          e.transactionId == entitlement.transactionId,
    );
    all.add(entitlement);
    final file = _file(await _folder());
    await file.writeAsString(
      '${const JsonEncoder.withIndent('  ').convert([
            for (final e in all) e.toJson(),
          ])}\n',
    );
  }

  @override
  Future<bool> hasActiveEntitlement({
    required String oldEmail,
    required DateTime onDay,
  }) async {
    final hash = mailboxHash(oldEmail);
    final all = await loadEntitlements();
    for (final e in all) {
      if (e.mailboxHash == hash && e.isActiveOn(onDay)) return true;
    }
    if (!await _ownsProduct()) return false;
    final storeBound = [
      for (final e in all)
        if (e.productId == _productId &&
            !e.transactionId.startsWith('dev-') &&
            e.isActiveOn(onDay))
          e,
    ];
    if (storeBound.any((e) => e.mailboxHash == hash)) return true;
    if (storeBound.isNotEmpty) return false;
    await saveEntitlement(
      _localGrant(
        oldEmail: oldEmail,
        startedOn: onDay,
        transactionId: 'store-owned-${onDay.microsecondsSinceEpoch}',
      ),
    );
    return true;
  }
}
