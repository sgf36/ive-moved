import 'package:ive_moved/models.dart';
import 'package:ive_moved/vault_update.dart';

/// Built-in password-manager connectors.
enum VaultConnectorId {
  onePassword,
  bitwarden,
  lastpass,
  keepassxc,
  dashlane,
  applePasswords,
  chrome,
  edge,
  firefox,
  nordpass,
  protonPass,
  keeper,
  genericCsv,
}

/// How a connector can apply username updates.
enum VaultWriteKind {
  /// CLI edits the vault in place.
  direct,

  /// Full export → rewrite usernames → import-ready CSV.
  csvImportReady,
}

class VaultUsernameUpdate {
  const VaultUsernameUpdate({
    required this.host,
    required this.findUsername,
    required this.newUsername,
    this.vaultItemId,
    this.vaultRef,
  });

  final String host;
  final String findUsername;
  final String newUsername;
  final String? vaultItemId;
  final String? vaultRef;

  static List<VaultUsernameUpdate> fromAccounts({
    required Iterable<AccountItem> accounts,
    required String newEmail,
  }) {
    return [
      for (final t in vaultRewriteTargets(
        accounts: accounts,
        newEmail: newEmail,
      ))
        VaultUsernameUpdate(
          host: t.host,
          findUsername: t.findUsername,
          newUsername: t.newUsername,
          vaultItemId: t.vaultItemId,
          vaultRef: t.vaultRef,
        ),
    ];
  }
}

List<({String host, String findUsername, String newUsername})>
    vaultUsernameUpdatesAsTuples(Iterable<VaultUsernameUpdate> updates) {
  return [
    for (final u in updates)
      (
        host: u.host,
        findUsername: u.findUsername,
        newUsername: u.newUsername,
      ),
  ];
}

class VaultConnectorUpdateResult {
  const VaultConnectorUpdateResult({
    required this.updated,
    this.skipped = 0,
  });

  final int updated;
  final int skipped;
}

class VaultConnectorException implements Exception {
  const VaultConnectorException(this.code, [this.detail = '']);

  final String code;
  final String detail;

  @override
  String toString() => detail.isEmpty ? code : '$code: $detail';
}

/// One vault login without secrets — never a password, TOTP, or note body.
class VaultLogin {
  const VaultLogin({
    required this.id,
    required this.title,
    required this.host,
    required this.username,
    this.lastUsed,
  });

  final String id;
  final String title;
  final String host;
  final String username;
  final DateTime? lastUsed;
}

/// One password keeper integration.
abstract class VaultConnector {
  VaultConnectorId get id;

  /// Stable English title key for l10n (`vaultKeeper…`).
  String get titleKey;

  VaultWriteKind get writeKind;

  /// True when [listLogins] can fill the inventory without a CSV.
  bool get supportsInventory => false;

  /// True when a local CLI needed for direct writes is installed (and ready).
  Future<bool> isDirectAvailable();

  /// List sites and usernames from a live connection. Never includes passwords.
  ///
  /// CSV-only keepers throw [VaultConnectorException] `use_csv`.
  Future<List<VaultLogin>> listLogins() async {
    throw const VaultConnectorException('use_csv');
  }

  /// Apply username updates for direct connectors.
  ///
  /// CSV connectors throw [VaultConnectorException] `use_csv` so the UI opens
  /// the import-ready flow.
  Future<VaultConnectorUpdateResult> updateUsernames(
    List<VaultUsernameUpdate> updates,
  );
}
