import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:ive_moved/mail/token_store.dart';

/// Public OAuth client configuration. Secrets are not used for public native
/// clients with PKCE; register apps in Azure / Google Cloud and set the IDs.
class OAuthConfig {
  const OAuthConfig({
    required this.microsoftClientId,
    required this.googleClientId,
    this.googleIosClientId = '',
    this.googleAndroidClientId = '',
    this.redirectPort = 47831,
    this.forceAppCallback,
  });

  final String microsoftClientId;
  final String googleClientId;

  /// Google iOS client id. Empty until Spencer creates it; falls back to
  /// [googleClientId], which Google will reject for a custom-scheme redirect.
  final String googleIosClientId;

  /// Google Android client id. Same fallback as [googleIosClientId].
  final String googleAndroidClientId;
  final int redirectPort;

  /// Test override. `true` = custom URL scheme; `false` = loopback.
  final bool? forceAppCallback;

  static const appCallbackScheme = 'com.ivemoved.app';

  /// iOS Safari / Android Chrome cannot return to loopback. Tablets use this.
  static final appCallbackUri = Uri(
    scheme: appCallbackScheme,
    host: 'oauth',
    path: '/callback',
  );

  bool get usesAppCallback {
    if (forceAppCallback != null) return forceAppCallback!;
    if (kIsWeb) return false;
    return Platform.isIOS || Platform.isAndroid;
  }

  Uri get redirectUri => usesAppCallback
      ? appCallbackUri
      : Uri.parse('http://127.0.0.1:$redirectPort/callback');

  String get googleClientIdForPlatform {
    if (usesAppCallback) {
      if (!kIsWeb && Platform.isIOS && googleIosClientId.trim().isNotEmpty) {
        return googleIosClientId.trim();
      }
      if (!kIsWeb &&
          Platform.isAndroid &&
          googleAndroidClientId.trim().isNotEmpty) {
        return googleAndroidClientId.trim();
      }
      if (forceAppCallback == true) {
        if (googleIosClientId.trim().isNotEmpty) {
          return googleIosClientId.trim();
        }
        if (googleAndroidClientId.trim().isNotEmpty) {
          return googleAndroidClientId.trim();
        }
      }
    }
    return googleClientId;
  }

  String clientIdFor(MailProvider provider) {
    return switch (provider) {
      MailProvider.microsoft => microsoftClientId,
      MailProvider.google => googleClientIdForPlatform,
      MailProvider.icloud ||
      MailProvider.yahoo ||
      MailProvider.aol ||
      MailProvider.zoho ||
      MailProvider.fastmail ||
      MailProvider.gmx ||
      MailProvider.other =>
        '',
    };
  }

  bool configuredFor(MailProvider provider) {
    return switch (provider) {
      MailProvider.microsoft => microsoftClientId.trim().isNotEmpty,
      MailProvider.google => googleClientIdForPlatform.trim().isNotEmpty,
      // IMAP providers need no cloud client id — only an app password locally.
      MailProvider.icloud ||
      MailProvider.yahoo ||
      MailProvider.aol ||
      MailProvider.zoho ||
      MailProvider.fastmail ||
      MailProvider.gmx ||
      MailProvider.other =>
        true,
    };
  }

  /// Empty IDs until apps are registered. UI shows “not connected yet”.
  static const unset = OAuthConfig(
    microsoftClientId: '',
    googleClientId: '',
  );
}

const microsoftScopes = [
  'openid',
  'offline_access',
  'profile',
  'email',
  'User.Read',
  'Mail.ReadBasic',
  'Mail.Send',
  'MailboxSettings.ReadWrite',
];

const googleScopes = [
  'openid',
  'email',
  'profile',
  'https://www.googleapis.com/auth/gmail.readonly',
  'https://www.googleapis.com/auth/gmail.send',
  'https://www.googleapis.com/auth/gmail.settings.basic',
];
