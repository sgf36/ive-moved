import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/ai/key_store.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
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
}
