import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/mail/human_senders.dart';
import 'package:ive_moved/mail/inventory.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/priority.dart';

void main() {
  final now = DateTime(2026, 12, 21);

  MailCorrespondent person({
    required String email,
    int count = 1,
    DateTime? lastSeen,
    String? name,
  }) {
    return MailCorrespondent(
      email: email,
      displayName: name ?? email,
      messageCount: count,
      lastSeen: lastSeen,
    );
  }

  test('keeps personal-domain people and drops login hosts', () {
    final people = humanSendersFromCorrespondents(
      [
        person(email: 'friend@gmail.com', count: 9, lastSeen: now),
        person(email: 'hello@github.com', count: 4, lastSeen: now),
        person(email: 'noreply@shop.com', count: 12, lastSeen: now),
        person(email: 'me@oldmail.example', count: 2, lastSeen: now),
      ],
      oldEmail: 'me@oldmail.example',
      newEmail: 'me@newmail.example',
      loginHosts: const ['github.com'],
      now: now,
    );
    expect(people.map((row) => row.email), ['friend@gmail.com']);
  });

  test('login ranking still ignores consumer inbox domains', () {
    final activity = activityFromCorrespondents([
      person(email: 'friend@gmail.com', count: 9),
      person(email: 'hello@github.com', count: 4),
    ]);
    expect(activity.containsKey('gmail.com'), isFalse);
    expect(activity['github.com']?.messageCount, 4);
  });

  test('ranks frequent recent senders first and remembers notified', () {
    final people = humanSendersFromCorrespondents(
      [
        person(
          email: 'quiet@icloud.com',
          count: 1,
          lastSeen: now.subtract(const Duration(days: 400)),
        ),
        person(
          email: 'often@outlook.com',
          count: 6,
          lastSeen: now.subtract(const Duration(days: 3)),
        ),
      ],
      oldEmail: 'me@oldmail.example',
      newEmail: 'me@newmail.example',
      previouslyNotified: const [
        HumanSender(email: 'often@outlook.com', displayName: '', messageCount: 1, notified: true),
      ],
      now: now,
    );
    expect(people.first.email, 'often@outlook.com');
    expect(people.first.notified, isTrue);
    expect(humanImportance(people.first, now), HumanImportance.high);
    expect(people.last.notified, isFalse);
  });

  test('people persist on a move without touching accounts', () {
    final run = MigrationRun(
      id: 'm1',
      oldEmail: 'old@x.com',
      newEmail: 'new@x.com',
      startedOn: DateTime.utc(2026, 12, 1),
      accounts: const [
        AccountItem(
          id: 'a0',
          name: 'GitHub',
          host: 'github.com',
          username: 'old@x.com',
        ),
      ],
      people: const [
        HumanSender(
          email: 'friend@gmail.com',
          displayName: 'Friend',
          messageCount: 4,
          notified: true,
        ),
      ],
    );
    final round = decodeMoves(encodeMoves([run])).single;
    expect(round.accounts.single.host, 'github.com');
    expect(round.people.single.email, 'friend@gmail.com');
    expect(round.people.single.notified, isTrue);
  });
}
