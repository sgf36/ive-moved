import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/models.dart';

void main() {
  test('same-site page URLs are not a path error', () {
    expect(
      pathProblemCode(
        'https://www.nytimes.com/account',
        host: 'nytimes.com',
      ),
      isNull,
    );
    expect(
      playbookPathOf(
        'https://www.nytimes.com/account',
        host: 'cooking.nytimes.com',
      ),
      '/account',
    );
    expect(
      pathProblemCode('nytimes.com/account', host: 'www.nytimes.com'),
      isNull,
    );
  });

  test('off-site URLs stay an error', () {
    expect(
      pathProblemCode(
        'https://example.com/account',
        host: 'nytimes.com',
      ),
      'offsite',
    );
  });

  test('bare paths still need a leading slash', () {
    expect(pathProblemCode('settings/email', host: 'nytimes.com'), 'slash');
    expect(pathProblemCode('/settings/email', host: 'nytimes.com'), isNull);
  });

  test('hidden flags round-trip on a move', () {
    final run = MigrationRun(
      id: 'm1',
      oldEmail: 'old@x.com',
      newEmail: 'new@x.com',
      startedOn: DateTime.utc(2026, 12, 1),
      accounts: const [
        AccountItem(
          id: 'a0',
          name: 'NYT',
          host: 'nytimes.com',
          username: 'old@x.com',
          hidden: true,
          vaultAlreadyUpdated: true,
        ),
      ],
      people: const [
        HumanSender(
          email: 'friend@gmail.com',
          displayName: 'Friend',
          messageCount: 2,
          hidden: true,
        ),
      ],
    );
    final loaded = decodeMoves(encodeMoves([run])).single;
    expect(loaded.visibleAccounts, isEmpty);
    expect(loaded.visiblePeople, isEmpty);
    expect(loaded.accounts.single.hidden, isTrue);
    expect(loaded.accounts.single.vaultAlreadyUpdated, isTrue);
    expect(loaded.people.single.hidden, isTrue);
    expect(loaded.recordedCount, 0);
  });
}
