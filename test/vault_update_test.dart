import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/vault_csv.dart';
import 'package:ive_moved/vault_update.dart';

void main() {
  const oldEmail = 'old@school.edu';
  const newEmail = 'new@example.com';

  AccountItem item({
    Outcome outcome = Outcome.unset,
    String username = oldEmail,
    String? previousUsername,
  }) {
    return AccountItem(
      id: '1',
      name: 'Stripe',
      host: 'stripe.com',
      username: username,
      outcome: outcome,
      previousUsername: previousUsername,
    );
  }

  test('migrate username when Changed and username was old email', () {
    final migrated = applyVaultUsernameMigration(
      account: item(outcome: Outcome.changed),
      oldEmail: oldEmail,
      newEmail: newEmail,
    );
    expect(migrated.username, newEmail);
    expect(migrated.previousUsername, oldEmail);
    expect(migrated.matches(oldEmail), isTrue);
  });

  test('leave phone usernames alone', () {
    final migrated = applyVaultUsernameMigration(
      account: item(outcome: Outcome.changed, username: '+15551212'),
      oldEmail: oldEmail,
      newEmail: newEmail,
    );
    expect(migrated.username, '+15551212');
    expect(migrated.previousUsername, isNull);
  });

  test('rewriteVaultExportUsernames updates username and keeps password', () {
    const source = 'title,url,username,password\n'
        'Stripe,https://stripe.com,$oldEmail,secret-pass\n'
        'Other,https://other.com,someone@else.com,keep-me\n';
    final result = rewriteVaultExportUsernames(
      source: source,
      updates: vaultRewriteTargets(
        accounts: [
          item(
            outcome: Outcome.changed,
            username: newEmail,
            previousUsername: oldEmail,
          ),
        ],
        newEmail: newEmail,
      ),
    );
    expect(result.ok, isTrue);
    expect(result.updated, 1);
    expect(result.csv, contains('secret-pass'));
    expect(result.csv, contains(newEmail));
    expect(result.csv, contains('ive_moved_ref'));
    expect(result.csv, isNot(contains(',$oldEmail,')));
  });

  test('rewrite refuses CSV without passwords', () {
    final result = rewriteVaultExportUsernames(
      source: 'title,url,username\nStripe,https://stripe.com,$oldEmail\n',
      updates: [
        (
          host: 'stripe.com',
          findUsername: oldEmail,
          newUsername: newEmail,
          vaultItemId: null,
          vaultRef: null,
        ),
      ],
    );
    expect(result.errorCode, 'no_password_column');
  });

  test('vault checklist CSV is not a password-manager import schema', () {
    final csv = buildVaultUpdateCsv(
      accounts: [
        item(
          outcome: Outcome.changed,
          username: newEmail,
          previousUsername: oldEmail,
        ),
        item(outcome: Outcome.impossible, username: oldEmail),
      ],
      newEmail: newEmail,
    );
    expect(csv, contains('DO_NOT_IMPORT_INTO_PASSWORD_MANAGER'));
    expect(csv, contains('search_vault_for_this_username'));
    expect(csv, contains('CHECKLIST ONLY'));
    expect(csv, contains(oldEmail));
    expect(csv, contains(newEmail));
    expect(csv, isNot(contains('\nusername,')));
    expect(csv, isNot(contains('title,url,username')));
    expect(vaultChecklistSuggestedName('school.edu'), contains('DO-NOT-IMPORT'));
    expect(
      accountsNeedingVaultUpdate([
        item(outcome: Outcome.changed),
        item(outcome: Outcome.support),
      ]).length,
      1,
    );
  });

  test('already-changed logins are not sent to the vault rewrite', () {
    final marked = markAccountAlreadyChanged(
      account: item(),
      oldEmail: oldEmail,
      newEmail: newEmail,
      value: true,
    );
    expect(marked.vaultAlreadyUpdated, isTrue);
    expect(marked.outcome, Outcome.changed);
    expect(marked.username, newEmail);
    expect(accountsNeedingVaultUpdate([marked]), isEmpty);

    final hidden = item(outcome: Outcome.changed).copyWith(hidden: true);
    expect(accountsNeedingVaultUpdate([hidden]), isEmpty);
  });
}
