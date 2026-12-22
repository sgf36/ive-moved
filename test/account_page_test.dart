import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/login/change_channel.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/pages/account_page.dart';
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
    home: Scaffold(
      body: SingleChildScrollView(
        child: SizedBox(width: 720, child: child),
      ),
    ),
  );
}

AccountPage _page({
  required AccountItem account,
  VoidCallback? onOpenChangePage,
  Future<bool> Function()? onOpenVaultCredentials,
  Future<void> Function()? onLookForVerification,
}) {
  return AccountPage(
    account: account,
    editable: true,
    onBack: () {},
    onChanged: (_) {},
    newEmail: 'new@example.com',
    oldEmail: 'old@example.com',
    onOpenChangePage: onOpenChangePage ?? () {},
    onOpenVaultCredentials: onOpenVaultCredentials ?? () async => true,
    onLookForVerification: onLookForVerification,
  );
}

void main() {
  test('meta line omits host and email already in the title', () {
    expect(
      accountPageMetaLine(
        const AccountItem(
          id: '1',
          name: 'cooking.nytimes.com (sgf36@cornell.edu)',
          host: 'nytimes.com',
          username: 'sgf36@cornell.edu',
        ),
      ),
      isEmpty,
    );
    expect(
      accountPageMetaLine(
        const AccountItem(
          id: '1',
          name: 'GitHub',
          host: 'github.com',
          username: 'alex@oldmail.example',
        ),
      ),
      'github.com  ·  alex@oldmail.example',
    );
  });

  testWidgets('open-site actions sit above recording an outcome', (tester) async {
    tester.view.physicalSize = const Size(1240, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        _page(
          account: const AccountItem(
            id: '1',
            name: 'NYT Cooking',
            host: 'nytimes.com',
            username: 'sgf36@cornell.edu',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final openY = tester.getTopLeft(find.text('Open change-email page')).dy;
    final credsY = tester.getTopLeft(find.text('Login credentials…')).dy;
    final happenedY = tester.getTopLeft(find.text('What happened?')).dy;
    expect(openY, lessThan(happenedY));
    expect(credsY, lessThan(happenedY));
    expect(find.text('Switch to your new address'), findsWidgets);
    expect(find.text('Verification mail'), findsOneWidget);
    expect(find.byKey(const Key('open-change-page')), findsOneWidget);
    expect(find.byKey(const Key('look-verification-mail')), findsNothing);
    expect(find.text('Help the next person'), findsNothing);
    expect(find.text('Change-of-address notice'), findsNothing);
    expect(find.text('Shared playbook'), findsNothing);
  });

  testWidgets('provider-email logins show a draft to the provider', (tester) async {
    tester.view.physicalSize = const Size(1240, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var drafted = false;
    await tester.pumpWidget(
      _wrap(
        AccountPage(
          account: const AccountItem(
            id: '1',
            name: 'Cornell',
            host: 'cornell.edu',
            username: 'old@example.com',
            changeChannel: ChangeChannel.email,
            supportEmail: 'support@cornell.edu',
            changeChannelSource: changeChannelSourceCatalog,
          ),
          editable: true,
          onBack: () {},
          onChanged: (_) {},
          newEmail: 'new@example.com',
          oldEmail: 'old@example.com',
          onOpenChangePage: () {},
          onDraftProvider: () async => drafted = true,
          canSendProvider: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ask this provider'), findsWidgets);
    expect(find.byKey(const Key('provider-draft-one')), findsOneWidget);
    await tester.tap(find.byKey(const Key('provider-draft-one')));
    await tester.pumpAndSettle();
    expect(drafted, isTrue);
  });

  testWidgets('saved on-site steps appear before What happened', (tester) async {
    tester.view.physicalSize = const Size(1240, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        _page(
          account: const AccountItem(
            id: '1',
            name: 'GitHub',
            host: 'github.com',
            username: 'a@b.com',
            steps: ['Settings', 'Emails', 'Add email'],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final stepY = tester.getTopLeft(find.text('Settings')).dy;
    final happenedY = tester.getTopLeft(find.text('What happened?')).dy;
    expect(stepY, lessThan(happenedY));
  });

  testWidgets('notice and playbook dump stay off the login page', (tester) async {
    tester.view.physicalSize = const Size(1240, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        _page(
          account: const AccountItem(
            id: '1',
            name: 'GitHub',
            host: 'github.com',
            username: 'a@b.com',
            outcome: Outcome.changed,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Change-of-address notice'), findsNothing);
    expect(find.text('Shared playbook'), findsNothing);
    expect(find.text('This is the whole note. Nothing else is included.'), findsNothing);
    final happenedY = tester.getTopLeft(find.text('What happened?')).dy;
    final helpY = tester.getTopLeft(find.text('Help the next person')).dy;
    expect(happenedY, lessThan(helpY));
  });

  testWidgets('same-site page URLs are accepted under Help the next person',
      (tester) async {
    tester.view.physicalSize = const Size(1240, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        _page(
          account: const AccountItem(
            id: '1',
            name: 'The New York Times',
            host: 'nytimes.com',
            username: 'sgf36@cornell.edu',
            outcome: Outcome.changed,
            path: 'https://www.nytimes.com/account',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('The path needs to start with /.'), findsNothing);
    expect(find.textContaining('Fix the path before saving'), findsNothing);
    expect(find.byKey(const Key('already-changed-1')), findsOneWidget);
  });

  testWidgets('vault actions are labeled as recommended, copy, then last resort',
      (tester) async {
    tester.view.physicalSize = const Size(1240, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        AccountPage(
          account: const AccountItem(
            id: '1',
            name: 'NYT Cooking',
            host: 'nytimes.com',
            username: 'a@b.com',
            outcome: Outcome.changed,
          ),
          editable: true,
          onBack: () {},
          onChanged: (_) {},
          newEmail: 'sgf36@spencerfields.com',
          vaultKeepers: const [
            VaultKeeperChoice(
              id: VaultConnectorId.onePassword,
              titleKey: 'vaultKeeperOnePassword',
              writeKind: VaultWriteKind.direct,
              directAvailable: true,
              supportsInventory: true,
              linkState: VaultLinkState.ready,
            ),
          ],
          selectedVaultKeeper: VaultConnectorId.onePassword,
          onSelectVaultKeeper: (_) {},
          onUpdateInVault: () async {},
          onCreateVaultImport: () async {},
          onExportVaultUpdates: () async {},
          onRecheckVaultLink: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Save the new email in your password manager'), findsOneWidget);
    expect(find.text('Recommended'), findsOneWidget);
    expect(find.text('Write the new email in 1Password'), findsOneWidget);
    expect(find.text('If a live update isn’t available'), findsOneWidget);
    expect(find.text('Make a CSV to import into your password manager'), findsOneWidget);
    expect(find.text('Or paste it yourself'), findsOneWidget);
    expect(find.text('Copy the new email'), findsOneWidget);
    expect(find.text('Copy old and new together'), findsOneWidget);
    expect(find.text('Copy old → new'), findsNothing);
    expect(find.text('Last resort — not an import file'), findsOneWidget);
    expect(find.textContaining('Checking'), findsNothing);
    expect(find.text('Recheck connection'), findsNothing);
  });

  testWidgets('recommended write shows a spinner instead of a grey button',
      (tester) async {
    tester.view.physicalSize = const Size(1240, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        AccountPage(
          account: const AccountItem(
            id: '1',
            name: 'NYT Cooking',
            host: 'nytimes.com',
            username: 'a@b.com',
            outcome: Outcome.changed,
          ),
          editable: true,
          onBack: () {},
          onChanged: (_) {},
          newEmail: 'sgf36@spencerfields.com',
          vaultKeepers: const [
            VaultKeeperChoice(
              id: VaultConnectorId.onePassword,
              titleKey: 'vaultKeeperOnePassword',
              writeKind: VaultWriteKind.direct,
              directAvailable: true,
              supportsInventory: true,
              linkState: VaultLinkState.ready,
            ),
          ],
          selectedVaultKeeper: VaultConnectorId.onePassword,
          onSelectVaultKeeper: (_) {},
          onUpdateInVault: () async {},
          vaultUpdateBusy: true,
          onCreateVaultImport: () async {},
          onExportVaultUpdates: () async {},
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Writing the new email in 1Password…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byKey(const Key('vault-write-direct')), findsNothing);
    expect(find.text('Write the new email in 1Password'), findsNothing);
  });

  testWidgets('looks in connected inboxes for verification mail', (tester) async {
    var looked = false;
    tester.view.physicalSize = const Size(1240, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        _page(
          account: const AccountItem(
            id: '1',
            name: 'GitHub',
            host: 'github.com',
            username: 'old@example.com',
          ),
          onLookForVerification: () async {
            looked = true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Verification mail'), findsOneWidget);
    expect(find.textContaining('Leaving  old@example.com'), findsOneWidget);
    await tester.tap(find.byKey(const Key('look-verification-mail')));
    await tester.pumpAndSettle();
    expect(looked, isTrue);
  });
}
