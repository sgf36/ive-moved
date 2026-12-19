import 'package:ive_moved/mail/token_store.dart';

/// Public OAuth client configuration. Secrets are not used for public native
/// clients with PKCE; register apps in Azure / Google Cloud and set the IDs.
class OAuthConfig {
  const OAuthConfig({
    required this.microsoftClientId,
    required this.googleClientId,
    this.redirectPort = 47831,
  });

  final String microsoftClientId;
  final String googleClientId;
  final int redirectPort;

  Uri get redirectUri => Uri.parse('http://127.0.0.1:$redirectPort/callback');

  bool configuredFor(MailProvider provider) {
    return switch (provider) {
      MailProvider.microsoft => microsoftClientId.trim().isNotEmpty,
      MailProvider.google => googleClientId.trim().isNotEmpty,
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
