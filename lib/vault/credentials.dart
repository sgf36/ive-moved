import 'dart:io';

import 'package:ive_moved/models.dart';
import 'package:ive_moved/platform/open_url.dart';
import 'package:ive_moved/vault/connector.dart';
import 'package:ive_moved/vault/desktop_app.dart';
import 'package:ive_moved/vault/onepassword_cli.dart';
import 'package:ive_moved/vault/process_util.dart';
import 'package:ive_moved/vault_update.dart';

/// Credentials held only for a short-lived UI. Never write these to disk.
class EphemeralCredentials {
  const EphemeralCredentials({
    required this.username,
    required this.password,
    this.label = '',
  });

  final String username;
  final String password;
  final String label;
}

/// Opens the selected keeper's search / item UI for [account].
///
/// I've Moved never reads the password on this path.
Future<bool> openVaultCredentials({
  required AccountItem account,
  required VaultConnectorId keeper,
  VaultProcessRunner run = defaultVaultProcessRun,
  VaultDetachedLauncher startDetached = defaultVaultDetachedLaunch,
  Future<String?> Function(VaultConnectorId id)? locateDesktopApp,
}) async {
  final query = account.vaultItemId?.trim().isNotEmpty == true
      ? account.vaultItemId!.trim()
      : (account.username.trim().isNotEmpty
          ? account.username.trim()
          : account.host);
  final uri = vaultOpenUri(keeper: keeper, query: query, account: account);
  if (uri == null || uri.isEmpty) {
    return launchVaultDesktopApp(
      keeper,
      run: run,
      startDetached: startDetached,
      locateDesktopApp: locateDesktopApp,
    );
  }
  return launchExternalUri(uri, run: run);
}

String? vaultOpenUri({
  required VaultConnectorId keeper,
  required String query,
  required AccountItem account,
}) {
  final encoded = Uri.encodeComponent(query);
  final hostQuery = Uri.encodeComponent(account.host);
  return switch (keeper) {
    VaultConnectorId.onePassword => 'onepassword://search/$encoded',
    VaultConnectorId.bitwarden =>
      'https://vault.bitwarden.com/#/vault?search=$encoded',
    VaultConnectorId.lastpass => 'https://lastpass.com/?ac=1&search=$encoded',
    VaultConnectorId.nordpass => 'nordpass://',
    VaultConnectorId.protonPass => 'https://pass.proton.me/',
    VaultConnectorId.keeper => 'https://keepersecurity.com/vault/#',
    VaultConnectorId.keepassxc => null,
    VaultConnectorId.dashlane => 'https://app.dashlane.com/',
    VaultConnectorId.chrome ||
    VaultConnectorId.edge ||
    VaultConnectorId.firefox ||
    VaultConnectorId.applePasswords ||
    VaultConnectorId.genericCsv =>
      account.host.contains('.') ? 'https://$hostQuery' : null,
  };
}

Future<bool> launchExternalUri(
  String uri, {
  VaultProcessRunner run = defaultVaultProcessRun,
}) async {
  try {
    if (Platform.isIOS || Platform.isAndroid) {
      await openExternalUrl(Uri.parse(uri));
      return true;
    }
    if (Platform.isWindows) {
      // `cmd /c start` splits on `&` and can reopen a custom-scheme app on
      // its last page (1Password CLI docs) instead of the intended view.
      final result = await run(
        'rundll32',
        ['url.dll,FileProtocolHandler', uri],
      );
      return result.exitCode == 0;
    }
    if (Platform.isMacOS) {
      final result = await run('open', [uri]);
      return result.exitCode == 0;
    }
    final result = await run('xdg-open', [uri]);
    return result.exitCode == 0;
  } catch (_) {
    return false;
  }
}

/// Fetches username/password via CLI for a short-lived UI only.
///
/// Currently implemented for 1Password. Prefer [openVaultCredentials] when the
/// password must never enter I've Moved's process.
Future<EphemeralCredentials?> revealEphemeralCredentials({
  required AccountItem account,
  required VaultConnectorId keeper,
  OnePasswordCli? onePassword,
}) async {
  if (keeper != VaultConnectorId.onePassword) {
    throw const VaultConnectorException('reveal_unsupported');
  }
  final op = onePassword ?? OnePasswordCli();
  if (!await op.isAvailable()) {
    throw const VaultConnectorException('cli_missing');
  }

  final itemId = account.vaultItemId?.trim();
  final revealed = itemId != null && itemId.isNotEmpty
      ? await op.revealItem(itemId)
      : await op.revealMatchingLogin(
          host: account.host,
          username: vaultFindUsername(account),
        );
  if (revealed == null) return null;
  return EphemeralCredentials(
    username: revealed.username,
    password: revealed.password,
    label: revealed.title,
  );
}
