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
      loginHosts: const ['github.com', 'cornell.edu'],
      now: now,
    );
    expect(people.map((row) => row.email), ['friend@gmail.com']);
  });

  test('drops mailing lists, shops, and no-reply senders', () {
    final people = humanSendersFromCorrespondents(
      [
        person(
          email: 'info@icewear.is',
          name: 'Icewear of Iceland',
          count: 11,
          lastSeen: now,
        ),
        person(
          email: 'donotreply@email.sweetgreen.com',
          name: 'sweetgreen',
          count: 10,
          lastSeen: now,
        ),
        person(
          email: 'hello@mail.cointracker.io',
          name: 'hello@mail.cointracker.io',
          count: 8,
          lastSeen: now,
        ),
        person(
          email: 'editors@go.hotelmanagement.net',
          name: 'Hotel Management Daily News',
          count: 6,
          lastSeen: now,
        ),
        person(
          email: 'help@londonsockcompany.com',
          name: 'London Sock Company',
          count: 4,
          lastSeen: now,
        ),
        person(
          email: 'hello@takethesis.com',
          name: 'Thesis',
          count: 4,
          lastSeen: now,
        ),
        person(
          email: 'jane.doe@cornell.edu',
          name: 'Jane Doe',
          count: 5,
          lastSeen: now,
        ),
        person(email: 'mom@icloud.com', name: 'Mom', count: 3, lastSeen: now),
      ],
      oldEmail: 'sgf36@cornell.edu',
      newEmail: 'new@example.com',
      loginHosts: const ['cornell.edu', 'github.com'],
      now: now,
    );
    expect(people.map((row) => row.email), [
      'jane.doe@cornell.edu',
      'mom@icloud.com',
    ]);
    expect(humanImportance(people.first, now), HumanImportance.high);
  });

  test('drops no-reply, notify, and firm names; keeps first.last people', () {
    final people = humanSendersFromCorrespondents(
      [
        person(
          email: 'no_responder@notificaciones.renfe.es',
          name: 'Notificaciones Renfe',
          count: 1,
          lastSeen: now,
        ),
        person(
          email: 'developer-notify@tuya.com',
          name: 'Tuya Smart',
          count: 1,
          lastSeen: now,
        ),
        person(
          email: 'ramsey@cedarc.com',
          name: 'Cedar Capital Partners',
          count: 1,
          lastSeen: now,
        ),
        person(
          email: 'richard.huffaker@quo.com',
          name: 'Richard at Quo',
          count: 1,
          lastSeen: now,
        ),
      ],
      oldEmail: 'sgf36@cornell.edu',
      newEmail: 'new@example.com',
      now: now,
    );
    expect(people.map((row) => row.email), [
      'ramsey@cedarc.com',
      'richard.huffaker@quo.com',
    ]);
  });

  test('drops the 21 Dec Tell people commercial senders and keeps people', () {
    final people = humanSendersFromCorrespondents(
      [
        person(
          email: 'breakingnews@nytimes.com',
          name: 'The New York Times',
          count: 14,
          lastSeen: now,
        ),
        person(
          email: 'nytdirect@nytimes.com',
          name: 'The New York Times',
          count: 9,
          lastSeen: now,
        ),
        person(email: 'mcinfo@ups.com', name: 'UPS', count: 7, lastSeen: now),
        person(
          email: 'autoresponse@tfl.gov.uk',
          name: 'autoresponse@tfl.gov.uk',
          count: 6,
          lastSeen: now,
        ),
        person(
          email: 'exclusive@us.travelzoo.com',
          name: 'Travelzoo',
          count: 4,
          lastSeen: now,
        ),
        person(
          email: 'memberservices@clearme.com',
          name: 'CLEAR Member Services',
          count: 3,
          lastSeen: now,
        ),
        person(
          email: 'messages@business.cornell.edu',
          name: 'Cornell SC Johnson College of Business Alumni Affairs',
          count: 2,
          lastSeen: now,
        ),
        person(
          email: 'privilegeclub@loyalty.qatarairways.com',
          name: 'Qatar Airways Privilege Club',
          count: 2,
          lastSeen: now,
        ),
        person(
          email: 'hvseurope@hvs.com',
          name: 'HVS Europe',
          count: 2,
          lastSeen: now,
        ),
        person(
          email: 'romany@ramptonbaseley.co.uk',
          name: 'Romany Seale',
          count: 2,
          lastSeen: now,
        ),
        person(
          email: 'americanexpress@welcome.americanexpress.com',
          name: 'American Express',
          count: 2,
          lastSeen: now,
        ),
        person(
          email: 'jack@jackandjill.ai',
          name: 'Jack',
          count: 2,
          lastSeen: now,
        ),
        person(
          email: 'travelzoo@us.travelzoo.com',
          name: 'Christina-Travelzoo',
          count: 1,
          lastSeen: now,
        ),
        person(
          email: 'hvs@hvs.com',
          name: 'Rod Clough - HVS Americas',
          count: 1,
          lastSeen: now,
        ),
        person(
          email: 'warehousememberservices@costco.co.uk',
          name: 'Member Services',
          count: 1,
          lastSeen: now,
        ),
        person(
          email: 'customercare@costco.co.uk',
          name: 'Customer Care eComm UK',
          count: 1,
          lastSeen: now,
        ),
        person(
          email: 'bazaarvoice@costco.co.uk',
          name: 'Costco',
          count: 1,
          lastSeen: now,
        ),
        person(
          email: 'venmo@venmo.com',
          name: 'Venmo',
          count: 1,
          lastSeen: now,
        ),
        person(
          email: 'myhealth@h.uclahealth.org',
          name: 'UCLA Health',
          count: 1,
          lastSeen: now,
        ),
        person(
          email: 'crew@flightyapp.com',
          name: 'Flighty App',
          count: 1,
          lastSeen: now,
        ),
        person(
          email: 'greg@octopus.energy',
          name: 'Greg @ Octopus',
          count: 1,
          lastSeen: now,
        ),
        person(
          email: 'auto-confirm@amazon.co.uk',
          name: 'Amazon.co.uk',
          count: 1,
          lastSeen: now,
        ),
        person(
          email: 'blindspot@ground-news.com',
          name: 'Ground News',
          count: 1,
          lastSeen: now,
        ),
        person(
          email: 'internationalaad@alumni.mail.cornell.edu',
          name: 'Cornell International Alumni Relations',
          count: 1,
          lastSeen: now,
        ),
        person(
          email: 'administration@m.cornell.edu',
          name: 'Cornell Leadership',
          count: 1,
          lastSeen: now,
        ),
        person(
          email: 'auto-confirm@amazon.com',
          name: 'Amazon.com',
          count: 1,
          lastSeen: now,
        ),
      ],
      oldEmail: 'sgf36@cornell.edu',
      newEmail: 'sgf36@spencerfields.com',
      now: now,
    );
    expect(people.map((row) => row.email), [
      'romany@ramptonbaseley.co.uk',
      'jack@jackandjill.ai',
      'greg@octopus.energy',
    ]);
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
        HumanSender(
          email: 'often@outlook.com',
          displayName: '',
          messageCount: 1,
          notified: true,
        ),
      ],
      now: now,
    );
    expect(people.first.email, 'often@outlook.com');
    expect(people.first.notified, isTrue);
    expect(humanImportance(people.first, now), HumanImportance.high);
    expect(people.last.notified, isFalse);
  });

  test('hidden people stay dropped on a later mail pass', () {
    final now = DateTime.utc(2026, 12, 21);
    final people = humanSendersFromCorrespondents(
      [
        person(
          email: 'quiet@icloud.com',
          count: 3,
          lastSeen: now.subtract(const Duration(days: 2)),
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
        HumanSender(
          email: 'often@outlook.com',
          displayName: 'Pat',
          messageCount: 1,
          hidden: true,
        ),
      ],
      now: now,
    );
    expect(
      people.where((row) => !row.hidden).map((row) => row.email),
      ['quiet@icloud.com'],
    );
    expect(
      people.where((row) => row.hidden).map((row) => row.email),
      ['often@outlook.com'],
    );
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
      sendFromEmail: 'old@work.example',
      peopleSourceEmails: const ['old@work.example'],
    );
    final round = decodeMoves(encodeMoves([run])).single;
    expect(round.accounts.single.host, 'github.com');
    expect(round.people.single.email, 'friend@gmail.com');
    expect(round.people.single.notified, isTrue);
    expect(round.sendFromEmail, 'old@work.example');
    expect(round.peopleSourceEmails, ['old@work.example']);
    expect(round.alreadyForwards, isNull);
    expect(round.mailRead, isFalse);
  });

  test('alreadyForwards persists on a move', () {
    final run = MigrationRun(
      id: 'm1',
      oldEmail: 'old@x.com',
      newEmail: 'new@x.com',
      startedOn: DateTime.utc(2026, 12, 1),
      alreadyForwards: true,
    );
    expect(decodeMoves(encodeMoves([run])).single.alreadyForwards, isTrue);
    final off = run.copyWith(alreadyForwards: false);
    expect(decodeMoves(encodeMoves([off])).single.alreadyForwards, isFalse);
  });

  test('restartSetup keeps the move and clears setup progress', () {
    final run = MigrationRun(
      id: 'm1',
      oldEmail: 'old@x.com',
      newEmail: 'new@x.com',
      startedOn: DateTime.utc(2026, 12, 1),
      mailRead: true,
      alreadyForwards: true,
      sendFromEmail: 'old@x.com',
      peopleSourceEmails: const ['old@x.com'],
      mailboxAliases: const {'alias@x.com': 'arriving'},
      outlookEmails: const ['old@x.com'],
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
        ),
      ],
    );
    final fresh = run.restartSetup();
    expect(fresh.id, 'm1');
    expect(fresh.oldEmail, 'old@x.com');
    expect(fresh.newEmail, 'new@x.com');
    expect(fresh.startedOn, DateTime.utc(2026, 12, 1));
    expect(fresh.accounts, isEmpty);
    expect(fresh.people, isEmpty);
    expect(fresh.mailRead, isFalse);
    expect(fresh.alreadyForwards, isNull);
    expect(fresh.sendFromEmail, isNull);
    expect(fresh.peopleSourceEmails, isEmpty);
    expect(fresh.mailboxAliases, isEmpty);
    expect(fresh.outlookEmails, isEmpty);
    expect(decodeMoves(encodeMoves([fresh])).single.mailRead, isFalse);
  });

  test('job completion times persist on a move', () {
    final when = DateTime.utc(2026, 12, 21, 18, 8);
    final run = MigrationRun(
      id: 'm1',
      oldEmail: 'old@x.com',
      newEmail: 'new@x.com',
      startedOn: DateTime.utc(2026, 12, 1),
      mailRead: true,
    ).markJobDone('mailRead', when);
    final loaded = decodeMoves(encodeMoves([run])).single;
    expect(loaded.jobCompletedAt['mailRead']!.toUtc(), when);
    expect(run.restartSetup().jobCompletedAt, isEmpty);
    final local = formatDayTime(when, 'en_US');
    expect(local, contains('2026'));
    expect(local.toLowerCase(), contains('m'));
  });

  test('send defaults to the leaving address', () {
    expect(
      preferredSendEmail(
        choices: const ['spencer@spencerfields.com', 'sgf36@cornell.edu'],
        oldEmail: 'sgf36@cornell.edu',
        remembered: 'spencer@spencerfields.com',
        aliases: const {'spencer@spencerfields.com': 'arriving'},
      ),
      'sgf36@cornell.edu',
    );
    expect(
      preferredSendEmail(
        choices: const ['alias-old@example.com', 'new@example.com'],
        oldEmail: 'old@example.com',
        aliases: const {'alias-old@example.com': 'leaving'},
      ),
      'alias-old@example.com',
    );
    expect(safeReplyToAddress('new@example.com'), 'new@example.com');
    expect(safeReplyToAddress('bad\nreply@example.com'), isNull);
  });

  test('provider draft wording persists on a move', () {
    final run = MigrationRun(
      id: 'm1',
      oldEmail: 'old@x.com',
      newEmail: 'new@x.com',
      startedOn: DateTime.utc(2026, 12, 1),
      providerDraftSubject: 'Login email change for {host}',
      providerDraftBody: 'Please change {old} to {new}.',
    );
    final loaded = decodeMoves(encodeMoves([run])).single;
    expect(loaded.providerDraftSubject, 'Login email change for {host}');
    expect(loaded.providerDraftBody, 'Please change {old} to {new}.');
    expect(
      fillProviderDraftTemplate(
        loaded.providerDraftBody!,
        host: 'cornell.edu',
        oldEmail: 'old@x.com',
        newEmail: 'new@x.com',
        username: 'old@x.com',
      ),
      'Please change old@x.com to new@x.com.',
    );
  });

  test('mailRead persists on a move', () {
    final run = MigrationRun(
      id: 'm1',
      oldEmail: 'old@x.com',
      newEmail: 'new@x.com',
      startedOn: DateTime.utc(2026, 12, 1),
      mailRead: true,
    );
    expect(decodeMoves(encodeMoves([run])).single.mailRead, isTrue);
  });

  test('mailboxAliases persist on a move', () {
    final run = MigrationRun(
      id: 'm1',
      oldEmail: 'old@x.com',
      newEmail: 'new@x.com',
      startedOn: DateTime.utc(2026, 12, 1),
      mailboxAliases: const {'spencer@x.com': 'arriving'},
    );
    expect(decodeMoves(encodeMoves([run])).single.mailboxAliases, {
      'spencer@x.com': 'arriving',
    });
  });

  test('outlookEmails persist on a move', () {
    final run = MigrationRun(
      id: 'm1',
      oldEmail: 'sgf36@cornell.edu',
      newEmail: 'sgf36@spencerfields.com',
      startedOn: DateTime.utc(2026, 12, 1),
      outlookEmails: const ['sgf36@cornell.edu'],
    );
    expect(decodeMoves(encodeMoves([run])).single.outlookEmails, [
      'sgf36@cornell.edu',
    ]);
  });
}
