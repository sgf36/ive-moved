import 'dart:io';

import 'package:ive_moved/mail/oauth_config.dart';
import 'package:ive_moved/purchase/entitlement.dart';
import 'package:ive_moved/purchase/store_identity.dart' as store_id;

/// Runtime config. OAuth client IDs and playbook URL for production builds.
///
/// Optional overrides (never invent values — leave empty if unset):
/// - `IM_MS_CLIENT_ID` / `IM_GOOGLE_CLIENT_ID`
/// - `IM_PLAYBOOK_URL`
/// - `IM_MS_STORE_PRODUCT_ID` (durable **add-on** Store ID for IAP, not the app listing id)
class AppConfig {
  const AppConfig({
    this.oauth = OAuthConfig.unset,
    this.playbookBaseUrl = '',
    this.appleProductId = purchaseProductId,
    this.microsoftStoreProductId = '',
    this.microsoftAppStoreId = store_id.microsoftAppStoreId,
  });

  final OAuthConfig oauth;
  final String playbookBaseUrl;

  /// App Store / Mac App Store product id.
  final String appleProductId;

  /// Partner Center **add-on** Store ID used by `InAppPurchase` on Windows.
  /// Do not put [microsoftAppStoreId] here — that is the parent app listing id.
  final String microsoftStoreProductId;

  /// Partner Center app listing Store ID (Product identity).
  final String microsoftAppStoreId;

  /// Registered Azure / Google desktop clients + live playbook Worker.
  static const production = AppConfig(
    oauth: OAuthConfig(
      microsoftClientId: 'f1f9bbd9-1105-47c7-bd65-f47d02b60b7f',
      googleClientId:
          '417905892978-el3dpanstate3j70lbp5ajpilau62vus.apps.googleusercontent.com',
      googleIosClientId:
          '417905892978-dv6b3tmn6jbivt1l09f985v4lv16i748.apps.googleusercontent.com',
    ),
    playbookBaseUrl: 'https://ive-moved-playbook.sgf36.workers.dev',
    appleProductId: purchaseProductId,
    microsoftStoreProductId: store_id.microsoftStoreProductId,
    microsoftAppStoreId: store_id.microsoftAppStoreId,
  );

  /// Production defaults with optional environment overrides.
  factory AppConfig.fromEnvironment() {
    final env = Platform.environment;
    final base = production;
    final ms = env['IM_MS_CLIENT_ID']?.trim();
    final google = env['IM_GOOGLE_CLIENT_ID']?.trim();
    final googleIos = env['IM_GOOGLE_IOS_CLIENT_ID']?.trim();
    final googleAndroid = env['IM_GOOGLE_ANDROID_CLIENT_ID']?.trim();
    final playbook = env['IM_PLAYBOOK_URL']?.trim();
    final storeId = env['IM_MS_STORE_PRODUCT_ID']?.trim();
    return AppConfig(
      oauth: OAuthConfig(
        microsoftClientId:
            (ms != null && ms.isNotEmpty) ? ms : base.oauth.microsoftClientId,
        googleClientId: (google != null && google.isNotEmpty)
            ? google
            : base.oauth.googleClientId,
        googleIosClientId: (googleIos != null && googleIos.isNotEmpty)
            ? googleIos
            : base.oauth.googleIosClientId,
        googleAndroidClientId:
            (googleAndroid != null && googleAndroid.isNotEmpty)
                ? googleAndroid
                : base.oauth.googleAndroidClientId,
      ),
      playbookBaseUrl: (playbook != null && playbook.isNotEmpty)
          ? playbook
          : base.playbookBaseUrl,
      appleProductId: base.appleProductId,
      microsoftStoreProductId: (storeId != null && storeId.isNotEmpty)
          ? storeId
          : base.microsoftStoreProductId,
      microsoftAppStoreId: base.microsoftAppStoreId,
    );
  }
}
