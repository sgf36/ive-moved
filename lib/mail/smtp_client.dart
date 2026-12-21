import 'package:enough_mail/enough_mail.dart';
import 'package:ive_moved/mail/oauth_flow.dart';
import 'package:ive_moved/mail/providers.dart';
import 'package:ive_moved/models.dart';

/// Sends one approved notice over SMTP submission (465/587).
///
/// Security:
/// - TLS before AUTH (implicit 465, or STARTTLS on 587). No port 25.
/// - System CA validation; no `onBadCertificate` override.
/// - App password is never logged (`isLogEnabled: false`) and never put in
///   exception text.
/// - Hosts come from the catalog or a conservative map of the IMAP host.
class SmtpMailboxClient {
  SmtpMailboxClient({this.deliver});

  /// Test seam. Production uses [enough_mail] over TLS.
  final Future<void> Function({
    required SmtpEndpoint endpoint,
    required String username,
    required String password,
    required String from,
    required String to,
    required String subject,
    required String bodyText,
    String replyTo,
  })? deliver;

  Future<void> sendMail({
    required MailProvider provider,
    required String email,
    required String appPassword,
    String? imapHost,
    required String to,
    required String subject,
    required String bodyText,
    String replyTo = '',
  }) async {
    final from = email.trim();
    final recipient = to.trim();
    final password = appPassword;
    if (from.isEmpty || !from.contains('@') || password.isEmpty) {
      throw const OAuthException('imap_credentials');
    }
    if (recipient.isEmpty || !recipient.contains('@')) {
      throw const OAuthException('smtp_failed');
    }
    final endpoints = smtpEndpointsFor(provider: provider, imapHost: imapHost);
    if (endpoints.isEmpty) {
      throw const OAuthException('smtp_host');
    }
    OAuthException? last;
    for (var i = 0; i < endpoints.length; i++) {
      final endpoint = endpoints[i];
      final lastTry = i == endpoints.length - 1;
      try {
        final send = deliver ?? _deliverViaEnoughMail;
        await send(
          endpoint: endpoint,
          username: from,
          password: password,
          from: from,
          to: recipient,
          subject: subject,
          bodyText: bodyText,
          replyTo: replyTo,
        );
        return;
      } on OAuthException catch (error) {
        if (error.code == 'smtp_auth' || error.code == 'smtp_host') rethrow;
        if (!lastTry &&
            (error.code == 'smtp_insecure' || error.code == 'smtp_failed')) {
          last = error;
          continue;
        }
        rethrow;
      } catch (_) {
        if (!lastTry) {
          last = const OAuthException('smtp_failed');
          continue;
        }
        throw const OAuthException('smtp_failed');
      }
    }
    throw last ?? const OAuthException('smtp_failed');
  }
}

Future<void> _deliverViaEnoughMail({
  required SmtpEndpoint endpoint,
  required String username,
  required String password,
  required String from,
  required String to,
  required String subject,
  required String bodyText,
  String replyTo = '',
}) async {
  if (endpoint.port != 465 && endpoint.port != 587) {
    throw const OAuthException('smtp_host');
  }
  if (!isSafeMailHost(endpoint.host)) {
    throw const OAuthException('smtp_host');
  }
  final ehloDomain = _ehloDomain(from);
  final client = SmtpClient(ehloDomain, isLogEnabled: false);
  try {
    await client.connectToServer(
      endpoint.host,
      endpoint.port,
      isSecure: endpoint.implicitTls,
    );
    await client.ehlo();
    if (!endpoint.implicitTls) {
      if (!client.serverInfo.supportsStartTls) {
        throw const OAuthException('smtp_insecure');
      }
      await client.startTls();
    }
    final mechanism = _authMechanism(client);
    if (mechanism == null) {
      throw const OAuthException('smtp_auth');
    }
    try {
      final auth = await client.authenticate(username, password, mechanism);
      if (!auth.isOkStatus) {
        throw const OAuthException('smtp_auth');
      }
    } on SmtpException {
      throw const OAuthException('smtp_auth');
    }
    final builder = MessageBuilder()
      ..from = [MailAddress('', from)]
      ..to = [MailAddress('', to)]
      ..subject = subject
      ..text = bodyText;
    final message = builder.buildMimeMessage();
    final reply = safeReplyToAddress(replyTo);
    if (reply != null) {
      message.replyTo = [MailAddress('', reply)];
    }
    final sent = await client.sendMessage(message);
    if (!sent.isOkStatus) {
      throw const OAuthException('smtp_failed');
    }
  } on OAuthException {
    rethrow;
  } on SmtpException {
    throw const OAuthException('smtp_failed');
  } catch (_) {
    throw const OAuthException('smtp_failed');
  } finally {
    try {
      await client.quit();
    } catch (_) {
      try {
        await client.disconnect();
      } catch (_) {}
    }
  }
}

AuthMechanism? _authMechanism(SmtpClient client) {
  if (client.serverInfo.supportsAuth(AuthMechanism.plain)) {
    return AuthMechanism.plain;
  }
  if (client.serverInfo.supportsAuth(AuthMechanism.login)) {
    return AuthMechanism.login;
  }
  if (client.serverInfo.supportsAuth(AuthMechanism.cramMd5)) {
    return AuthMechanism.cramMd5;
  }
  return null;
}

String _ehloDomain(String email) {
  final at = email.lastIndexOf('@');
  if (at <= 0 || at == email.length - 1) return 'ivemoved.app';
  final domain = email.substring(at + 1).trim().toLowerCase();
  if (!isSafeMailHost(domain) &&
      !RegExp(r'^[a-z0-9.-]+\.[a-z]{2,}$').hasMatch(domain)) {
    return 'ivemoved.app';
  }
  return domain;
}
