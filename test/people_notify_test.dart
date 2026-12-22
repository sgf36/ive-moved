import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/login/change_channel.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/pages/run_page.dart';
import 'package:ive_moved/work_progress.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

void main() {
  testWidgets('Setup is the first surface; Logins and Tell people do not re-read mail',
      (tester) async {
    HumanSender? notified;
    tester.view.physicalSize = const Size(1240, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final run = MigrationRun(
      id: 'run-1',
      oldEmail: 'old@example.com',
      newEmail: 'new@example.com',
      startedOn: DateTime.utc(2026, 12, 1),
      mailRead: true,
      accounts: const [
        AccountItem(
          id: 'gh',
          name: 'GitHub',
          host: 'github.com',
          username: 'old@example.com',
        ),
      ],
      people: const [
        HumanSender(
          email: 'friend@gmail.com',
          displayName: 'Alex Friend',
          messageCount: 5,
        ),
      ],
    );

    await tester.pumpWidget(
      _wrap(
        RunPage(
          run: run,
          today: DateTime.utc(2026, 12, 21),
          note: null,
          error: null,
          onImport: (_) async {},
          onOpen: (_) {},
          onRemove: () {},
          mailboxConnected: true,
          canSendNotices: true,
          onRankFromMailbox: () async {},
          onRankFromOutlookDesktop: () async {},
          onNotifyPerson: (person) async => notified = person,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('run-setup-surface')), findsNothing);
    expect(find.byKey(const Key('run-people-surface')), findsNothing);
    expect(find.text('Alex Friend'), findsNothing);
    expect(find.text('Find people from recent mail'), findsNothing);
    expect(find.text('Rank by recent mail'), findsNothing);

    await tester.tap(find.byKey(const Key('run-surface-people')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('run-people-surface')), findsOneWidget);
    expect(find.byKey(const Key('run-setup-surface')), findsNothing);
    expect(find.text('How telling people works'), findsOneWidget);
    expect(find.text('Change each important login'), findsNothing);
    expect(find.text('Find people from recent mail'), findsNothing);
    expect(find.text('Alex Friend'), findsOneWidget);
    expect(find.textContaining('github.com'), findsNothing);
    expect(find.byKey(const Key('run-people-outlook')), findsNothing);

    await tester.tap(find.text('Notify'));
    await tester.pumpAndSettle();
    expect(notified?.email, 'friend@gmail.com');
  });

  testWidgets('incomplete setup opens on Setup, not Logins', (tester) async {
    tester.view.physicalSize = const Size(1240, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final run = MigrationRun(
      id: 'run-1',
      oldEmail: 'old@example.com',
      newEmail: 'new@example.com',
      startedOn: DateTime.utc(2026, 12, 1),
    );

    await tester.pumpWidget(
      _wrap(
        RunPage(
          run: run,
          today: DateTime.utc(2026, 12, 21),
          note: null,
          error: null,
          onImport: (_) async {},
          onOpen: (_) {},
          onRemove: () {},
          mailboxConnected: true,
          onRankFromMailbox: () async {},
          onRankFromOutlookDesktop: () async {},
          onOpenMailbox: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('run-setup-surface')), findsOneWidget);
    expect(find.text('How setup works'), findsOneWidget);
    expect(find.text('Read mail'), findsOneWidget);
    expect(find.textContaining('Leaving  old@example.com'), findsOneWidget);
    expect(find.textContaining('Arriving  new@example.com'), findsOneWidget);
    expect(find.text('Connect old and new inboxes'), findsOneWidget);
    expect(find.text('Find people from recent mail'), findsNothing);

    await tester.tap(find.byKey(const Key('run-surface-people')));
    await tester.pumpAndSettle();
    expect(find.text('Read mail in Setup first. Tell people fills from that pass.'), findsWidgets);
  });

  testWidgets('names the mailbox the people list was read from', (tester) async {
    tester.view.physicalSize = const Size(1240, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final run = MigrationRun(
      id: 'run-1',
      oldEmail: 'sgf36@cornell.edu',
      newEmail: 'new@example.com',
      startedOn: DateTime.utc(2026, 12, 1),
      mailRead: true,
      peopleSourceEmails: const ['sgf36@cornell.edu'],
      people: const [
        HumanSender(
          email: 'jane.doe@cornell.edu',
          displayName: 'Jane Doe',
          messageCount: 5,
        ),
      ],
    );

    await tester.pumpWidget(
      _wrap(
        RunPage(
          run: run,
          today: DateTime.utc(2026, 12, 21),
          note: null,
          error: null,
          onImport: (_) async {},
          onOpen: (_) {},
          onRemove: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('run-surface-people')));
    await tester.pumpAndSettle();
    expect(find.text('Read from sgf36@cornell.edu.'), findsOneWidget);
  });

  testWidgets('forwarded-header labels live on Setup, not Tell people',
      (tester) async {
    tester.view.physicalSize = const Size(1240, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final run = MigrationRun(
      id: 'run-1',
      oldEmail: 'old@example.com',
      newEmail: 'new@example.com',
      startedOn: DateTime.utc(2026, 12, 1),
      alreadyForwards: true,
      accounts: const [
        AccountItem(
          id: 'gh',
          name: 'GitHub',
          host: 'github.com',
          username: 'old@example.com',
        ),
      ],
    );

    await tester.pumpWidget(
      _wrap(
        RunPage(
          run: run,
          today: DateTime.utc(2026, 12, 21),
          note: null,
          error: null,
          onImport: (_) async {},
          onOpen: (_) {},
          onRemove: () {},
          mailboxConnected: true,
          connectedMailboxEmails: const ['old@example.com'],
          onRankFromMailbox: () async {},
          onSetAlreadyForwards: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('run-setup-surface')), findsOneWidget);
    expect(find.text('Read mail'), findsOneWidget);
    expect(find.text('Read forwarded-mail headers'), findsNothing);
    expect(find.text('Read forwarded Outlook headers'), findsNothing);
    expect(find.text('Yes, it already forwards'), findsNothing);
    expect(find.text('You already said mail forwards to the new address.'), findsOneWidget);
    expect(
      find.textContaining('Because forwarding is already on'),
      findsWidgets,
    );
    expect(find.text('Rank logins from forwarded headers'), findsNothing);

    await tester.tap(find.byKey(const Key('run-surface-people')));
    await tester.pumpAndSettle();
    expect(find.text('Find people from forwarded headers'), findsNothing);
    expect(find.text('Find people from recent mail'), findsNothing);
  });

  testWidgets('asks whether a mismatched connected mailbox is an alias',
      (tester) async {
    tester.view.physicalSize = const Size(1240, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    String? role;
    final run = MigrationRun(
      id: 'run-1',
      oldEmail: 'sgf36@cornell.edu',
      newEmail: 'sgf36@spencerfields.com',
      startedOn: DateTime.utc(2026, 12, 1),
      alreadyForwards: true,
    );

    await tester.pumpWidget(
      _wrap(
        RunPage(
          run: run,
          today: DateTime.utc(2026, 12, 21),
          note: null,
          error: null,
          onImport: (_) async {},
          onOpen: (_) {},
          onRemove: () {},
          mailboxConnected: true,
          connectedMailboxEmails: const ['spencer@spencerfields.com'],
          onRankFromMailbox: () async {},
          onOpenMailbox: () {},
          onSetMailboxAlias: (connected, next) {
            role = next;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Is this an alias?'), findsOneWidget);
    expect(
      find.textContaining('spencer@spencerfields.com is connected'),
      findsOneWidget,
    );
    expect(
      find.textContaining('same domain as sgf36@spencerfields.com'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('run-setup-read-mail')), findsNothing);
    expect(
      find.textContaining('Say whether the connected mailbox is an alias'),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const Key('mailbox-alias-arriving-spencer@spencerfields.com')),
    );
    await tester.pump();
    expect(role, 'arriving');
  });

  testWidgets('confirmed arriving alias covers the new address and allows Read mail',
      (tester) async {
    tester.view.physicalSize = const Size(1240, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final run = MigrationRun(
      id: 'run-1',
      oldEmail: 'sgf36@cornell.edu',
      newEmail: 'sgf36@spencerfields.com',
      startedOn: DateTime.utc(2026, 12, 1),
      alreadyForwards: true,
      mailboxAliases: const {'spencer@spencerfields.com': 'arriving'},
    );

    await tester.pumpWidget(
      _wrap(
        RunPage(
          run: run,
          today: DateTime.utc(2026, 12, 21),
          note: null,
          error: null,
          onImport: (_) async {},
          onOpen: (_) {},
          onRemove: () {},
          mailboxConnected: true,
          connectedMailboxEmails: const ['spencer@spencerfields.com'],
          onRankFromMailbox: () async {},
          onOpenMailbox: () {},
          onSetMailboxAlias: (connected, next) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('spencer@spencerfields.com is an alias of the new address.'),
      findsOneWidget,
    );
    expect(find.text('Arriving  sgf36@spencerfields.com'), findsOneWidget);
    expect(find.text('Connected'), findsWidgets);
    expect(find.byKey(const Key('run-setup-read-mail')), findsOneWidget);
  });

  testWidgets('stays on Setup when leaving is still uncovered after mail read',
      (tester) async {
    tester.view.physicalSize = const Size(1240, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final run = MigrationRun(
      id: 'run-1',
      oldEmail: 'sgf36@cornell.edu',
      newEmail: 'sgf36@spencerfields.com',
      startedOn: DateTime.utc(2026, 12, 1),
      alreadyForwards: true,
      mailRead: true,
      mailboxAliases: const {'spencer@spencerfields.com': 'arriving'},
      accounts: const [
        AccountItem(
          id: 'gh',
          name: 'GitHub',
          host: 'github.com',
          username: 'sgf36@cornell.edu',
        ),
      ],
    );

    await tester.pumpWidget(
      _wrap(
        RunPage(
          run: run,
          today: DateTime.utc(2026, 12, 21),
          note: null,
          error: null,
          onImport: (_) async {},
          onOpen: (_) {},
          onRemove: () {},
          mailboxConnected: true,
          connectedMailboxEmails: const ['spencer@spencerfields.com'],
          onRankFromMailbox: () async {},
          onOpenMailbox: () {},
          onSetMailboxAlias: (connected, next) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('run-setup-surface')), findsOneWidget);
    expect(find.text('Not connected yet'), findsOneWidget);
    expect(find.text('Connect old and new inboxes'), findsOneWidget);
  });

  testWidgets('Outlook Desktop inbox covers leaving on Setup after COM import',
      (tester) async {
    tester.view.physicalSize = const Size(1240, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final run = MigrationRun(
      id: 'run-1',
      oldEmail: 'sgf36@cornell.edu',
      newEmail: 'sgf36@spencerfields.com',
      startedOn: DateTime.utc(2026, 12, 1),
      alreadyForwards: true,
      mailRead: true,
      mailboxAliases: const {'spencer@spencerfields.com': 'arriving'},
      outlookEmails: const ['sgf36@cornell.edu'],
      accounts: const [
        AccountItem(
          id: 'gh',
          name: 'GitHub',
          host: 'github.com',
          username: 'sgf36@cornell.edu',
        ),
      ],
    );

    await tester.pumpWidget(
      _wrap(
        RunPage(
          run: run,
          today: DateTime.utc(2026, 12, 21),
          note: null,
          error: null,
          onImport: (_) async {},
          onOpen: (_) {},
          onRemove: () {},
          mailboxConnected: true,
          connectedMailboxEmails: const [
            'spencer@spencerfields.com',
            'sgf36@cornell.edu',
          ],
          resumeOnSetup: true,
          onRankFromMailbox: () async {},
          onOpenMailbox: () {},
          onSetMailboxAlias: (connected, next) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('run-setup-surface')), findsOneWidget);
    expect(find.text('Not connected yet'), findsNothing);
    expect(find.text('Connected'), findsNWidgets(2));
    expect(find.text('Connect old and new inboxes'), findsNothing);
  });

  testWidgets('Logins lists provider-email logins and drafts them in bulk',
      (tester) async {
    tester.view.physicalSize = const Size(1240, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var findCalled = false;
    List<AccountItem>? drafted;
    final run = MigrationRun(
      id: 'run-1',
      oldEmail: 'old@example.com',
      newEmail: 'new@example.com',
      startedOn: DateTime.utc(2026, 12, 1),
      mailRead: true,
      accounts: const [
        AccountItem(
          id: 'nyt',
          name: 'NYT Cooking',
          host: 'cooking.nytimes.com',
          username: 'old@example.com',
          changeChannel: ChangeChannel.web,
          changeChannelSource: changeChannelSourceCatalog,
        ),
        AccountItem(
          id: 'cu',
          name: 'Cornell',
          host: 'cornell.edu',
          username: 'old@example.com',
          changeChannel: ChangeChannel.email,
          supportEmail: 'support@cornell.edu',
          changeChannelSource: changeChannelSourceCatalog,
        ),
      ],
    );

    await tester.pumpWidget(
      _wrap(
        RunPage(
          run: run,
          today: DateTime.utc(2026, 12, 21),
          note: null,
          error: null,
          onImport: (_) async {},
          onOpen: (_) {},
          onRemove: () {},
          mailboxConnected: true,
          connectedMailboxEmails: const [
            'old@example.com',
            'new@example.com',
          ],
          canSendNotices: true,
          onFindProviderEmails: () async => findCalled = true,
          onDraftProviderEmails: (selected) async => drafted = selected,
          onSendProviderEmails: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('run-provider-ask')), findsOneWidget);
    expect(find.text('Ask providers'), findsOneWidget);
    expect(find.text('Cornell'), findsWidgets);
    expect(find.text('support@cornell.edu'), findsOneWidget);
    expect(find.text('1 of 1 checked'), findsOneWidget);
    expect(find.textContaining('Tell people'), findsWidgets);

    await tester.tap(find.byKey(const Key('provider-ask-find')));
    await tester.pumpAndSettle();
    expect(findCalled, isTrue);

    await tester.tap(find.byKey(const Key('provider-ask-draft')));
    await tester.pumpAndSettle();
    expect(drafted, isNotNull);
    expect(drafted!.single.host, 'cornell.edu');
  });

  testWidgets('Setup offers restart from clean', (tester) async {
    tester.view.physicalSize = const Size(1240, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var restarted = false;
    final run = MigrationRun(
      id: 'run-1',
      oldEmail: 'old@example.com',
      newEmail: 'new@example.com',
      startedOn: DateTime.utc(2026, 12, 1),
      mailRead: true,
      accounts: const [
        AccountItem(
          id: 'gh',
          name: 'GitHub',
          host: 'github.com',
          username: 'old@example.com',
        ),
      ],
    );

    await tester.pumpWidget(
      _wrap(
        RunPage(
          run: run,
          today: DateTime.utc(2026, 12, 21),
          note: null,
          error: null,
          onImport: (_) async {},
          onOpen: (_) {},
          onRemove: () {},
          onRestartSetup: () => restarted = true,
          mailboxConnected: true,
          connectedMailboxEmails: const [
            'old@example.com',
            'new@example.com',
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('run-surface-setup')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('run-setup-restart')));
    expect(find.text('Restart setup from clean'), findsOneWidget);
    await tester.tap(find.byKey(const Key('run-setup-restart')));
    await tester.pumpAndSettle();
    expect(restarted, isTrue);
  });

  testWidgets('Setup puts vault import before connect and Read mail',
      (tester) async {
    tester.view.physicalSize = const Size(1240, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final run = MigrationRun(
      id: 'run-1',
      oldEmail: 'old@example.com',
      newEmail: 'new@example.com',
      startedOn: DateTime.utc(2026, 12, 1),
    );

    await tester.pumpWidget(
      _wrap(
        RunPage(
          run: run,
          today: DateTime.utc(2026, 12, 21),
          note: null,
          error: null,
          onImport: (_) async {},
          onOpen: (_) {},
          onRemove: () {},
          mailboxConnected: true,
          connectedMailboxEmails: const [
            'old@example.com',
            'new@example.com',
          ],
          onRankFromMailbox: () async {},
          onOpenMailbox: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    final importY =
        tester.getTopLeft(find.byKey(const Key('run-setup-import'))).dy;
    final connectY =
        tester.getTopLeft(find.byKey(const Key('run-priority-coach'))).dy;
    final readY =
        tester.getTopLeft(find.byKey(const Key('run-setup-read-card'))).dy;
    expect(importY, lessThan(connectY));
    expect(connectY, lessThan(readY));
    expect(find.text('Bring in saved logins first so Read mail can rank them. Tell people still fills from that pass.'), findsOneWidget);
  });

  testWidgets('Ask providers lists every pending login, not a dozen',
      (tester) async {
    tester.view.physicalSize = const Size(1240, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final run = MigrationRun(
      id: 'run-1',
      oldEmail: 'old@example.com',
      newEmail: 'new@example.com',
      startedOn: DateTime.utc(2026, 12, 1),
      mailRead: true,
      mailActivity: const {
        'bank.example': MailHostActivity(messageCount: 3),
      },
      accounts: [
        for (var i = 0; i < 15; i++)
          AccountItem(
            id: 'p$i',
            name: 'Provider $i',
            host: 'provider$i.example',
            username: 'old@example.com',
            changeChannel: ChangeChannel.email,
            supportEmail: 'support@provider$i.example',
            changeChannelSource: changeChannelSourceCatalog,
            mailHits: 3,
          ),
      ],
    );

    await tester.pumpWidget(
      _wrap(
        RunPage(
          run: run,
          today: DateTime.utc(2026, 12, 21),
          note: null,
          error: null,
          onImport: (_) async {},
          onOpen: (_) {},
          onRemove: () {},
          mailboxConnected: true,
          connectedMailboxEmails: const [
            'old@example.com',
            'new@example.com',
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('run-provider-ask')), findsOneWidget);
    expect(find.byKey(const Key('provider-ask-search')), findsOneWidget);
    expect(find.byKey(const Key('provider-ask-list')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('provider-ask-list'))).height,
      lessThanOrEqualTo(400),
    );
    expect(find.byKey(const Key('provider-ask-draft')), findsOneWidget);
    expect(find.byKey(const Key('provider-ask-send')), findsOneWidget);
    expect(find.byKey(const Key('provider-ask-toggle-all')), findsOneWidget);
    expect(find.text('Deselect all'), findsOneWidget);
    for (var i = 0; i < 15; i++) {
      expect(find.byKey(Key('provider-ask-p$i')), findsOneWidget);
    }
    await tester.tap(find.byKey(const Key('provider-ask-toggle-all')));
    await tester.pumpAndSettle();
    expect(find.text('Select all pending'), findsOneWidget);
    await tester.tap(find.byKey(const Key('provider-ask-toggle-all')));
    await tester.pumpAndSettle();
    expect(find.text('Deselect all'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('provider-ask-search')), 'Provider 14');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('provider-ask-p14')), findsOneWidget);
    expect(find.byKey(const Key('provider-ask-p0')), findsNothing);
    expect(find.byKey(const Key('search-clear')), findsOneWidget);
    await tester.tap(find.byKey(const Key('search-clear')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('provider-ask-p0')), findsOneWidget);
  });

  testWidgets('Logins and Tell people search by account or person',
      (tester) async {
    tester.view.physicalSize = const Size(1240, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final run = MigrationRun(
      id: 'run-1',
      oldEmail: 'old@example.com',
      newEmail: 'new@example.com',
      startedOn: DateTime.utc(2026, 12, 1),
      mailRead: true,
      mailActivity: const {
        'github.com': MailHostActivity(messageCount: 4),
      },
      accounts: [
        const AccountItem(
          id: 'gh',
          name: 'GitHub',
          host: 'github.com',
          username: 'old@example.com',
          mailHits: 4,
        ),
        AccountItem(
          id: 'bbc',
          name: 'BBC',
          host: 'bbc.com',
          username: 'old@example.com',
          mailHits: 1,
          lastUsed: DateTime.utc(2026, 12, 17),
        ),
      ],
      people: const [
        HumanSender(
          email: 'alex.friend@gmail.com',
          displayName: 'Alex Friend',
          messageCount: 5,
        ),
        HumanSender(
          email: 'sam.cole@example.net',
          displayName: 'Sam Cole',
          messageCount: 2,
        ),
      ],
    );

    await tester.pumpWidget(
      _wrap(
        RunPage(
          run: run,
          today: DateTime.utc(2026, 12, 21),
          note: null,
          error: null,
          onImport: (_) async {},
          onOpen: (_) {},
          onRemove: () {},
          mailboxConnected: true,
          connectedMailboxEmails: const [
            'old@example.com',
            'new@example.com',
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('run-logins-search')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('run-logins-search')), 'bbc');
    await tester.pumpAndSettle();
    expect(find.text('BBC'), findsWidgets);
    expect(find.text('GitHub'), findsNothing);
    expect(find.textContaining('Important'), findsWidgets);
    expect(find.textContaining('Last used'), findsWidgets);
    expect(find.byKey(const Key('search-clear')), findsOneWidget);
    await tester.tap(find.byKey(const Key('search-clear')));
    await tester.pumpAndSettle();
    expect(find.text('GitHub'), findsWidgets);

    await tester.tap(find.byKey(const Key('run-surface-people')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('run-people-search')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('run-people-search')), 'Sam');
    await tester.pumpAndSettle();
    expect(find.text('Sam Cole'), findsOneWidget);
    expect(find.text('Alex Friend'), findsNothing);
    expect(find.byKey(const Key('search-clear')), findsOneWidget);
    await tester.tap(find.byKey(const Key('search-clear')));
    await tester.pumpAndSettle();
    expect(find.text('Alex Friend'), findsOneWidget);
  });

  testWidgets('Read mail shows a live progress bar', (tester) async {
    tester.view.physicalSize = const Size(1240, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final run = MigrationRun(
      id: 'run-1',
      oldEmail: 'old@example.com',
      newEmail: 'new@example.com',
      startedOn: DateTime.utc(2026, 12, 1),
      alreadyForwards: true,
      mailRead: true,
    );

    await tester.pumpWidget(
      _wrap(
        RunPage(
          run: run,
          today: DateTime.utc(2026, 12, 21),
          note: null,
          error: null,
          onImport: (_) async {},
          onOpen: (_) {},
          onRemove: () {},
          mailboxConnected: true,
          rankingBusy: true,
          workProgress: const WorkTick(
            phase: WorkPhase.readingHeaders,
            mailbox: 'new@example.com',
            done: 340,
            total: 1500,
            mailboxIndex: 1,
            mailboxTotal: 2,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('work-progress')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('run-setup-read-card')),
        matching: find.byKey(const Key('work-progress')),
      ),
      findsOneWidget,
    );
    expect(
      find.text('Reading forwarded-mail headers in new@example.com…'),
      findsOneWidget,
    );
    expect(find.text('340 of 1500'), findsOneWidget);
    expect(find.text('Mailbox 1 of 2'), findsOneWidget);
    expect(
      find.text('Mail has been read. Logins and Tell people are filled from that pass.'),
      findsNothing,
    );
    expect(
      find.text(
        'This pass is still running. The last result stays until it finishes.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('run-setup-go-logins')), findsNothing);
  });

  testWidgets('logins and people rows can be removed with the red circle',
      (tester) async {
    tester.view.physicalSize = const Size(1240, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    AccountItem? removedLogin;
    HumanSender? removedPerson;
    AccountItem? alreadyChanged;

    final run = MigrationRun(
      id: 'run-1',
      oldEmail: 'old@example.com',
      newEmail: 'new@example.com',
      startedOn: DateTime.utc(2026, 12, 1),
      mailRead: true,
      accounts: const [
        AccountItem(
          id: 'gh',
          name: 'GitHub',
          host: 'github.com',
          username: 'old@example.com',
        ),
      ],
      people: const [
        HumanSender(
          email: 'friend@gmail.com',
          displayName: 'Alex Friend',
          messageCount: 5,
        ),
      ],
    );

    await tester.pumpWidget(
      _wrap(
        RunPage(
          run: run,
          today: DateTime.utc(2026, 12, 21),
          note: null,
          error: null,
          onImport: (_) async {},
          onOpen: (_) {},
          onRemove: () {},
          onRemoveAccount: (account) => removedLogin = account,
          onRemovePerson: (person) => removedPerson = person,
          onMarkAlreadyChanged: (account, value) {
            if (value) alreadyChanged = account;
          },
          mailboxConnected: true,
          canSendNotices: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('remove-login-gh')), findsOneWidget);
    expect(find.byKey(const Key('already-changed-gh')), findsOneWidget);
    await tester.tap(find.byKey(const Key('already-changed-gh')));
    await tester.pumpAndSettle();
    expect(alreadyChanged?.id, 'gh');
    await tester.tap(find.byKey(const Key('remove-login-gh')));
    await tester.pumpAndSettle();
    expect(removedLogin?.id, 'gh');

    await tester.tap(find.byKey(const Key('run-surface-people')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('remove-person-friend@gmail.com')), findsOneWidget);
    await tester.tap(find.byKey(const Key('remove-person-friend@gmail.com')));
    await tester.pumpAndSettle();
    expect(removedPerson?.email, 'friend@gmail.com');
  });
}
