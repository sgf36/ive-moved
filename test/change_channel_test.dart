import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/login/change_channel.dart';
import 'package:ive_moved/models.dart';

AccountItem _item({
  required String host,
  String username = 'old@x.com',
  ChangeChannel channel = ChangeChannel.unknown,
  String support = '',
  String source = '',
  bool notified = false,
  Outcome outcome = Outcome.unset,
}) {
  return AccountItem(
    id: host,
    name: host,
    host: host,
    username: username,
    changeChannel: channel,
    supportEmail: support,
    changeChannelSource: source,
    providerNotified: notified,
    outcome: outcome,
  );
}

void main() {
  test('consumer sites are website changes, not provider emails', () {
    expect(catalogHintForHost('cooking.nytimes.com')?.channel, ChangeChannel.web);
    expect(catalogHintForHost('github.com')?.channel, ChangeChannel.web);
    expect(catalogHintForHost('amazon.co.uk')?.channel, ChangeChannel.web);
    expect(catalogHintForHost('signin.apple.com')?.channel, ChangeChannel.web);
  });

  test('.edu and banks need a provider email', () {
    expect(catalogHintForHost('cornell.edu')?.channel, ChangeChannel.email);
    expect(catalogHintForHost('it.cornell.edu')?.channel, ChangeChannel.email);
    expect(catalogHintForHost('chase.com')?.channel, ChangeChannel.email);
    expect(catalogHintForHost('ox.ac.uk')?.channel, ChangeChannel.email);
  });

  test('unknown consumer-ish hosts stay unclassified', () {
    expect(catalogHintForHost('random-shop.example'), isNull);
  });

  test('applyCatalogHints fills only unknown rows', () {
    final accounts = applyCatalogHints(
      [
        _item(host: 'cooking.nytimes.com'),
        _item(host: 'cornell.edu'),
        _item(
          host: 'github.com',
          channel: ChangeChannel.email,
          source: changeChannelSourceUser,
        ),
      ],
      oldEmail: 'old@x.com',
      newEmail: 'new@x.com',
    );
    expect(accounts[0].changeChannel, ChangeChannel.web);
    expect(accounts[1].changeChannel, ChangeChannel.email);
    expect(accounts[1].supportEmail, 'support@cornell.edu');
    expect(accounts[2].changeChannel, ChangeChannel.email);
    expect(accounts[2].changeChannelSource, changeChannelSourceUser);
  });

  test('support email must be a role address on the same host', () {
    expect(
      supportEmailAllowed(
        email: 'support@cornell.edu',
        host: 'it.cornell.edu',
        oldEmail: 'old@x.com',
        newEmail: 'new@x.com',
      ),
      isTrue,
    );
    expect(
      supportEmailAllowed(
        email: 'old@x.com',
        host: 'cornell.edu',
        oldEmail: 'old@x.com',
        newEmail: 'new@x.com',
      ),
      isFalse,
    );
    expect(
      supportEmailAllowed(
        email: 'jane.doe@cornell.edu',
        host: 'cornell.edu',
        oldEmail: 'old@x.com',
        newEmail: 'new@x.com',
      ),
      isFalse,
    );
    expect(
      supportEmailAllowed(
        email: 'support@other.edu',
        host: 'cornell.edu',
        oldEmail: 'old@x.com',
        newEmail: 'new@x.com',
      ),
      isFalse,
    );
  });

  test('pending provider requests skip notified and website rows', () {
    final pending = pendingProviderAccounts([
      _item(host: 'cornell.edu', channel: ChangeChannel.email),
      _item(
        host: 'github.com',
        channel: ChangeChannel.web,
      ),
      _item(
        host: 'chase.com',
        channel: ChangeChannel.email,
        notified: true,
        outcome: Outcome.support,
      ),
    ]);
    expect(pending.map((a) => a.host), ['cornell.edu']);
  });

  test('playbook support result maps to email channel', () {
    expect(channelFromPlaybookResult('support'), ChangeChannel.email);
    expect(channelFromPlaybookResult('changed'), ChangeChannel.web);
    expect(channelFromPlaybookResult('impossible'), ChangeChannel.impossible);
  });

  test('change channel and support email persist on a login', () {
    final run = MigrationRun(
      id: 'm1',
      oldEmail: 'old@x.com',
      newEmail: 'new@x.com',
      startedOn: DateTime.utc(2026, 12, 1),
      accounts: [
        _item(
          host: 'cornell.edu',
          channel: ChangeChannel.email,
          support: 'support@cornell.edu',
          source: changeChannelSourceCatalog,
          notified: true,
          outcome: Outcome.support,
        ),
      ],
    );
    final round = decodeMoves(encodeMoves([run])).single.accounts.single;
    expect(round.changeChannel, ChangeChannel.email);
    expect(round.supportEmail, 'support@cornell.edu');
    expect(round.providerNotified, isTrue);
    expect(round.changeChannelSource, changeChannelSourceCatalog);
    expect(encodeMoves([run]), contains('support@cornell.edu'));
  });

  test('playbook card still omits support addresses', () {
    final card = _item(
      host: 'cornell.edu',
      channel: ChangeChannel.email,
      support: 'support@cornell.edu',
      outcome: Outcome.support,
    ).playbookCard();
    expect(jsonish(card), isNot(contains('@')));
    expect(card['result'], 'support');
  });
}

String jsonish(Map<String, Object> card) => card.values.map((v) => '$v').join(' ');
