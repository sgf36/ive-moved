import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/vault/connector.dart';
import 'package:ive_moved/vault/onepassword_cli.dart';
import 'package:ive_moved/vault/setup.dart';
import 'package:ive_moved/vault/connectors.dart';

void main() {
  test('winget package ids cover main write CLIs', () {
    expect(vaultWingetPackageId(VaultConnectorId.onePassword), isNotNull);
    expect(vaultWingetPackageId(VaultConnectorId.bitwarden), isNotNull);
    expect(vaultWingetPackageId(VaultConnectorId.protonPass), isNotNull);
    expect(vaultWingetPackageId(VaultConnectorId.keeper), isNotNull);
    expect(vaultWingetPackageId(VaultConnectorId.dashlane), isNull);
  });

  test('probe reports missing CLI for 1Password', () async {
    final connector = OnePasswordConnector(
      OnePasswordCli(whichOp: () async => null),
    );
    final status = await probeVaultLink(
      connector,
      onePassword: OnePasswordCli(whichOp: () async => null),
    );
    expect(status.state, VaultLinkState.missingCli);
  });

  test('csv keepers probe as csvOnly', () async {
    final dashlane = allVaultConnectors()
        .firstWhere((c) => c.id == VaultConnectorId.dashlane);
    final status = await probeVaultLink(dashlane);
    expect(status.state, VaultLinkState.csvOnly);
  });
}
