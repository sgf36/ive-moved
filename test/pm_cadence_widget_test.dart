import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/ai/key_store.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/mail/outlook_desktop.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/pages/mailbox_page.dart';
import 'package:ive_moved/pages/run_page.dart';
import 'package:ive_moved/pages/settings_page.dart';
import 'package:ive_moved/vault/connector.dart';
import 'package:ive_moved/vault/setup.dart';
import 'package:ive_moved/widgets/vault_connection_panel.dart';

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

const _readyKeeper = VaultKeeperChoice(
  id: VaultConnectorId.onePassword,
  titleKey: 'vaultKeeperOnePassword',
  writeKind: VaultWriteKind.direct,
  directAvailable: true,
  supportsInventory: true,
  linkState: VaultLinkState.ready,
);

void main() {
  testWidgets('step 2 pulls from a connected keeper instead of CSV',
      (tester) async {
    var pulled = false;
    await tester.pumpWidget(
      _wrap(
        ImportPanel(
          onImport: (_) async {},
          error: null,
          note: null,
          vaultKeepers: const [_readyKeeper],
          selectedVaultKeeper: VaultConnectorId.onePassword,
          onSelectVaultKeeper: (_) {},
          onPullFromVault: () async {
            pulled = true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Connect your password manager'), findsWidgets);
    expect(find.byKey(const Key('pull-from-vault')), findsOneWidget);
    expect(find.textContaining('Bring in logins from 1Password'), findsOneWidget);
    expect(find.byKey(const Key('csv-paste')), findsNothing);

    await tester.tap(find.byKey(const Key('pull-from-vault')));
    await tester.pumpAndSettle();
    expect(pulled, isTrue);
  });

  testWidgets('CSV paste is the fallback when there is no live connection',
      (tester) async {
    await tester.pumpWidget(
      _wrap(
        ImportPanel(
          onImport: (_) async {},
          error: null,
          note: null,
          vaultKeepers: const [
            VaultKeeperChoice(
              id: VaultConnectorId.dashlane,
              titleKey: 'vaultKeeperDashlane',
              writeKind: VaultWriteKind.csvImportReady,
              directAvailable: false,
              linkState: VaultLinkState.csvOnly,
            ),
          ],
          selectedVaultKeeper: VaultConnectorId.dashlane,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('csv-paste')), findsOneWidget);
    expect(find.byKey(const Key('pull-from-vault')), findsNothing);
  });

  testWidgets('Settings hosts password-manager connection above AI keys',
      (tester) async {
    await tester.pumpWidget(
      _wrap(
        SettingsPage(
          settings: const AiSettings(),
          onSave: (_) async {},
          onBack: () {},
          vaultKeepers: const [_readyKeeper],
          selectedVaultKeeper: VaultConnectorId.onePassword,
          onSelectVaultKeeper: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Connect your password manager'), findsWidgets);
    expect(find.text('AI assistant'), findsOneWidget);
    expect(find.byKey(const Key('vault-keeper-onePassword')), findsOneWidget);
  });

  MigrationRun runWith(List<AccountItem> accounts) {
    return MigrationRun(
      id: 'run-1',
      oldEmail: 'old@example.com',
      newEmail: 'new@example.com',
      startedOn: DateTime.utc(2026, 12, 1),
      mailRead: true,
      accounts: accounts,
    );
  }

  RunPage runPage(MigrationRun run) {
    return RunPage(
      run: run,
      today: DateTime.utc(2026, 12, 19),
      note: null,
      error: null,
      onImport: (_) async {},
      onOpen: (_) {},
      onRemove: () {},
      onOpenMailbox: () {},
      vaultKeepers: const [_readyKeeper],
      selectedVaultKeeper: VaultConnectorId.onePassword,
      onSelectVaultKeeper: (_) {},
      onRecheckVaultLink: () async {},
      onUpdateInVault: () async {},
      onCreateVaultImport: () async {},
    );
  }

  testWidgets('run page keeps changing logins above vault while work remains',
      (tester) async {
    tester.view.physicalSize = const Size(1240, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        runPage(
          runWith(const [
            AccountItem(
              id: 'nyt',
              name: 'NYT Cooking',
              host: 'nytimes.com',
              username: 'old@example.com',
              outcome: Outcome.changed,
            ),
            AccountItem(
              id: 'gh',
              name: 'GitHub',
              host: 'github.com',
              username: 'old@example.com',
            ),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('run-priority-coach')), findsNothing);
    expect(find.byKey(const Key('run-setup-surface')), findsNothing);
    final nextY = tester.getTopLeft(find.byKey(const Key('run-next-step'))).dy;
    final listY = tester.getTopLeft(find.text('GitHub')).dy;
    final vaultY = tester.getTopLeft(find.byKey(const Key('run-vault-coach'))).dy;
    expect(nextY, lessThan(listY));
    expect(listY, lessThan(vaultY));
    expect(find.text('Change each important login'), findsOneWidget);
  });

  testWidgets('run page promotes vault update after every login is recorded',
      (tester) async {
    tester.view.physicalSize = const Size(1240, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        runPage(
          runWith(const [
            AccountItem(
              id: 'nyt',
              name: 'NYT Cooking',
              host: 'nytimes.com',
              username: 'old@example.com',
              outcome: Outcome.changed,
            ),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final nextY = tester.getTopLeft(find.byKey(const Key('run-next-step'))).dy;
    final vaultY = tester.getTopLeft(find.byKey(const Key('run-vault-coach'))).dy;
    final listY = tester.getTopLeft(find.text('NYT Cooking')).dy;
    expect(nextY, lessThan(vaultY));
    expect(vaultY, lessThan(listY));
    expect(find.text('Update your password manager'), findsWidgets);
  });

  testWidgets('mailbox page puts OAuth before IMAP and Outlook', (tester) async {
    tester.view.physicalSize = const Size(1240, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        MailboxPage(
          oauthConfigured: (_) => true,
          connectedAccounts: const [],
          onConnectOauth: (_) async {},
          onConnectImap: ({
            required provider,
            required email,
            required appPassword,
            imapHost,
          }) async {},
          onDisconnect: ({required provider, required email}) async {},
          onBack: () {},
          onImportOutlookDesktop: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    final oauthY = tester.getTopLeft(find.byKey(const Key('mailbox-oauth'))).dy;
    final imapY = tester.getTopLeft(find.byKey(const Key('mailbox-imap'))).dy;
    expect(oauthY, lessThan(imapY));
    if (outlookDesktopSupported()) {
      final outlookY =
          tester.getTopLeft(find.byKey(const Key('mailbox-outlook'))).dy;
      expect(imapY, lessThan(outlookY));
    }
  });

  testWidgets('Outlook Desktop import shows which account is connected',
      (tester) async {
    tester.view.physicalSize = const Size(1240, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        MailboxPage(
          oauthConfigured: (_) => true,
          connectedAccounts: const [],
          onConnectOauth: (_) async {},
          onConnectImap: ({
            required provider,
            required email,
            required appPassword,
            imapHost,
          }) async {},
          onDisconnect: ({required provider, required email}) async {},
          onBack: () {},
          onImportOutlookDesktop: () async {},
          extraCoveredEmails: const ['sgf36@cornell.edu'],
          leavingEmail: 'sgf36@cornell.edu',
          newAddress: 'sgf36@spencerfields.com',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Back to Setup'), findsOneWidget);
    if (outlookDesktopSupported()) {
      expect(
        find.byKey(const Key('outlook-desktop-connected-sgf36@cornell.edu')),
        findsOneWidget,
      );
      expect(
        find.text('Connected via Outlook Desktop: sgf36@cornell.edu'),
        findsOneWidget,
      );
    }
  });
}
