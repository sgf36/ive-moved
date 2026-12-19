import 'dart:convert';
import 'dart:io';

import 'package:ive_moved/vault/bitwarden_cli.dart';
import 'package:ive_moved/vault/connector.dart';
import 'package:ive_moved/vault/credentials.dart';
import 'package:ive_moved/vault/desktop_app.dart';
import 'package:ive_moved/vault/keeper_cli.dart';
import 'package:ive_moved/vault/keepassxc_cli.dart';
import 'package:ive_moved/vault/lastpass_cli.dart';
import 'package:ive_moved/vault/nordpass_cli.dart';
import 'package:ive_moved/vault/onepassword_cli.dart';
import 'package:ive_moved/vault/process_util.dart';
import 'package:ive_moved/platform/host.dart';
import 'package:ive_moved/vault/protonpass_cli.dart';

/// How far a keeper is toward direct vault writes.
enum VaultLinkState {
  /// No write CLI — CSV path only.
  csvOnly,

  /// Write CLI not installed.
  missingCli,

  /// CLI present but locked / not signed in / needs config.
  needsUnlock,

  /// CLI present and usable for updates.
  ready,
}

class VaultLinkStatus {
  const VaultLinkStatus({
    required this.state,
    this.detail = '',
  });

  final VaultLinkState state;

  /// Short non-secret detail (account email, path hint, etc.).
  final String detail;

  bool get canUpdateDirect => state == VaultLinkState.ready;
}

/// Winget package id when we can install the write CLI automatically.
String? vaultWingetPackageId(VaultConnectorId id) => switch (id) {
      VaultConnectorId.onePassword => 'AgileBits.1Password.CLI',
      VaultConnectorId.bitwarden => 'Bitwarden.CLI',
      VaultConnectorId.protonPass => 'Proton.ProtonPass.CLI',
      VaultConnectorId.keeper => 'KeeperSecurity.Commander',
      VaultConnectorId.keepassxc => 'KeePassXC.KeePassXC',
      _ => null,
    };

/// Docs / download page when winget cannot install the CLI.
String? vaultCliHelpUrl(VaultConnectorId id) => switch (id) {
      VaultConnectorId.onePassword =>
        'https://developer.1password.com/docs/cli/get-started/',
      VaultConnectorId.bitwarden => 'https://bitwarden.com/help/cli/',
      VaultConnectorId.lastpass =>
        'https://github.com/lastpass/lastpass-cli',
      VaultConnectorId.keepassxc => 'https://keepassxc.org/download/',
      VaultConnectorId.nordpass =>
        'https://support.nordpass.com/hc/en-us/articles/51095299365137',
      VaultConnectorId.protonPass =>
        'https://proton.me/support/pass-cli',
      VaultConnectorId.keeper =>
        'https://docs.keeper.io/en/keeperpam/commander-cli/commander-installation-setup',
      VaultConnectorId.dashlane => 'https://cli.dashlane.com/',
      _ => null,
    };

Future<VaultLinkStatus> probeVaultLink(
  VaultConnector connector, {
  OnePasswordCli? onePassword,
  BitwardenCli? bitwarden,
  LastPassCli? lastpass,
  KeePassXcCli? keepassxc,
  NordPassCli? nordpass,
  ProtonPassCli? protonPass,
  KeeperCli? keeper,
}) async {
  if (isMobileHost) {
    // Vault CLIs are desktop programs. Tablets stay on paste / file pick.
    return const VaultLinkStatus(state: VaultLinkState.csvOnly);
  }
  if (connector.writeKind != VaultWriteKind.direct) {
    return const VaultLinkStatus(state: VaultLinkState.csvOnly);
  }

  switch (connector.id) {
    case VaultConnectorId.onePassword:
      return _probeOnePassword(onePassword ?? OnePasswordCli());
    case VaultConnectorId.bitwarden:
      return _probeBitwarden(bitwarden ?? BitwardenCli());
    case VaultConnectorId.lastpass:
      return _probeLastPass(lastpass ?? LastPassCli());
    case VaultConnectorId.keepassxc:
      return _probeKeePassXc(keepassxc ?? KeePassXcCli());
    case VaultConnectorId.nordpass:
      return _probeNordPass(nordpass ?? NordPassCli());
    case VaultConnectorId.protonPass:
      return _probeProtonPass(protonPass ?? ProtonPassCli());
    case VaultConnectorId.keeper:
      return _probeKeeper(keeper ?? KeeperCli());
    default:
      return const VaultLinkStatus(state: VaultLinkState.csvOnly);
  }
}

Future<VaultLinkStatus> _probeOnePassword(OnePasswordCli cli) async {
  if (!await cli.isAvailable()) {
    return const VaultLinkStatus(state: VaultLinkState.missingCli);
  }
  try {
    final line = await cli.statusLine();
    return VaultLinkStatus(state: VaultLinkState.ready, detail: line);
  } on OnePasswordException catch (error) {
    return VaultLinkStatus(
      state: VaultLinkState.needsUnlock,
      detail: error.code,
    );
  } catch (_) {
    return const VaultLinkStatus(state: VaultLinkState.needsUnlock);
  }
}

Future<VaultLinkStatus> _probeBitwarden(BitwardenCli cli) async {
  if (!await cli.isAvailable()) {
    return const VaultLinkStatus(state: VaultLinkState.missingCli);
  }
  final session = cli.sessionFromEnv?.call() ??
      Platform.environment['BW_SESSION'];
  if (session == null || session.isEmpty) {
    return const VaultLinkStatus(
      state: VaultLinkState.needsUnlock,
      detail: 'bw_session',
    );
  }
  final bw = await cli.resolveExecutable();
  if (bw == null) {
    return const VaultLinkStatus(state: VaultLinkState.missingCli);
  }
  final result = await cli.run(
    bw,
    const ['status'],
    environment: {...Platform.environment, 'BW_SESSION': session},
  );
  if (result.exitCode != 0) {
    return const VaultLinkStatus(state: VaultLinkState.needsUnlock);
  }
  try {
    final decoded = jsonDecode(result.stdout.toString());
    if (decoded is Map) {
      final status = '${decoded['status'] ?? ''}'.toLowerCase();
      if (status == 'unlocked') {
        final email = '${decoded['userEmail'] ?? ''}'.trim();
        return VaultLinkStatus(
          state: VaultLinkState.ready,
          detail: email.isEmpty ? 'Bitwarden' : email,
        );
      }
    }
  } catch (_) {}
  return const VaultLinkStatus(state: VaultLinkState.needsUnlock);
}

Future<VaultLinkStatus> _probeLastPass(LastPassCli cli) async {
  if (!await cli.isAvailable()) {
    return const VaultLinkStatus(state: VaultLinkState.missingCli);
  }
  final path = await cli.resolveExecutable();
  if (path == null) {
    return const VaultLinkStatus(state: VaultLinkState.missingCli);
  }
  final result = await cli.run(path, const ['status', '--quiet']);
  if (result.exitCode != 0) {
    return const VaultLinkStatus(state: VaultLinkState.needsUnlock);
  }
  return const VaultLinkStatus(
    state: VaultLinkState.ready,
    detail: 'LastPass',
  );
}

Future<VaultLinkStatus> _probeKeePassXc(KeePassXcCli cli) async {
  if (!await cli.isAvailable()) {
    return const VaultLinkStatus(state: VaultLinkState.missingCli);
  }
  final db = cli.resolveDatabasePath();
  if (db == null || db.isEmpty) {
    return const VaultLinkStatus(
      state: VaultLinkState.needsUnlock,
      detail: 'need_database',
    );
  }
  final password = cli.masterPassword ??
      Platform.environment['IM_KEEPASSXC_PASSWORD'];
  if (password == null || password.isEmpty) {
    return VaultLinkStatus(
      state: VaultLinkState.needsUnlock,
      detail: 'need_password',
    );
  }
  return VaultLinkStatus(state: VaultLinkState.ready, detail: db);
}

Future<VaultLinkStatus> _probeNordPass(NordPassCli cli) async {
  if (!await cli.isAvailable()) {
    return const VaultLinkStatus(state: VaultLinkState.missingCli);
  }
  final path = await cli.resolveExecutable();
  if (path == null) {
    return const VaultLinkStatus(state: VaultLinkState.missingCli);
  }
  final result = await cli.run(path, const ['whoami', '--format', 'json']);
  if (result.exitCode != 0) {
    return const VaultLinkStatus(state: VaultLinkState.needsUnlock);
  }
  try {
    final decoded = jsonDecode(result.stdout.toString());
    if (decoded is Map) {
      final email = '${decoded['email'] ?? decoded['user'] ?? ''}'.trim();
      return VaultLinkStatus(
        state: VaultLinkState.ready,
        detail: email.isEmpty ? 'NordPass' : email,
      );
    }
  } catch (_) {}
  return const VaultLinkStatus(
    state: VaultLinkState.ready,
    detail: 'NordPass',
  );
}

Future<VaultLinkStatus> _probeProtonPass(ProtonPassCli cli) async {
  if (!await cli.isAvailable()) {
    return const VaultLinkStatus(state: VaultLinkState.missingCli);
  }
  final path = await cli.resolveExecutable();
  if (path == null) {
    return const VaultLinkStatus(state: VaultLinkState.missingCli);
  }
  final result = await cli.run(
    path,
    const ['vault', 'list', '--output', 'json'],
  );
  if (result.exitCode != 0) {
    return const VaultLinkStatus(state: VaultLinkState.needsUnlock);
  }
  return const VaultLinkStatus(
    state: VaultLinkState.ready,
    detail: 'Proton Pass',
  );
}

Future<VaultLinkStatus> _probeKeeper(KeeperCli cli) async {
  if (!await cli.isAvailable()) {
    return const VaultLinkStatus(state: VaultLinkState.missingCli);
  }
  final path = await cli.resolveExecutable();
  if (path == null) {
    return const VaultLinkStatus(state: VaultLinkState.missingCli);
  }
  final result = await cli.run(path, const ['this-device']);
  if (result.exitCode != 0) {
    return const VaultLinkStatus(state: VaultLinkState.needsUnlock);
  }
  return const VaultLinkStatus(
    state: VaultLinkState.ready,
    detail: 'Keeper',
  );
}

class VaultInstallResult {
  const VaultInstallResult({
    required this.ok,
    this.openedHelp = false,
    this.detail = '',
  });

  final bool ok;
  final bool openedHelp;
  final String detail;
}

/// Installs the keeper CLI via winget when possible; otherwise opens help docs.
Future<VaultInstallResult> installOrOpenVaultCli(
  VaultConnectorId id, {
  VaultProcessRunner run = defaultVaultProcessRun,
}) async {
  final packageId = vaultWingetPackageId(id);
  if (packageId != null && Platform.isWindows) {
    final result = await run(
      'winget',
      [
        'install',
        '-e',
        '--id',
        packageId,
        '--accept-package-agreements',
        '--accept-source-agreements',
      ],
    );
    if (result.exitCode == 0) {
      return VaultInstallResult(ok: true, detail: packageId);
    }
    // Fall through to help URL if winget failed.
  }
  final help = vaultCliHelpUrl(id);
  if (help != null) {
    final opened = await launchExternalUri(help, run: run);
    return VaultInstallResult(
      ok: opened,
      openedHelp: true,
      detail: help,
    );
  }
  return const VaultInstallResult(ok: false, detail: 'no_installer');
}

/// Opens the keeper desktop app (and CLI authorize, when that is how
/// the write CLI attaches). Does not open leftover docs / last-used pages.
Future<bool> openVaultUnlockHelp(
  VaultConnectorId id, {
  VaultProcessRunner run = defaultVaultProcessRun,
  VaultDetachedLauncher startDetached = defaultVaultDetachedLaunch,
  OnePasswordCli? onePassword,
  NordPassCli? nordpass,
  Future<String?> Function(VaultConnectorId id)? locateDesktopApp,
}) async {
  var opened = await launchVaultDesktopApp(
    id,
    run: run,
    startDetached: startDetached,
    locateDesktopApp: locateDesktopApp,
  );
  if (id == VaultConnectorId.onePassword) {
    final prompted = await (onePassword ?? OnePasswordCli())
        .requestUnlock(startDetached: startDetached);
    opened = opened || prompted;
  } else if (id == VaultConnectorId.nordpass) {
    final np = nordpass ?? NordPassCli();
    final path = await np.resolveExecutable();
    if (path != null && path.isNotEmpty) {
      opened = await startDetached(path, const ['unlock']) || opened;
    }
  }
  if (opened) return true;
  final help = vaultCliHelpUrl(id);
  if (help == null || help.isEmpty) return false;
  return launchExternalUri(help, run: run);
}
