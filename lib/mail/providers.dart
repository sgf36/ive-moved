/// Supported mailbox providers. Prefer [MailAuthKind.oauthApi] when offered.
enum MailProvider {
  microsoft,
  google,
  icloud,
  yahoo,
  aol,
  zoho,
  fastmail,
  gmx,
  other,
}

extension MailProviderX on MailProvider {
  bool get usesOAuth => specFor(this).usesOAuth;
  bool get usesImap => specFor(this).usesImap;
}

/// How the user signs in for a mailbox provider.
enum MailAuthKind {
  /// Browser OAuth (Graph / Gmail). Prefer this whenever the provider offers it.
  oauthApi,

  /// IMAP with an app-specific password (or account password where that is the
  /// only official third-party path). Used when OAuth mail scopes are not
  /// self-serve (Yahoo/AOL) or do not exist (iCloud).
  imapAppPassword,
}

/// Static catalog entry for a mailbox provider.
class MailProviderSpec {
  const MailProviderSpec({
    required this.id,
    required this.auth,
    required this.titleKey,
    this.imapHost,
    this.domains = const [],
    this.helpUrl,
    this.oauthPreferred = false,
  });

  final MailProvider id;
  final MailAuthKind auth;
  final String titleKey;
  final String? imapHost;
  final List<String> domains;
  final String? helpUrl;
  final bool oauthPreferred;

  bool get usesOAuth => auth == MailAuthKind.oauthApi;
  bool get usesImap => auth == MailAuthKind.imapAppPassword;
}

/// Built-in providers. OAuth first; IMAP covers everyone else.
const mailProviderCatalog = <MailProviderSpec>[
  MailProviderSpec(
    id: MailProvider.microsoft,
    auth: MailAuthKind.oauthApi,
    titleKey: 'microsoftMailbox',
    domains: [
      'outlook.com',
      'hotmail.com',
      'live.com',
      'msn.com',
      'office365.com',
    ],
    oauthPreferred: true,
  ),
  MailProviderSpec(
    id: MailProvider.google,
    auth: MailAuthKind.oauthApi,
    titleKey: 'googleMailbox',
    domains: ['gmail.com', 'googlemail.com'],
    oauthPreferred: true,
  ),
  MailProviderSpec(
    id: MailProvider.icloud,
    auth: MailAuthKind.imapAppPassword,
    titleKey: 'icloudMailbox',
    imapHost: 'imap.mail.me.com',
    domains: ['icloud.com', 'me.com', 'mac.com'],
    helpUrl: 'https://support.apple.com/en-us/102654',
  ),
  MailProviderSpec(
    id: MailProvider.yahoo,
    auth: MailAuthKind.imapAppPassword,
    titleKey: 'yahooMailbox',
    imapHost: 'imap.mail.yahoo.com',
    domains: [
      'yahoo.com',
      'yahoo.co.uk',
      'yahoo.fr',
      'yahoo.de',
      'yahoo.ca',
      'yahoo.com.au',
      'ymail.com',
      'rocketmail.com',
    ],
    helpUrl: 'https://help.yahoo.com/kb/SLN15241.html',
  ),
  MailProviderSpec(
    id: MailProvider.aol,
    auth: MailAuthKind.imapAppPassword,
    titleKey: 'aolMailbox',
    imapHost: 'imap.aol.com',
    domains: ['aol.com', 'aim.com'],
    helpUrl: 'https://help.aol.com/articles/Create-and-manage-app-password',
  ),
  MailProviderSpec(
    id: MailProvider.zoho,
    auth: MailAuthKind.imapAppPassword,
    titleKey: 'zohoMailbox',
    imapHost: 'imap.zoho.com',
    domains: ['zoho.com', 'zohomail.com'],
    helpUrl: 'https://www.zoho.com/mail/help/zoho-mail-app-passwords.html',
  ),
  MailProviderSpec(
    id: MailProvider.fastmail,
    auth: MailAuthKind.imapAppPassword,
    titleKey: 'fastmailMailbox',
    imapHost: 'imap.fastmail.com',
    domains: ['fastmail.com', 'fastmail.fm'],
    helpUrl: 'https://www.fastmail.help/hc/en-us/articles/360058752854',
  ),
  MailProviderSpec(
    id: MailProvider.gmx,
    auth: MailAuthKind.imapAppPassword,
    titleKey: 'gmxMailbox',
    imapHost: 'imap.gmx.com',
    domains: ['gmx.com', 'gmx.net', 'gmx.de', 'mail.com'],
  ),
  MailProviderSpec(
    id: MailProvider.other,
    auth: MailAuthKind.imapAppPassword,
    titleKey: 'otherMailbox',
    // Host supplied by the user.
  ),
];

MailProviderSpec specFor(MailProvider id) {
  for (final spec in mailProviderCatalog) {
    if (spec.id == id) return spec;
  }
  return mailProviderCatalog.last;
}

List<MailProviderSpec> get oauthProviders =>
    mailProviderCatalog.where((s) => s.usesOAuth).toList();

List<MailProviderSpec> get imapProviders =>
    mailProviderCatalog.where((s) => s.usesImap).toList();

/// Guess a provider from an email address. Institutional Microsoft/Google
/// tenants fall through to [MailProvider.other] unless the domain matches a
/// known consumer host — the user can still pick Microsoft/Google OAuth.
MailProvider? detectMailProvider(String email) {
  final at = email.trim().toLowerCase().lastIndexOf('@');
  if (at < 0 || at == email.length - 1) return null;
  final domain = email.trim().toLowerCase().substring(at + 1);
  if (domain.isEmpty) return null;
  for (final spec in mailProviderCatalog) {
    for (final d in spec.domains) {
      if (domain == d || domain.endsWith('.$d')) return spec.id;
    }
  }
  return MailProvider.other;
}

String? defaultImapHost(MailProvider provider) => specFor(provider).imapHost;
