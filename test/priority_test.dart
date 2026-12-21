import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/mail/inventory.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/priority.dart';
import 'package:ive_moved/vault_csv.dart';

void main() {
  const oldEmail = 'sgf36@cornell.edu';

  AccountItem account({
    required String id,
    required String host,
    String? username,
    DateTime? lastUsed,
    int mailHits = 0,
    Outcome outcome = Outcome.unset,
  }) {
    return AccountItem(
      id: id,
      name: host,
      host: host,
      username: username ?? oldEmail,
      lastUsed: lastUsed,
      mailHits: mailHits,
      outcome: outcome,
    );
  }

  test('mail activity ignores consumer inbox domains', () {
    final activity = activityFromCorrespondents(const [
      MailCorrespondent(
        email: 'friend@gmail.com',
        displayName: 'Friend',
        messageCount: 9,
      ),
      MailCorrespondent(
        email: 'hello@github.com',
        displayName: 'GitHub',
        messageCount: 4,
        lastSeen: null,
      ),
    ]);
    expect(activity.containsKey('gmail.com'), isFalse);
    expect(activity['github.com']?.messageCount, 4);
  });

  test('tabs map mail, recency, and other logins', () {
    final now = DateTime(2026, 12, 17);
    final groups = groupByPriority(
      [
        account(id: 'a1', host: 'github.com', mailHits: 5),
        account(
          id: 'a2',
          host: 'bbc.com',
          lastUsed: now.subtract(const Duration(days: 40)),
        ),
        account(id: 'a3', host: 'mystery.com'),
        account(
          id: 'a4',
          host: 'ancient.com',
          lastUsed: DateTime(2018),
        ),
        account(
          id: 'a5',
          host: 'other.com',
          username: 'someone@else.com',
        ),
      ],
      oldEmail,
      now: now,
    );
    expect(
      groups[PriorityBand.essential]!.map((item) => item.host),
      ['github.com'],
    );
    expect(
      groups[PriorityBand.important]!.map((item) => item.host),
      ['bbc.com'],
    );
    expect(
      groups[PriorityBand.judgment]!.map((item) => item.host),
      ['mystery.com'],
    );
    expect(
      groups[PriorityBand.optional]!.map((item) => item.host),
      ['ancient.com'],
    );
    expect(
      groups[PriorityBand.disregard]!.map((item) => item.host),
      ['other.com'],
    );
  });

  test('Firefox epoch last-used is parsed', () {
    final when = parseVaultTimestamp('1700000000000');
    expect(when, isNotNull);
    expect(when!.isUtc, isFalse);
  });

  test('vault CSV keeps timeLastUsed', () {
    const csv = 'url,username,password,timeLastUsed\n'
        'https://github.com,sgf36@cornell.edu,secret,1700000000000\n';
    final result = parseVaultCsv(csv);
    expect(result.ok, isTrue);
    expect(result.accounts.single.lastUsed, isNotNull);
  });

  test('saved mail activity re-ranks logins imported after the mail pass', () {
    final stamps = stampsFromActivity({
      'github.com': const HostActivity(messageCount: 4),
    });
    final run = MigrationRun(
      id: 'run-1',
      oldEmail: oldEmail,
      newEmail: 'sgf36@spencerfields.com',
      startedOn: DateTime.utc(2026, 12, 1),
      mailRead: true,
      mailActivity: stamps,
    );
    final restored = MigrationRun.fromJson(run.toJson());
    expect(restored.mailActivity['github.com']?.messageCount, 4);

    final ranked = applyMailActivity(
      [
        account(id: 'gh', host: 'github.com'),
        account(id: 'bbc', host: 'bbc.com'),
      ],
      activityFromMailStamps(restored.mailActivity),
    );
    expect(ranked.firstWhere((item) => item.host == 'github.com').mailHits, 4);
    expect(
      priorityBand(
        ranked.firstWhere((item) => item.host == 'github.com'),
        oldEmail,
        activity: activityFromMailStamps(restored.mailActivity),
      ),
      PriorityBand.essential,
    );
  });
}
