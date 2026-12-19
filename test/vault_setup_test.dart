import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/vault/connector.dart';
import 'package:ive_moved/vault/connectors.dart';
import 'package:ive_moved/vault/credentials.dart';
import 'package:ive_moved/vault/nordpass_cli.dart';
import 'package:ive_moved/vault/onepassword_cli.dart';
import 'package:ive_moved/vault/setup.dart';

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

  test('1Password empty account list is CLI integration, not a raw code',
      () async {
    final cli = OnePasswordCli(
      whichOp: () async => 'op',
      runProcess: (exe, args, {
        workingDirectory,
        environment,
        includeParentEnvironment = true,
        runInShell = false,
        stdoutEncoding,
        stderrEncoding,
      }) async {
        return ProcessResult(0, 0, jsonEncode(const []), '');
      },
    );
    final status = await probeVaultLink(
      OnePasswordConnector(cli),
      onePassword: cli,
    );
    expect(status.state, VaultLinkState.needsUnlock);
    expect(status.detail, 'op_cli_integration');
    final l10n = AppLocalizations(const Locale('en'));
    final text = l10n.vaultLinkStatus(
      status.state,
      status.detail,
      l10n.vaultKeeperTitle('vaultKeeperOnePassword'),
    );
    expect(text, isNot(contains('not_signed_in')));
    expect(text, isNot(contains('op_cli_integration')));
    expect(text, contains('Integrate with 1Password CLI'));
  });

  test('1Password unlock launches the app and op signin, not CLI docs',
      () async {
    final detached = <(String, List<String>)>[];
    final runs = <(String, List<String>)>[];
    final ok = await openVaultUnlockHelp(
      VaultConnectorId.onePassword,
      run: (exe, args, {environment, stdinBytes}) async {
        runs.add((exe, args));
        return ProcessResult(0, 0, '', '');
      },
      startDetached: (exe, args) async {
        detached.add((exe, args));
        return true;
      },
      locateDesktopApp: (id) async =>
          id == VaultConnectorId.onePassword ? r'C:\fake\1Password.exe' : null,
      onePassword: OnePasswordCli(whichOp: () async => r'C:\fake\op.exe'),
    );
    expect(ok, isTrue);
    expect(
      detached,
      contains((r'C:\fake\1Password.exe', const <String>[])),
    );
    expect(
      detached,
      contains((r'C:\fake\op.exe', const ['signin'])),
    );
    final hay =
        [...runs, ...detached].map((c) => '${c.$1} ${c.$2.join(' ')}').join('\n');
    expect(hay, isNot(contains('onepassword://')));
    expect(hay, isNot(contains('developer.1password.com')));
  });

  test('Bitwarden unlock launches the app, not the CLI help site', () async {
    final detached = <(String, List<String>)>[];
    final runs = <(String, List<String>)>[];
    final ok = await openVaultUnlockHelp(
      VaultConnectorId.bitwarden,
      run: (exe, args, {environment, stdinBytes}) async {
        runs.add((exe, args));
        return ProcessResult(0, 0, '', '');
      },
      startDetached: (exe, args) async {
        detached.add((exe, args));
        return true;
      },
      locateDesktopApp: (id) async =>
          id == VaultConnectorId.bitwarden ? r'C:\fake\Bitwarden.exe' : null,
    );
    expect(ok, isTrue);
    expect(detached, contains((r'C:\fake\Bitwarden.exe', const <String>[])));
    final hay =
        [...runs, ...detached].map((c) => '${c.$1} ${c.$2.join(' ')}').join('\n');
    expect(hay, isNot(contains('bitwarden.com')));
  });

  test('KeePassXC unlock launches the app, not the download page', () async {
    final detached = <(String, List<String>)>[];
    final runs = <(String, List<String>)>[];
    final ok = await openVaultUnlockHelp(
      VaultConnectorId.keepassxc,
      run: (exe, args, {environment, stdinBytes}) async {
        runs.add((exe, args));
        return ProcessResult(0, 0, '', '');
      },
      startDetached: (exe, args) async {
        detached.add((exe, args));
        return true;
      },
      locateDesktopApp: (id) async =>
          id == VaultConnectorId.keepassxc ? r'C:\fake\KeePassXC.exe' : null,
    );
    expect(ok, isTrue);
    expect(detached, contains((r'C:\fake\KeePassXC.exe', const <String>[])));
    final hay =
        [...runs, ...detached].map((c) => '${c.$1} ${c.$2.join(' ')}').join('\n');
    expect(hay, isNot(contains('keepassxc.org')));
  });

  test('NordPass unlock launches the app and np unlock', () async {
    final detached = <(String, List<String>)>[];
    final ok = await openVaultUnlockHelp(
      VaultConnectorId.nordpass,
      run: (exe, args, {environment, stdinBytes}) async {
        return ProcessResult(0, 0, '', '');
      },
      startDetached: (exe, args) async {
        detached.add((exe, args));
        return true;
      },
      locateDesktopApp: (id) async =>
          id == VaultConnectorId.nordpass ? r'C:\fake\NordPass.exe' : null,
      nordpass: NordPassCli(whichNp: () async => r'C:\fake\np.exe'),
    );
    expect(ok, isTrue);
    expect(detached, contains((r'C:\fake\NordPass.exe', const <String>[])));
    expect(detached, contains((r'C:\fake\np.exe', const ['unlock'])));
  });

  test('LastPass / Keeper / Proton unlock launch apps, not websites', () async {
    for (final entry in {
      VaultConnectorId.lastpass: r'C:\fake\LastPass.exe',
      VaultConnectorId.keeper: r'C:\fake\Keeper.exe',
      VaultConnectorId.protonPass: r'C:\fake\ProtonPass.exe',
    }.entries) {
      final detached = <(String, List<String>)>[];
      final runs = <(String, List<String>)>[];
      final ok = await openVaultUnlockHelp(
        entry.key,
        run: (exe, args, {environment, stdinBytes}) async {
          runs.add((exe, args));
          return ProcessResult(0, 0, '', '');
        },
        startDetached: (exe, args) async {
          detached.add((exe, args));
          return true;
        },
        locateDesktopApp: (id) async => id == entry.key ? entry.value : null,
      );
      expect(ok, isTrue, reason: '${entry.key}');
      expect(detached, contains((entry.value, const <String>[])));
      final hay = [...runs, ...detached]
          .map((c) => '${c.$1} ${c.$2.join(' ')}')
          .join('\n');
      expect(hay, isNot(contains('https://')), reason: '${entry.key}');
    }
  });

  test('Windows URI launch keeps query ampersands', () async {
    late String exe;
    late List<String> args;
    final ok = await launchExternalUri(
      'https://lastpass.com/?ac=1&search=old@school.edu',
      run: (e, a, {environment, stdinBytes}) async {
        exe = e;
        args = a;
        return ProcessResult(0, 0, '', '');
      },
    );
    expect(ok, isTrue);
    if (Platform.isWindows) {
      expect(exe, 'rundll32');
      expect(args.join(' '), contains('&search='));
    } else if (Platform.isMacOS) {
      expect(exe, 'open');
    } else {
      expect(exe, 'xdg-open');
    }
  });

  test('KeePassXC credentials open the desktop app', () async {
    const account = AccountItem(
      id: 'a1',
      name: 'Stripe',
      host: 'stripe.com',
      username: 'old@school.edu',
    );
    expect(
      vaultOpenUri(
        keeper: VaultConnectorId.keepassxc,
        query: account.username,
        account: account,
      ),
      isNull,
    );
    final detached = <(String, List<String>)>[];
    final ok = await openVaultCredentials(
      account: account,
      keeper: VaultConnectorId.keepassxc,
      startDetached: (exe, args) async {
        detached.add((exe, args));
        return true;
      },
      locateDesktopApp: (id) async =>
          id == VaultConnectorId.keepassxc ? r'C:\fake\KeePassXC.exe' : null,
    );
    expect(ok, isTrue);
    expect(detached, contains((r'C:\fake\KeePassXC.exe', const <String>[])));
  });

  test('LastPass credentials URI includes the search query', () {
    final uri = vaultOpenUri(
      keeper: VaultConnectorId.lastpass,
      query: 'old@school.edu',
      account: const AccountItem(
        id: 'a1',
        name: 'Stripe',
        host: 'stripe.com',
        username: 'old@school.edu',
      ),
    );
    expect(uri, contains('search='));
    expect(uri, contains('&'));
  });
}
