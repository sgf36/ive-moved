import 'dart:io';

import 'package:ive_moved/vault/connector.dart';
import 'package:ive_moved/vault/process_util.dart';

/// macOS `open -a` name for a keeper's desktop app.
String? vaultMacAppName(VaultConnectorId id) => switch (id) {
      VaultConnectorId.onePassword => '1Password',
      VaultConnectorId.bitwarden => 'Bitwarden',
      VaultConnectorId.lastpass => 'LastPass',
      VaultConnectorId.nordpass => 'NordPass',
      VaultConnectorId.protonPass => 'Proton Pass',
      VaultConnectorId.keeper => 'Keeper Password Manager',
      VaultConnectorId.keepassxc => 'KeePassXC',
      VaultConnectorId.dashlane => 'Dashlane',
      _ => null,
    };

/// Windows Start Menu / `start` name when the install path is unknown.
String? vaultWindowsStartName(VaultConnectorId id) => switch (id) {
      VaultConnectorId.onePassword => '1Password',
      VaultConnectorId.bitwarden => 'Bitwarden',
      VaultConnectorId.lastpass => 'LastPass',
      VaultConnectorId.nordpass => 'NordPass',
      VaultConnectorId.protonPass => 'Proton Pass',
      VaultConnectorId.keeper => 'Keeper Password Manager',
      VaultConnectorId.keepassxc => 'KeePassXC',
      VaultConnectorId.dashlane => 'Dashlane',
      _ => null,
    };

String? vaultLinuxBin(VaultConnectorId id) => switch (id) {
      VaultConnectorId.onePassword => '1password',
      VaultConnectorId.bitwarden => 'bitwarden',
      VaultConnectorId.lastpass => 'lastpass',
      VaultConnectorId.nordpass => 'nordpass',
      VaultConnectorId.protonPass => 'proton-pass',
      VaultConnectorId.keeper => 'keeperpasswordmanager',
      VaultConnectorId.keepassxc => 'keepassxc',
      VaultConnectorId.dashlane => 'dashlane',
      _ => null,
    };

List<String> vaultDesktopAppCandidates(VaultConnectorId id) {
  if (!Platform.isWindows) {
    if (Platform.isMacOS) {
      final name = vaultMacAppName(id);
      if (name == null) return const [];
      return ['/Applications/$name.app'];
    }
    return const [];
  }
  final local = Platform.environment['LOCALAPPDATA'] ?? '';
  final pf = Platform.environment['ProgramFiles'] ?? r'C:\Program Files';
  final pf86 =
      Platform.environment['ProgramFiles(x86)'] ?? r'C:\Program Files (x86)';
  final apps = local.isEmpty ? '' : '$local\\Microsoft\\WindowsApps';
  final programs = local.isEmpty ? '' : '$local\\Programs';
  return switch (id) {
    VaultConnectorId.onePassword => [
        if (apps.isNotEmpty) '$apps\\1Password.exe',
      ],
    VaultConnectorId.bitwarden => [
        if (programs.isNotEmpty) '$programs\\Bitwarden\\Bitwarden.exe',
        if (apps.isNotEmpty) '$apps\\Bitwarden.exe',
        '$pf\\Bitwarden\\Bitwarden.exe',
      ],
    VaultConnectorId.lastpass => [
        if (local.isNotEmpty) '$local\\LastPass\\lastpass.exe',
        '$pf\\LastPass\\lastpass.exe',
        '$pf86\\LastPass\\lastpass.exe',
      ],
    VaultConnectorId.nordpass => [
        if (programs.isNotEmpty) '$programs\\nordpass\\NordPass.exe',
        '$pf\\NordPass\\NordPass.exe',
      ],
    VaultConnectorId.protonPass => [
        if (programs.isNotEmpty)
          '$programs\\Proton\\Proton Pass\\Proton Pass.exe',
        '$pf\\Proton\\Proton Pass\\Proton Pass.exe',
      ],
    VaultConnectorId.keeper => [
        '$pf86\\KeeperSecurity\\KeeperPasswordManager\\Keeper Password Manager.exe',
        if (programs.isNotEmpty)
          '$programs\\Keeper Password Manager\\Keeper Password Manager.exe',
      ],
    VaultConnectorId.keepassxc => [
        '$pf\\KeePassXC\\KeePassXC.exe',
        '$pf86\\KeePassXC\\KeePassXC.exe',
      ],
    VaultConnectorId.dashlane => [
        if (programs.isNotEmpty) '$programs\\Dashlane\\Dashlane.exe',
        '$pf\\Dashlane\\Dashlane.exe',
      ],
    _ => const [],
  };
}

Future<String?> findVaultDesktopApp(
  VaultConnectorId id, {
  VaultProcessRunner run = defaultVaultProcessRun,
}) async {
  if (Platform.isMacOS) {
    for (final path in vaultDesktopAppCandidates(id)) {
      if (await Directory(path).exists()) return path;
    }
    return vaultMacAppName(id);
  }
  final startName = vaultWindowsStartName(id);
  if (Platform.isWindows && startName != null) {
    final fromPath = await findExecutable(startName, run: run);
    if (fromPath != null) return fromPath;
  }
  for (final path in vaultDesktopAppCandidates(id)) {
    if (await File(path).exists()) return path;
  }
  final linux = vaultLinuxBin(id);
  if (linux != null && !Platform.isWindows) {
    return findExecutable(linux, run: run);
  }
  return null;
}

/// Brings the keeper's desktop app forward. Does not open docs or websites.
Future<bool> launchVaultDesktopApp(
  VaultConnectorId id, {
  VaultProcessRunner run = defaultVaultProcessRun,
  VaultDetachedLauncher startDetached = defaultVaultDetachedLaunch,
  Future<String?> Function(VaultConnectorId id)? locateDesktopApp,
}) async {
  if (locateDesktopApp != null) {
    final path = await locateDesktopApp(id);
    if (path == null || path.isEmpty) return false;
    return startDetached(path, const []);
  }
  if (Platform.isMacOS) {
    final name = vaultMacAppName(id);
    if (name == null) return false;
    try {
      final result = await run('open', ['-a', name]);
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }
  final path = await findVaultDesktopApp(id, run: run);
  if (path != null && path.isNotEmpty) {
    return startDetached(path, const []);
  }
  if (Platform.isWindows) {
    final name = vaultWindowsStartName(id);
    if (name == null) return false;
    try {
      final result = await run('cmd', ['/c', 'start', '', name]);
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }
  final linux = vaultLinuxBin(id);
  if (linux == null) return false;
  return startDetached(linux, const []);
}
