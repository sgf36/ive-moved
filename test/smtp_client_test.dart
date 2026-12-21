import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/mail/http_client.dart';
import 'package:ive_moved/mail/mailbox_service.dart';
import 'package:ive_moved/mail/oauth_config.dart';
import 'package:ive_moved/mail/oauth_flow.dart';
import 'package:ive_moved/mail/providers.dart';
import 'package:ive_moved/mail/smtp_client.dart';
import 'package:ive_moved/mail/token_store.dart';

class _SilentHttp implements MailHttp {
  @override
  Future<MailHttpResponse> send(MailHttpRequest request) async {
    return const MailHttpResponse(statusCode: 500, body: '{}');
  }
}

void main() {
  test('catalog IMAP providers have TLS submission endpoints', () {
    final icloud = smtpEndpointsFor(provider: MailProvider.icloud);
    expect(icloud, hasLength(1));
    expect(icloud.single.host, 'smtp.mail.me.com');
    expect(icloud.single.port, 587);
    expect(icloud.single.implicitTls, isFalse);

    final yahoo = smtpEndpointsFor(provider: MailProvider.yahoo);
    expect(yahoo.single.host, 'smtp.mail.yahoo.com');
    expect(yahoo.single.port, 465);
    expect(yahoo.single.implicitTls, isTrue);

    expect(smtpEndpointsFor(provider: MailProvider.fastmail).single.port, 465);
    expect(smtpEndpointsFor(provider: MailProvider.google), isEmpty);
  });

  test('other IMAP derives smtp. from imap. and tries STARTTLS then 465', () {
    final endpoints = smtpEndpointsFor(
      provider: MailProvider.other,
      imapHost: 'imap.example.com',
    );
    expect(
      endpoints.map((e) => '${e.host}:${e.port}:${e.implicitTls}').toList(),
      ['smtp.example.com:587:false', 'smtp.example.com:465:true'],
    );
  });

  test('unsafe SMTP hosts are refused', () {
    expect(isSafeMailHost('localhost'), isFalse);
    expect(isSafeMailHost('127.0.0.1'), isFalse);
    expect(isSafeMailHost('smtp.example.com:587'), isFalse);
    expect(isSafeMailHost('user:pass@smtp.example.com'), isFalse);
    expect(isSafeMailHost('https://smtp.example.com'), isFalse);
    expect(isSafeMailHost('smtp.example.com/steal'), isFalse);
    expect(isSafeMailHost('smtp.mail.me.com'), isTrue);
    expect(
      smtpEndpointsFor(provider: MailProvider.other, imapHost: 'localhost'),
      isEmpty,
    );
  });

  test('deriveSmtpHost maps imap. prefix only', () {
    expect(deriveSmtpHost('imap.mail.me.com'), 'smtp.mail.me.com');
    expect(deriveSmtpHost('mail.example.com'), 'mail.example.com');
  });

  test('IMAP send uses TLS SMTP and never throws imap_no_send', () async {
    SmtpEndpoint? used;
    String? seenPassword;
    final tokens = MemoryMailTokenStore();
    await tokens.save(
      MailTokens(
        provider: MailProvider.icloud,
        accessToken: 'app-pass-secret',
        refreshToken: '',
        expiresAt: DateTime.now().add(const Duration(days: 1)),
        accountEmail: 'old@icloud.com',
        imapHost: 'imap.mail.me.com',
        scopes: const ['imap'],
      ),
    );
    final mailbox = MailboxService(
      config: OAuthConfig.unset,
      http: _SilentHttp(),
      tokens: tokens,
      smtp: SmtpMailboxClient(
        deliver:
            ({
              required endpoint,
              required username,
              required password,
              required from,
              required to,
              required subject,
              required bodyText,
              String replyTo = '',
            }) async {
              used = endpoint;
              seenPassword = password;
              expect(username, 'old@icloud.com');
              expect(from, 'old@icloud.com');
              expect(to, 'friend@gmail.com');
            },
      ),
    );

    await mailbox.sendApprovedNotice(
      provider: MailProvider.icloud,
      email: 'old@icloud.com',
      to: 'friend@gmail.com',
      subject: 'Hi',
      bodyText: 'Hello',
    );

    expect(used?.host, 'smtp.mail.me.com');
    expect(used?.port, 587);
    expect(used?.implicitTls, isFalse);
    expect(seenPassword, 'app-pass-secret');
  });

  test('STARTTLS failure falls through to implicit TLS 465', () async {
    final ports = <int>[];
    final client = SmtpMailboxClient(
      deliver:
          ({
            required endpoint,
            required username,
            required password,
            required from,
            required to,
            required subject,
            required bodyText,
            String replyTo = '',
          }) async {
            ports.add(endpoint.port);
            if (endpoint.port == 587) {
              throw const OAuthException('smtp_insecure');
            }
          },
    );

    await client.sendMail(
      provider: MailProvider.other,
      email: 'me@example.com',
      appPassword: 'secret',
      imapHost: 'imap.example.com',
      to: 'friend@example.com',
      subject: 'Hi',
      bodyText: 'Hello',
    );

    expect(ports, [587, 465]);
  });

  test('SMTP auth failure does not try another port', () async {
    var calls = 0;
    final client = SmtpMailboxClient(
      deliver:
          ({
            required endpoint,
            required username,
            required password,
            required from,
            required to,
            required subject,
            required bodyText,
            String replyTo = '',
          }) async {
            calls += 1;
            throw const OAuthException('smtp_auth');
          },
    );

    await expectLater(
      client.sendMail(
        provider: MailProvider.other,
        email: 'me@example.com',
        appPassword: 'secret',
        imapHost: 'imap.example.com',
        to: 'friend@example.com',
        subject: 'Hi',
        bodyText: 'Hello',
      ),
      throwsA(isA<OAuthException>().having((e) => e.code, 'code', 'smtp_auth')),
    );
    expect(calls, 1);
  });

  test('SMTP exceptions never echo the app password', () async {
    final client = SmtpMailboxClient(
      deliver:
          ({
            required endpoint,
            required username,
            required password,
            required from,
            required to,
            required subject,
            required bodyText,
            String replyTo = '',
          }) async {
            throw Exception('AUTH failed for $password');
          },
    );

    try {
      await client.sendMail(
        provider: MailProvider.icloud,
        email: 'old@icloud.com',
        appPassword: 'app-pass-secret',
        to: 'friend@gmail.com',
        subject: 'Hi',
        bodyText: 'Hello',
      );
      fail('expected failure');
    } on OAuthException catch (error) {
      expect(error.code, 'smtp_failed');
      expect(error.toString(), isNot(contains('app-pass-secret')));
    }
  });
}
