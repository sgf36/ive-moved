import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/vault_csv.dart';

void main() {
  test('empty maps to empty code without echoing content', () {
    final result = parseVaultCsv('');
    expect(result.errorCode, 'empty');
    expect(result.errorCode, isNot(contains('password')));
  });

  test('missing website column maps to code', () {
    final result = parseVaultCsv('name,username,password\nA,u,secret-pass');
    expect(result.errorCode, 'no website column');
    expect(result.errorCode, isNot(contains('secret')));
  });

  test('generic / Chrome style CSV', () {
    final result = parseVaultCsv(
      'name,url,username,password\nGitHub,https://github.com,user@x.com,hunter2\n',
    );
    expect(result.ok, isTrue);
    expect(result.accounts.single.host, 'github.com');
    expect(result.accounts.single.username, 'user@x.com');
    expect(result.accounts.single.vaultRef, startsWith('im_'));
    expect(result.accounts.single.vaultItemId, isNull);
  });

  test('Bitwarden-style id is kept without storing password', () {
    final result = parseVaultCsv(
      'folder,favorite,type,name,notes,fields,reprompt,login_uri,login_username,login_password,login_totp,id\n'
      ',,login,Stripe,, ,0,https://stripe.com,old@school.edu,hunter2,,abc-123\n',
    );
    expect(result.ok, isTrue);
    expect(result.accounts.single.vaultItemId, 'abc-123');
    expect(result.accounts.single.vaultRef, startsWith('im_'));
  });

  test('Dashlane credentials.csv', () {
    final result = parseVaultCsv(
      'username,username2,username3,title,password,note,url,category,otpUrl\n'
      'jdoe,,,Example,somePassword,note,https://www.example.com,Entertainment,\n',
    );
    expect(result.ok, isTrue);
    expect(result.accounts.single.host, 'example.com');
    expect(result.accounts.single.name, 'Example');
    expect(result.accounts.single.username, 'jdoe');
  });

  test('Dashlane payments.csv is ignored as empty of logins', () {
    final result = parseVaultCsv(
      'type,account_name,account_holder,cc_number,code,expiration_month,'
      'expiration_year,routing_number,note,country\n'
      'payment,Visa,Jane,4111,123,12,2030,000000000,note,US\n',
    );
    expect(result.ok, isFalse);
    expect(result.errorCode, 'empty');
  });

  test('Apple Passwords CSV', () {
    final result = parseVaultCsv(
      'Title,URL,Username,Password,Notes,OTPAuth\n'
      'GitHub,https://github.com/,octocat,secret,Personal,\n',
    );
    expect(result.ok, isTrue);
    expect(result.accounts.single.host, 'github.com');
    expect(result.accounts.single.username, 'octocat');
    expect(result.accounts.single.name, 'GitHub');
  });

  test('Firefox CSV', () {
    final result = parseVaultCsv(
      'url,username,password,httpRealm,formActionOrigin,guid,timeCreated,timeLastUsed,timePasswordChanged\n'
      'https://news.ycombinator.com,alice,pw,,,,1,1,1\n',
    );
    expect(result.ok, isTrue);
    expect(result.accounts.single.host, 'ycombinator.com');
    expect(result.accounts.single.username, 'alice');
  });

  test('LastPass skips secure-note sentinel URLs', () {
    final result = parseVaultCsv(
      'url,username,password,totp,extra,name,grouping,fav\n'
      'http://sn,,, ,a note,Note,Personal,0\n'
      'https://bank.example,user,pw,,,Bank,Personal,0\n',
    );
    expect(result.ok, isTrue);
    expect(result.accounts.single.host, 'bank.example');
    expect(result.skipped, 1);
  });

  test('KeePassXC CSV', () {
    final result = parseVaultCsv(
      'Group,Title,Username,Password,URL,Notes,TOTP\n'
      'Internet,Site,bob,pw,https://site.example,note,\n',
    );
    expect(result.ok, isTrue);
    expect(result.accounts.single.host, 'site.example');
    expect(result.accounts.single.username, 'bob');
  });

  test('NordPass CSV', () {
    final result = parseVaultCsv(
      'name,url,username,password,note,folder\n'
      'Work,https://work.example,sam,pw,note,Work\n',
    );
    expect(result.ok, isTrue);
    expect(result.accounts.single.host, 'work.example');
  });

  test('Proton Pass skips non-login types', () {
    final result = parseVaultCsv(
      'type,name,url,email,username,password,note,totp,vault\n'
      'note,Secret,,, ,,, ,Personal\n'
      'login,Mail,https://mail.example,a@b.com,a@b.com,pw,,,Personal\n',
    );
    expect(result.ok, isTrue);
    expect(result.accounts.single.host, 'mail.example');
    expect(result.skipped, 1);
  });

  test('Keeper CSV with Website Address', () {
    final result = parseVaultCsv(
      'Folder,Title,Login,Password,Website Address,Notes,Shared Folder,Custom Fields\n'
      ',Acme,user,pw,https://acme.example,note,,\n',
    );
    expect(result.ok, isTrue);
    expect(result.accounts.single.host, 'acme.example');
    expect(result.accounts.single.username, 'user');
  });

  test('Bitwarden login_uri style', () {
    final result = parseVaultCsv(
      'folder,favorite,type,name,notes,fields,reprompt,login_uri,login_username,login_password,login_totp\n'
      ',,login,GH,,,0,https://github.com,octo,pw,\n'
      ',,note,Secret,,,,,,,\n',
    );
    expect(result.ok, isTrue);
    expect(result.accounts.single.host, 'github.com');
    expect(result.skipped, 1);
  });

  test('password column content never appears in error codes', () {
    final result = parseVaultCsv('title,username,supersecretcolumn\nx,y,z');
    expect(result.errorCode, 'no website column');
    expect('$result', isNot(contains('supersecret')));
  });
}
