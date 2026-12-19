import 'package:ive_moved/vault/bitwarden_cli.dart';
import 'package:ive_moved/vault/connector.dart';
import 'package:ive_moved/vault/keeper_cli.dart';
import 'package:ive_moved/vault/keepassxc_cli.dart';
import 'package:ive_moved/vault/lastpass_cli.dart';
import 'package:ive_moved/vault/nordpass_cli.dart';
import 'package:ive_moved/vault/onepassword_cli.dart';
import 'package:ive_moved/vault/protonpass_cli.dart';
import 'package:ive_moved/vault_csv.dart';

/// 1Password via `op`.
class OnePasswordConnector implements VaultConnector {
  OnePasswordConnector([OnePasswordCli? cli]) : _cli = cli ?? OnePasswordCli();

  final OnePasswordCli _cli;

  @override
  VaultConnectorId get id => VaultConnectorId.onePassword;

  @override
  String get titleKey => 'vaultKeeperOnePassword';

  @override
  VaultWriteKind get writeKind => VaultWriteKind.direct;

  @override
  bool get supportsInventory => true;

  @override
  Future<bool> isDirectAvailable() => _cli.isAvailable();

  @override
  Future<List<VaultLogin>> listLogins() async {
    try {
      final items = await _cli.listLogins();
      return [
        for (final item in items)
          if (hostFromCell(item.urls.first) != null)
            VaultLogin(
              id: item.id,
              title: item.title,
              host: hostFromCell(item.urls.first)!,
              username: item.username,
              lastUsed: item.updated,
            ),
      ];
    } on OnePasswordException catch (error) {
      throw VaultConnectorException(error.code, error.detail);
    }
  }

  @override
  Future<VaultConnectorUpdateResult> updateUsernames(
    List<VaultUsernameUpdate> updates,
  ) async {
    try {
      final result = await _cli.updateUsernames(
        updates: vaultUsernameUpdatesAsTuples(updates),
      );
      return VaultConnectorUpdateResult(
        updated: result.updated,
        skipped: result.skipped,
      );
    } on OnePasswordException catch (error) {
      throw VaultConnectorException(error.code, error.detail);
    }
  }
}

/// Bitwarden via `bw` (+ `BW_SESSION`).
class BitwardenConnector implements VaultConnector {
  BitwardenConnector([BitwardenCli? cli]) : _cli = cli ?? BitwardenCli();

  final BitwardenCli _cli;

  @override
  VaultConnectorId get id => VaultConnectorId.bitwarden;

  @override
  String get titleKey => 'vaultKeeperBitwarden';

  @override
  VaultWriteKind get writeKind => VaultWriteKind.direct;

  @override
  bool get supportsInventory => true;

  @override
  Future<bool> isDirectAvailable() => _cli.isAvailable();

  @override
  Future<List<VaultLogin>> listLogins() async {
    try {
      final items = await _cli.listLogins();
      return [
        for (final item in items)
          if (hostFromCell(item.uris.first) != null)
            VaultLogin(
              id: item.id,
              title: item.title,
              host: hostFromCell(item.uris.first)!,
              username: item.username,
              lastUsed: item.revised,
            ),
      ];
    } on BitwardenException catch (error) {
      throw VaultConnectorException(error.code, error.detail);
    }
  }

  @override
  Future<VaultConnectorUpdateResult> updateUsernames(
    List<VaultUsernameUpdate> updates,
  ) async {
    try {
      final result = await _cli.updateUsernames(
        updates: vaultUsernameUpdatesAsTuples(updates),
      );
      return VaultConnectorUpdateResult(
        updated: result.updated,
        skipped: result.skipped,
      );
    } on BitwardenException catch (error) {
      throw VaultConnectorException(error.code, error.detail);
    }
  }
}

/// LastPass via `lpass`.
class LastPassConnector implements VaultConnector {
  LastPassConnector([LastPassCli? cli]) : _cli = cli ?? LastPassCli();

  final LastPassCli _cli;

  @override
  VaultConnectorId get id => VaultConnectorId.lastpass;

  @override
  String get titleKey => 'vaultKeeperLastPass';

  @override
  VaultWriteKind get writeKind => VaultWriteKind.direct;

  @override
  bool get supportsInventory => true;

  @override
  Future<bool> isDirectAvailable() => _cli.isAvailable();

  @override
  Future<List<VaultLogin>> listLogins() async {
    try {
      final items = await _cli.listLogins();
      return [
        for (final item in items)
          if (hostFromCell(item.url) != null)
            VaultLogin(
              id: item.id,
              title: item.title,
              host: hostFromCell(item.url)!,
              username: item.username,
            ),
      ];
    } on LastPassException catch (error) {
      throw VaultConnectorException(error.code, error.detail);
    }
  }

  @override
  Future<VaultConnectorUpdateResult> updateUsernames(
    List<VaultUsernameUpdate> updates,
  ) async {
    try {
      final result = await _cli.updateUsernames(
        updates: vaultUsernameUpdatesAsTuples(updates),
      );
      return VaultConnectorUpdateResult(
        updated: result.updated,
        skipped: result.skipped,
      );
    } on LastPassException catch (error) {
      throw VaultConnectorException(error.code, error.detail);
    }
  }
}

/// KeePassXC via `keepassxc-cli` (+ `IM_KEEPASSXC_DB` when updating).
class KeePassXcConnector implements VaultConnector {
  KeePassXcConnector([KeePassXcCli? cli]) : _cli = cli ?? KeePassXcCli();

  final KeePassXcCli _cli;

  @override
  VaultConnectorId get id => VaultConnectorId.keepassxc;

  @override
  String get titleKey => 'vaultKeeperKeePassXc';

  @override
  VaultWriteKind get writeKind => VaultWriteKind.direct;

  @override
  bool get supportsInventory => false;

  @override
  Future<bool> isDirectAvailable() => _cli.isAvailable();

  @override
  Future<List<VaultLogin>> listLogins() async {
    throw const VaultConnectorException('use_csv');
  }

  @override
  Future<VaultConnectorUpdateResult> updateUsernames(
    List<VaultUsernameUpdate> updates,
  ) async {
    try {
      final result = await _cli.updateUsernames(
        updates: vaultUsernameUpdatesAsTuples(updates),
      );
      return VaultConnectorUpdateResult(
        updated: result.updated,
        skipped: result.skipped,
      );
    } on KeePassXcException catch (error) {
      throw VaultConnectorException(error.code, error.detail);
    }
  }
}

/// NordPass via `np`.
class NordPassConnector implements VaultConnector {
  NordPassConnector([NordPassCli? cli]) : _cli = cli ?? NordPassCli();

  final NordPassCli _cli;

  @override
  VaultConnectorId get id => VaultConnectorId.nordpass;

  @override
  String get titleKey => 'vaultKeeperNordPass';

  @override
  VaultWriteKind get writeKind => VaultWriteKind.direct;

  @override
  bool get supportsInventory => false;

  @override
  Future<bool> isDirectAvailable() => _cli.isAvailable();

  @override
  Future<List<VaultLogin>> listLogins() async {
    throw const VaultConnectorException('use_csv');
  }

  @override
  Future<VaultConnectorUpdateResult> updateUsernames(
    List<VaultUsernameUpdate> updates,
  ) async {
    try {
      final result = await _cli.updateUsernames(
        updates: vaultUsernameUpdatesAsTuples(updates),
      );
      return VaultConnectorUpdateResult(
        updated: result.updated,
        skipped: result.skipped,
      );
    } on NordPassException catch (error) {
      throw VaultConnectorException(error.code, error.detail);
    }
  }
}

/// Proton Pass via `pass-cli`.
class ProtonPassConnector implements VaultConnector {
  ProtonPassConnector([ProtonPassCli? cli]) : _cli = cli ?? ProtonPassCli();

  final ProtonPassCli _cli;

  @override
  VaultConnectorId get id => VaultConnectorId.protonPass;

  @override
  String get titleKey => 'vaultKeeperProtonPass';

  @override
  VaultWriteKind get writeKind => VaultWriteKind.direct;

  @override
  bool get supportsInventory => false;

  @override
  Future<bool> isDirectAvailable() => _cli.isAvailable();

  @override
  Future<List<VaultLogin>> listLogins() async {
    throw const VaultConnectorException('use_csv');
  }

  @override
  Future<VaultConnectorUpdateResult> updateUsernames(
    List<VaultUsernameUpdate> updates,
  ) async {
    try {
      final result = await _cli.updateUsernames(
        updates: vaultUsernameUpdatesAsTuples(updates),
      );
      return VaultConnectorUpdateResult(
        updated: result.updated,
        skipped: result.skipped,
      );
    } on ProtonPassException catch (error) {
      throw VaultConnectorException(error.code, error.detail);
    }
  }
}

/// Keeper via Keeper Commander (`keeper`).
class KeeperConnector implements VaultConnector {
  KeeperConnector([KeeperCli? cli]) : _cli = cli ?? KeeperCli();

  final KeeperCli _cli;

  @override
  VaultConnectorId get id => VaultConnectorId.keeper;

  @override
  String get titleKey => 'vaultKeeperKeeper';

  @override
  VaultWriteKind get writeKind => VaultWriteKind.direct;

  @override
  bool get supportsInventory => false;

  @override
  Future<bool> isDirectAvailable() => _cli.isAvailable();

  @override
  Future<List<VaultLogin>> listLogins() async {
    throw const VaultConnectorException('use_csv');
  }

  @override
  Future<VaultConnectorUpdateResult> updateUsernames(
    List<VaultUsernameUpdate> updates,
  ) async {
    try {
      final result = await _cli.updateUsernames(
        updates: vaultUsernameUpdatesAsTuples(updates),
      );
      return VaultConnectorUpdateResult(
        updated: result.updated,
        skipped: result.skipped,
      );
    } on KeeperException catch (error) {
      throw VaultConnectorException(error.code, error.detail);
    }
  }
}

/// Keepers without a local write CLI — use the import-ready CSV path.
class CsvAssistedConnector implements VaultConnector {
  const CsvAssistedConnector({
    required this.id,
    required this.titleKey,
  });

  @override
  final VaultConnectorId id;

  @override
  final String titleKey;

  @override
  VaultWriteKind get writeKind => VaultWriteKind.csvImportReady;

  @override
  bool get supportsInventory => false;

  @override
  Future<bool> isDirectAvailable() async => false;

  @override
  Future<List<VaultLogin>> listLogins() async {
    throw const VaultConnectorException('use_csv');
  }

  @override
  Future<VaultConnectorUpdateResult> updateUsernames(
    List<VaultUsernameUpdate> updates,
  ) async {
    throw const VaultConnectorException('use_csv');
  }
}

/// All built-in connectors, direct writers first.
List<VaultConnector> allVaultConnectors({
  OnePasswordCli? onePassword,
  BitwardenCli? bitwarden,
  LastPassCli? lastpass,
  KeePassXcCli? keepassxc,
  NordPassCli? nordpass,
  ProtonPassCli? protonPass,
  KeeperCli? keeper,
}) {
  return [
    OnePasswordConnector(onePassword),
    BitwardenConnector(bitwarden),
    LastPassConnector(lastpass),
    KeePassXcConnector(keepassxc),
    NordPassConnector(nordpass),
    ProtonPassConnector(protonPass),
    KeeperConnector(keeper),
    // Dashlane CLI is read-only — CSV only.
    const CsvAssistedConnector(
      id: VaultConnectorId.dashlane,
      titleKey: 'vaultKeeperDashlane',
    ),
    const CsvAssistedConnector(
      id: VaultConnectorId.applePasswords,
      titleKey: 'vaultKeeperApplePasswords',
    ),
    const CsvAssistedConnector(
      id: VaultConnectorId.chrome,
      titleKey: 'vaultKeeperChrome',
    ),
    const CsvAssistedConnector(
      id: VaultConnectorId.edge,
      titleKey: 'vaultKeeperEdge',
    ),
    const CsvAssistedConnector(
      id: VaultConnectorId.firefox,
      titleKey: 'vaultKeeperFirefox',
    ),
    const CsvAssistedConnector(
      id: VaultConnectorId.genericCsv,
      titleKey: 'vaultKeeperGenericCsv',
    ),
  ];
}

/// Prefer a direct CLI that is installed; otherwise first CSV-assisted entry.
Future<VaultConnector> preferVaultConnector(
  List<VaultConnector> connectors,
) async {
  for (final connector in connectors) {
    if (connector.writeKind == VaultWriteKind.direct &&
        await connector.isDirectAvailable()) {
      return connector;
    }
  }
  for (final connector in connectors) {
    if (connector.writeKind == VaultWriteKind.csvImportReady) {
      return connector;
    }
  }
  return connectors.first;
}

VaultConnector? connectorById(
  List<VaultConnector> connectors,
  VaultConnectorId id,
) {
  for (final connector in connectors) {
    if (connector.id == id) return connector;
  }
  return null;
}
