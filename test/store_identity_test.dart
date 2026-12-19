import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/app_config.dart';
import 'package:ive_moved/purchase/store_identity.dart';

void main() {
  test('Partner Center listing and durable add-on IDs stay distinct', () {
    expect(microsoftAppStoreId, '9MW1D42X75SR');
    expect(microsoftStoreProductId, '9NFVH2355XNM');
    expect(microsoftStoreAddOnName, 'IveMovedInAppPurchase');
    expect(microsoftPackageIdentityName, 'SFields.IveMoved');
    expect(AppConfig.production.microsoftAppStoreId, microsoftAppStoreId);
    expect(
      AppConfig.production.microsoftStoreProductId,
      microsoftStoreProductId,
    );
    expect(microsoftStoreProductId, isNot(microsoftAppStoreId));
  });
}
