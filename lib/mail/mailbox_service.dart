import 'package:ive_moved/mail/forward_headers.dart';
import 'package:ive_moved/mail/gmail_client.dart';
import 'package:ive_moved/mail/graph_client.dart';
import 'package:ive_moved/mail/http_client.dart';
import 'package:ive_moved/mail/imap_client.dart';
import 'package:ive_moved/mail/inventory.dart';
import 'package:ive_moved/mail/smtp_client.dart';
import 'package:ive_moved/mail/oauth_config.dart';
import 'package:ive_moved/mail/oauth_flow.dart';
import 'package:ive_moved/mail/providers.dart';
import 'package:ive_moved/mail/token_store.dart';
import 'package:ive_moved/mail/verification_mail.dart';
import 'package:ive_moved/work_progress.dart';

/// Facade over OAuth + IMAP + provider APIs. Tokens never enter moves.json.
///
/// Multiple mailboxes per provider are allowed (same or different domains).
class MailboxService {
  MailboxService({
    required this.config,
    required this.http,
    required this.tokens,
    OAuthFlow? flow,
    ImapMailboxClient? imap,
    SmtpMailboxClient? smtp,
  }) : flow = flow ?? OAuthFlow(config: config, http: http),
       imap = imap ?? ImapMailboxClient(),
       smtp = smtp ?? SmtpMailboxClient();

  final OAuthConfig config;
  final MailHttp http;
  final MailTokenStore tokens;
  final OAuthFlow flow;
  final ImapMailboxClient imap;
  final SmtpMailboxClient smtp;

  bool configuredFor(MailProvider provider) => config.configuredFor(provider);

  Future<MailTokens> connect(MailProvider provider) async {
    final got = await flow.authorize(provider);
    await tokens.save(got);
    return got;
  }

  /// IMAP providers: email + app-specific password. Verifies login first.
  /// [imapHost] is required for [MailProvider.other].
  Future<MailTokens> connectImap({
    required MailProvider provider,
    required String email,
    required String appPassword,
    String? imapHost,
  }) async {
    if (!provider.usesImap) {
      throw const OAuthException('oauth_only');
    }
    final trimmed = email.trim();
    final password = appPassword.trim();
    final host = (imapHost ?? defaultImapHost(provider) ?? '').trim();
    if (trimmed.isEmpty || !trimmed.contains('@') || password.isEmpty) {
      throw const OAuthException('imap_credentials');
    }
    if (host.isEmpty) {
      throw const OAuthException('imap_host');
    }
    await imap.verifyLogin(
      provider: provider,
      email: trimmed,
      appPassword: password,
      imapHost: host,
    );
    final got = MailTokens(
      provider: provider,
      accessToken: password,
      refreshToken: '',
      expiresAt: DateTime.now().add(const Duration(days: 3650)),
      accountEmail: trimmed,
      scopes: const ['imap'],
      imapHost: host,
    );
    await tokens.save(got);
    return got;
  }

  Future<void> disconnect({
    required MailProvider provider,
    required String email,
  }) => tokens.clear(provider: provider, email: email);

  Future<MailTokens?> session({
    required MailProvider provider,
    required String email,
  }) async {
    final existing = await tokens.load(provider: provider, email: email);
    if (existing == null) return null;
    if (provider.usesImap) return existing;
    if (!existing.isExpired) return existing;
    if (existing.refreshToken.isEmpty) return existing;
    final refreshed = await flow.refresh(existing);
    await tokens.save(refreshed);
    return refreshed;
  }

  Future<List<MailCorrespondent>> inventory({
    required MailProvider provider,
    required String email,
    String? leavingEmail,
    String? arrivingEmail,
    bool alreadyForwards = false,
    Map<String, String> mailboxAliases = const {},
    WorkProgressCallback? onProgress,
  }) async {
    final session = await this.session(provider: provider, email: email);
    if (session == null) throw const OAuthException('not_signed_in');
    return inventoryFor(
      session,
      leavingEmail: leavingEmail,
      arrivingEmail: arrivingEmail,
      alreadyForwards: alreadyForwards,
      mailboxAliases: mailboxAliases,
      onProgress: onProgress,
    );
  }

  Future<List<MailCorrespondent>> inventoryFor(
    MailTokens session, {
    String? leavingEmail,
    String? arrivingEmail,
    bool alreadyForwards = false,
    Map<String, String> mailboxAliases = const {},
    WorkProgressCallback? onProgress,
  }) async {
    final scanForwarded = shouldScanForwardedHeaders(
      mailboxEmail: session.accountEmail,
      leavingEmail: leavingEmail ?? '',
      arrivingEmail: arrivingEmail ?? '',
      alreadyForwards: alreadyForwards,
      aliases: mailboxAliases,
    );
    final originallyTo = scanForwarded ? leavingEmail : null;
    final deliveredTo = scanForwarded ? arrivingEmail : null;
    return switch (session.provider) {
      MailProvider.microsoft =>
        GraphClient(
          http: http,
          accessToken: session.accessToken,
        ).listRecentCorrespondents(
          originallyTo: originallyTo,
          deliveredTo: deliveredTo,
          mailbox: session.accountEmail,
          onProgress: onProgress,
        ),
      MailProvider.google =>
        GmailClient(
          http: http,
          accessToken: session.accessToken,
        ).listRecentCorrespondents(
          originallyTo: originallyTo,
          deliveredTo: deliveredTo,
          mailbox: session.accountEmail,
          onProgress: onProgress,
        ),
      _ => imap.listRecentCorrespondents(
        provider: session.provider,
        email: session.accountEmail,
        appPassword: session.accessToken,
        imapHost: session.imapHost,
        originallyTo: originallyTo,
        deliveredTo: deliveredTo,
        onProgress: onProgress,
      ),
    };
  }

  Future<List<RecentMail>> listRecentMail({
    required MailProvider provider,
    required String email,
  }) async {
    final session = await this.session(provider: provider, email: email);
    if (session == null) throw const OAuthException('not_signed_in');
    return switch (session.provider) {
      MailProvider.microsoft => GraphClient(
        http: http,
        accessToken: session.accessToken,
      ).listRecentMail(mailboxEmail: session.accountEmail),
      MailProvider.google => GmailClient(
        http: http,
        accessToken: session.accessToken,
      ).listRecentMail(mailboxEmail: session.accountEmail),
      _ => imap.listRecentMail(
        provider: session.provider,
        email: session.accountEmail,
        appPassword: session.accessToken,
        imapHost: session.imapHost,
      ),
    };
  }

  Future<void> setAutoReply({
    required MailProvider provider,
    required String email,
    required String newAddress,
    required bool enabled,
  }) async {
    if (provider.usesImap) {
      throw const OAuthException('imap_no_auto_reply');
    }
    final session = await this.session(provider: provider, email: email);
    if (session == null) throw const OAuthException('not_signed_in');
    switch (provider) {
      case MailProvider.microsoft:
        await GraphClient(
          http: http,
          accessToken: session.accessToken,
        ).setAutomaticReply(newAddress: newAddress, enabled: enabled);
      case MailProvider.google:
        await GmailClient(
          http: http,
          accessToken: session.accessToken,
        ).setVacation(newAddress: newAddress, enabled: enabled);
      default:
        throw const OAuthException('imap_no_auto_reply');
    }
  }

  /// Graph only. Gmail consumer OAuth cannot create forwarding via API.
  Future<void> setForwardRule({
    required MailProvider provider,
    required String email,
    required String newAddress,
  }) async {
    if (provider != MailProvider.microsoft) {
      throw const OAuthException('gmail_forward_manual');
    }
    final session = await this.session(provider: provider, email: email);
    if (session == null) throw const OAuthException('not_signed_in');
    await GraphClient(
      http: http,
      accessToken: session.accessToken,
    ).createForwardRule(newAddress: newAddress);
  }

  Future<void> sendApprovedNotice({
    required MailProvider provider,
    required String email,
    required String to,
    required String subject,
    required String bodyText,
    String replyTo = '',
  }) async {
    final session = await this.session(provider: provider, email: email);
    if (session == null) throw const OAuthException('not_signed_in');
    switch (provider) {
      case MailProvider.microsoft:
        await GraphClient(
          http: http,
          accessToken: session.accessToken,
        ).sendMail(
          to: to,
          subject: subject,
          bodyText: bodyText,
          from: session.accountEmail,
          replyTo: replyTo,
        );
      case MailProvider.google:
        await GmailClient(
          http: http,
          accessToken: session.accessToken,
        ).sendMail(
          to: to,
          subject: subject,
          bodyText: bodyText,
          from: session.accountEmail,
          replyTo: replyTo,
        );
      default:
        await smtp.sendMail(
          provider: provider,
          email: session.accountEmail,
          appPassword: session.accessToken,
          imapHost: session.imapHost,
          to: to,
          subject: subject,
          bodyText: bodyText,
          replyTo: replyTo,
        );
    }
  }
}
