import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/agent/consent_tools.dart';
import 'package:ive_moved/mail/http_client.dart';
import 'package:ive_moved/mail/mailbox_service.dart';
import 'package:ive_moved/mail/oauth_config.dart';
import 'package:ive_moved/mail/token_store.dart';
import 'package:ive_moved/models.dart';

class _SilentHttp implements MailHttp {
  @override
  Future<MailHttpResponse> send(MailHttpRequest request) async {
    return const MailHttpResponse(statusCode: 500, body: '{}');
  }
}

MailboxService _mailbox() => MailboxService(
      config: OAuthConfig.unset,
      http: _SilentHttp(),
      tokens: MemoryMailTokenStore(),
    );

void main() {
  test('draftNotice uses provided subject and body only', () {
    final agent = ConsentAgent(mailbox: _mailbox());
    final draft = agent.draftNotice(
      recipientEmail: 'friend@example.com',
      subject: 'Subject here',
      body: 'Body with old@x.com stays as given',
    );
    expect(draft.to, 'friend@example.com');
    expect(draft.subject, 'Subject here');
    expect(draft.body, contains('old@x.com'));
  });

  test('sendNotice requires approval', () async {
    final agent = ConsentAgent(mailbox: _mailbox());
    final draft = agent.draftNotice(
      recipientEmail: 'a@b.com',
      subject: 's',
      body: 'b',
    );
    await expectLater(
      agent.sendNotice(
        provider: MailProvider.microsoft,
        mailboxEmail: 'old@school.edu',
        draft: draft,
        userApproved: false,
      ),
      throwsA(isA<AgentException>()),
    );
  });

  test('setForwardRule requires approval', () async {
    final agent = ConsentAgent(mailbox: _mailbox());
    await expectLater(
      agent.setForwardRule(
        provider: MailProvider.microsoft,
        mailboxEmail: 'old@school.edu',
        newAddress: 'new@example.com',
        userApproved: false,
      ),
      throwsA(isA<AgentException>()),
    );
  });

  test('setAutoReply requires approval', () async {
    final agent = ConsentAgent(mailbox: _mailbox());
    await expectLater(
      agent.setAutoReply(
        provider: MailProvider.microsoft,
        mailboxEmail: 'old@school.edu',
        newAddress: 'new@example.com',
        enabled: true,
        userApproved: false,
      ),
      throwsA(isA<AgentException>()),
    );
  });

  test('openChangeEmailPage rejects email in path', () async {
    final agent = ConsentAgent(mailbox: _mailbox(), openUrl: (_) async {});
    await expectLater(
      agent.openChangeEmailPage(host: 'example.com', path: '/x@y'),
      throwsA(isA<AgentException>()),
    );
  });

  test('openChangeEmailPage accepts a same-site page URL', () async {
    Uri? opened;
    final agent = ConsentAgent(
      mailbox: _mailbox(),
      openUrl: (uri) async => opened = uri,
    );
    await agent.openChangeEmailPage(
      host: 'nytimes.com',
      path: 'https://www.nytimes.com/account',
    );
    expect(opened, Uri.https('nytimes.com', '/account'));
  });

  test('readInventory returns a copy', () {
    final agent = ConsentAgent(mailbox: _mailbox());
    final run = MigrationRun(
      id: 'm1',
      oldEmail: 'a@b.com',
      newEmail: 'c@d.com',
      startedOn: DateTime.utc(2026, 1, 1),
      accounts: const [
        AccountItem(
          id: 'a0',
          name: 'Example',
          host: 'example.com',
          username: 'a@b.com',
        ),
      ],
    );
    final list = agent.readInventory(run);
    expect(list, hasLength(1));
    expect(identical(list, run.accounts), isFalse);
  });
}
