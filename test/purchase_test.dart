import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:ive_moved/purchase/entitlement.dart';
import 'package:ive_moved/purchase/purchase_service.dart';
import 'package:ive_moved/purchase/store_billing.dart';

class _UnavailableBilling implements StoreBilling {
  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<ProductDetails?> loadProduct(String productId) async => null;

  @override
  Future<PurchaseDetails?> buy(ProductDetails product) async => null;

  @override
  Future<Set<String>> ownedProductIds() async => {};
}

class _OwnedBilling implements StoreBilling {
  _OwnedBilling(this.owned);

  final Set<String> owned;
  var buyCalls = 0;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<ProductDetails?> loadProduct(String productId) async {
    throw StateError('owned licence must not query the catalog');
  }

  @override
  Future<PurchaseDetails?> buy(ProductDetails product) async {
    buyCalls += 1;
    throw StateError('owned licence must not start a purchase');
  }

  @override
  Future<Set<String>> ownedProductIds() async => owned;
}

void main() {
  test('mailbox hash is stable and does not echo the email', () {
    final hash = mailboxHash('Old@School.EDU');
    expect(hash, mailboxHash('old@school.edu'));
    expect(hash.contains('@'), isFalse);
    expect(hash.toLowerCase().contains('school'), isFalse);
  });

  test('debug purchase grants a 90-day entitlement', () async {
    final service = MemoryPurchaseService();
    final start = DateTime(2026, 12, 17);
    final entitlement = await service.purchaseRun(
      oldEmail: 'a@b.com',
      startedOn: start,
    );
    expect(entitlement, isNotNull);
    expect(entitlement!.isActiveOn(DateTime(2027, 3, 17)), isTrue);
    expect(entitlement.isActiveOn(DateTime(2027, 3, 18)), isFalse);
    expect(
      await service.hasActiveEntitlement(
        oldEmail: 'a@b.com',
        onDay: DateTime(2026, 12, 20),
      ),
      isTrue,
    );
  });

  test('store product id is empty on Windows until Partner Center id is set', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(
      storeProductIdForPlatform(
        appleProductId: purchaseProductId,
        microsoftStoreProductId: '',
      ),
      '',
    );
    expect(
      storeProductIdForPlatform(
        appleProductId: purchaseProductId,
        microsoftStoreProductId: '9NBLGGH4TEST',
      ),
      '9NBLGGH4TEST',
    );
  });

  test('unavailable store stays honest in release-style grant off', () async {
    final service = FilePurchaseService(
      debugGrant: false,
      billing: _UnavailableBilling(),
      microsoftStoreProductId: '',
    );
    expect(await service.storeAvailable(), isFalse);
    expect(
      await service.purchaseRun(
        oldEmail: 'a@b.com',
        startedOn: DateTime(2026, 12, 17),
      ),
      isNull,
    );
  });

  test('store licence (promo or paid) unlocks without charging', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final billing = _OwnedBilling({'9NFVH2355XNM'});
    final dir = Directory.systemTemp.createTempSync('ive-moved-own');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final service = FilePurchaseService(
      directory: dir,
      debugGrant: false,
      billing: billing,
      microsoftStoreProductId: '9NFVH2355XNM',
    );
    expect(
      await service.hasActiveEntitlement(
        oldEmail: 'old@school.edu',
        onDay: DateTime(2026, 12, 19),
      ),
      isTrue,
    );
    expect(billing.buyCalls, 0);
    final entitlement = await service.purchaseRun(
      oldEmail: 'old@school.edu',
      startedOn: DateTime(2026, 12, 19),
    );
    expect(entitlement, isNotNull);
    expect(billing.buyCalls, 0);
    expect(
      await service.hasActiveEntitlement(
        oldEmail: 'other@school.edu',
        onDay: DateTime(2026, 12, 19),
      ),
      isFalse,
    );
  });
}
