import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:ive_moved/purchase/entitlement.dart';

/// Thin facade over `InAppPurchase` so tests can inject a fake store.
abstract class StoreBilling {
  Future<bool> isAvailable();

  Future<ProductDetails?> loadProduct(String productId);

  /// Completes with a purchase when the store confirms, or null on cancel/error.
  Future<PurchaseDetails?> buy(ProductDetails product);

  /// Store IDs the signed-in account already owns (paid, restored, or promo).
  Future<Set<String>> ownedProductIds();
}

class FlutterStoreBilling implements StoreBilling {
  FlutterStoreBilling({InAppPurchase? iap}) : _iap = iap ?? InAppPurchase.instance;

  final InAppPurchase _iap;

  @override
  Future<bool> isAvailable() => _iap.isAvailable();

  @override
  Future<ProductDetails?> loadProduct(String productId) async {
    if (productId.trim().isEmpty) return null;
    final response = await _iap.queryProductDetails({productId});
    if (response.error != null || response.productDetails.isEmpty) return null;
    return response.productDetails.first;
  }

  @override
  Future<PurchaseDetails?> buy(ProductDetails product) async {
    final completer = Completer<PurchaseDetails?>();
    late final StreamSubscription<List<PurchaseDetails>> sub;
    sub = _iap.purchaseStream.listen(
      (purchases) async {
        for (final purchase in purchases) {
          if (purchase.productID != product.id) continue;
          if (purchase.status == PurchaseStatus.pending) continue;
          if (purchase.pendingCompletePurchase) {
            await _iap.completePurchase(purchase);
          }
          if (!completer.isCompleted) {
            completer.complete(
              purchase.status == PurchaseStatus.purchased ||
                      purchase.status == PurchaseStatus.restored
                  ? purchase
                  : null,
            );
          }
          await sub.cancel();
          return;
        }
      },
      onError: (Object error, StackTrace stack) {
        if (!completer.isCompleted) completer.complete(null);
      },
    );

    final started = await _iap.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: product),
    );
    if (!started) {
      await sub.cancel();
      if (!completer.isCompleted) completer.complete(null);
      return null;
    }

    return completer.future.timeout(
      const Duration(minutes: 5),
      onTimeout: () async {
        await sub.cancel();
        return null;
      },
    );
  }

  @override
  Future<Set<String>> ownedProductIds() async {
    final owned = <String>{};
    final completer = Completer<Set<String>>();
    late final StreamSubscription<List<PurchaseDetails>> sub;
    sub = _iap.purchaseStream.listen(
      (purchases) {
        for (final purchase in purchases) {
          if (purchase.status == PurchaseStatus.purchased ||
              purchase.status == PurchaseStatus.restored) {
            owned.add(purchase.productID);
          }
        }
        if (!completer.isCompleted) completer.complete(Set.of(owned));
      },
      onError: (Object _, StackTrace _) {
        if (!completer.isCompleted) completer.complete(Set.of(owned));
      },
    );
    try {
      await _iap.restorePurchases();
    } catch (_) {
      await sub.cancel();
      return owned;
    }
    try {
      return await completer.future.timeout(
        const Duration(seconds: 15),
        onTimeout: () => Set.of(owned),
      );
    } finally {
      await sub.cancel();
    }
  }
}

/// Resolves the store product id for the current platform.
String storeProductIdForPlatform({
  required String appleProductId,
  required String microsoftStoreProductId,
}) {
  if (defaultTargetPlatform == TargetPlatform.windows) {
    return microsoftStoreProductId.trim();
  }
  return appleProductId.trim().isEmpty ? purchaseProductId : appleProductId.trim();
}
