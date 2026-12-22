import 'package:ive_moved/models.dart';
import 'package:ive_moved/vault/ref.dart';

/// Outcomes where the login email on the site was moved (vault should follow).
bool outcomeNeedsVaultUpdate(Outcome outcome) =>
    outcome == Outcome.changed || outcome == Outcome.bothInboxes;

/// Host + find/replace pairs for rewriting a full vault export.
List<
    ({
      String host,
      String findUsername,
      String newUsername,
      String? vaultItemId,
      String? vaultRef,
    })> vaultRewriteTargets({
  required Iterable<AccountItem> accounts,
  required String newEmail,
}) {
  return [
    for (final account in accountsNeedingVaultUpdate(accounts))
      (
        host: account.host,
        findUsername: vaultFindUsername(account),
        newUsername: vaultTargetUsername(account, newEmail),
        vaultItemId: account.vaultItemId,
        vaultRef: account.vaultRef ??
            computeVaultRef(
              host: account.host,
              username: vaultFindUsername(account),
            ),
      ),
  ];
}

String vaultImportReadySuggestedName(String domainSlug) =>
    'ive-moved-vault-import-ready-$domainSlug.csv';

/// Username to search for in the password manager (pre-move address when known).
String vaultFindUsername(AccountItem account) {
  final previous = account.previousUsername?.trim() ?? '';
  if (previous.isNotEmpty) return previous;
  return account.username.trim();
}

/// Username the vault entry should use after the move.
String vaultTargetUsername(AccountItem account, String newEmail) {
  if (outcomeNeedsVaultUpdate(account.outcome)) {
    return newEmail.trim();
  }
  return account.username.trim();
}

List<AccountItem> accountsNeedingVaultUpdate(Iterable<AccountItem> accounts) {
  return [
    for (final account in accounts)
      if (!account.hidden &&
          !account.vaultAlreadyUpdated &&
          outcomeNeedsVaultUpdate(account.outcome))
        account,
  ];
}

/// Record that the site or vault already uses the new address.
AccountItem markAccountAlreadyChanged({
  required AccountItem account,
  required String oldEmail,
  required String newEmail,
  required bool value,
}) {
  if (!value) {
    return account.copyWith(vaultAlreadyUpdated: false);
  }
  final next = account.copyWith(
    vaultAlreadyUpdated: true,
    outcome: account.outcome == Outcome.unset
        ? Outcome.changed
        : account.outcome,
  );
  return applyVaultUsernameMigration(
    account: next,
    oldEmail: oldEmail,
    newEmail: newEmail,
  );
}

/// Applies in-app username migration when the person records a successful change.
AccountItem applyVaultUsernameMigration({
  required AccountItem account,
  required String oldEmail,
  required String newEmail,
}) {
  if (!outcomeNeedsVaultUpdate(account.outcome)) return account;
  if (sameAddress(account.username, newEmail.trim())) return account;
  if (!sameAddress(account.username, oldEmail)) return account;
  return account.copyWith(
    previousUsername: account.previousUsername ?? account.username,
    username: newEmail.trim(),
  );
}

String _csvEscape(String value) {
  if (value.contains(',') ||
      value.contains('"') ||
      value.contains('\n') ||
      value.contains('\r')) {
    return '"${value.replaceAll('"', '""')}"';
  }
  return value;
}

/// Suggested save name — deliberately ugly so it is not mistaken for a vault dump.
String vaultChecklistSuggestedName(String domainSlug) =>
    'DO-NOT-IMPORT-ive-moved-vault-checklist-$domainSlug.csv';

/// Manual checklist CSV. Headers are intentionally *not* a password-manager
/// import schema (no `title`/`url`/`username`/`password` layout).
///
/// **Never** import this file into a vault, and never delete existing logins
/// to “replace” them with it — it contains no passwords.
String buildVaultUpdateCsv({
  required Iterable<AccountItem> accounts,
  required String newEmail,
}) {
  final rows = <List<String>>[
    const [
      'DO_NOT_IMPORT_INTO_PASSWORD_MANAGER',
      'THIS_IS_A_CHECKLIST_ONLY',
      'KEEP_EVERY_EXISTING_PASSWORD',
      'NEVER_DELETE_VAULT_TO_REPLACE_WITH_THIS_FILE',
      'edit_each_login_in_place',
    ],
    const [
      'site_name',
      'website',
      'search_vault_for_this_username',
      'change_that_username_to',
      'instruction',
    ],
  ];
  for (final account in accountsNeedingVaultUpdate(accounts)) {
    final find = vaultFindUsername(account);
    final target = vaultTargetUsername(account, newEmail);
    rows.add([
      account.name,
      account.host.contains('://') ? account.host : 'https://${account.host}',
      find,
      target,
      'CHECKLIST ONLY — open this login in your password manager, change username/email from $find to $target, leave the password untouched. Do not import this CSV. Do not delete other logins.',
    ]);
  }
  return rows.map((row) => row.map(_csvEscape).join(',')).join('\r\n');
}

/// One-line paste for searching the vault, then replacing the username.
String vaultUpdateClipboardLine({
  required AccountItem account,
  required String newEmail,
}) {
  final find = vaultFindUsername(account);
  final target = vaultTargetUsername(account, newEmail);
  return '$find → $target';
}
