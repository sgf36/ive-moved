import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/vault/bitwarden_cli.dart';
import 'package:ive_moved/vault/connector.dart';
import 'package:ive_moved/vault/connectors.dart';
import 'package:ive_moved/vault/keeper_cli.dart';
import 'package:ive_moved/vault/keepassxc_cli.dart';
import 'package:ive_moved/vault/lastpass_cli.dart';
import 'package:ive_moved/vault/nordpass_cli.dart';
import 'package:ive_moved/vault/onepassword_cli.dart';
import 'package:ive_moved/vault/process_util.dart';
import 'package:ive_moved/vault/protonpass_cli.dart';

void main() {
  test('registry lists every keeper', () {
    final connectors = allVaultConnectors();
    expect(
      connectors.map((c) => c.id).toSet(),
      containsAll(VaultConnectorId.values),
    );
    expect(
      connectors.where((c) => c.writeKind == VaultWriteKind.direct).length,
      7,
    );
    expect(
      [
        for (final c in connectors)
          if (c.writeKind == VaultWriteKind.direct) c.id
      ],
      containsAll([
        VaultConnectorId.onePassword,
        VaultConnectorId.bitwarden,
        VaultConnectorId.lastpass,
        VaultConnectorId.keepassxc,
        VaultConnectorId.nordpass,
        VaultConnectorId.protonPass,
        VaultConnectorId.keeper,
      ]),
    );
  });

  test('csv connectors throw use_csv', () async {
    final dashlane = allVaultConnectors()
        .firstWhere((c) => c.id == VaultConnectorId.dashlane);
    expect(dashlane.writeKind, VaultWriteKind.csvImportReady);
    expect(await dashlane.isDirectAvailable(), isFalse);
    expect(
      () => dashlane.updateUsernames(const []),
      throwsA(
        isA<VaultConnectorException>()
            .having((e) => e.code, 'code', 'use_csv'),
      ),
    );
  });

  test('preferVaultConnector picks first direct-available', () async {
    final connectors = allVaultConnectors(
      onePassword: OnePasswordCli(whichOp: () async => null),
      bitwarden: BitwardenCli(whichBw: () async => 'bw'),
      lastpass: LastPassCli(whichLpass: () async => null),
      keepassxc: KeePassXcCli(whichCli: () async => null),
      nordpass: NordPassCli(whichNp: () async => null),
      protonPass: ProtonPassCli(whichPassCli: () async => null),
      keeper: KeeperCli(whichKeeper: () async => null),
    );
    final preferred = await preferVaultConnector(connectors);
    expect(preferred.id, VaultConnectorId.bitwarden);
  });

  test('BitwardenCli edits matching login', () async {
    final calls = <List<String>>[];
    final cli = BitwardenCli(
      whichBw: () async => 'bw',
      sessionFromEnv: () => 'session-token',
      run: (exe, args, {environment, stdinBytes}) async {
        calls.add(args);
        if (args.first == 'list') {
          return ProcessResult(
            0,
            0,
            jsonEncode([
              {
                'id': 'login-1',
                'type': 1,
                'login': {
                  'username': 'old@school.edu',
                  'uris': [
                    {'uri': 'https://stripe.com'},
                  ],
                },
              },
              {
                'id': 'note-1',
                'type': 2,
              },
            ]),
            '',
          );
        }
        if (args.first == 'edit') {
          expect(args[1], 'item');
          expect(args[2], 'login-1');
          final decoded = jsonDecode(
            utf8.decode(base64Decode(args[3])),
          ) as Map;
          expect(decoded['login']['username'], 'new@example.com');
          return ProcessResult(0, 0, '{}', '');
        }
        return ProcessResult(0, 1, '', 'unexpected');
      },
    );

    final result = await cli.updateUsernames(
      updates: [
        (
          host: 'stripe.com',
          findUsername: 'old@school.edu',
          newUsername: 'new@example.com',
        ),
      ],
    );
    expect(result.updated, 1);
    expect(calls.any((a) => a.first == 'edit'), isTrue);
  });

  test('BitwardenCli requires session', () async {
    final cli = BitwardenCli(
      whichBw: () async => 'bw',
      sessionFromEnv: () => null,
      run: (exe, args, {environment, stdinBytes}) async =>
          ProcessResult(0, 0, '[]', ''),
    );
    expect(
      () => cli.updateUsernames(
        updates: [
          (
            host: 'a.com',
            findUsername: 'a@b.com',
            newUsername: 'c@d.com',
          ),
        ],
      ),
      throwsA(
        isA<BitwardenException>()
            .having((e) => e.code, 'code', 'not_unlocked'),
      ),
    );
  });

  test('LastPassCli edits matching login', () async {
    final cli = LastPassCli(
      whichLpass: () async => 'lpass',
      run: (exe, args, {environment, stdinBytes}) async {
        if (args.first == 'status') {
          return ProcessResult(0, 0, 'Logged in', '');
        }
        if (args.first == 'ls') {
          return ProcessResult(0, 0, '111\n222\n', '');
        }
        if (args.first == 'show' && args.contains('111')) {
          return ProcessResult(
            0,
            0,
            jsonEncode([
              {
                'id': '111',
                'username': 'old@school.edu',
                'url': 'https://stripe.com/login',
              }
            ]),
            '',
          );
        }
        if (args.first == 'show' && args.contains('222')) {
          return ProcessResult(
            0,
            0,
            jsonEncode([
              {
                'id': '222',
                'username': 'other@x.com',
                'url': 'https://other.com',
              }
            ]),
            '',
          );
        }
        if (args.first == 'edit') {
          expect(args.contains('--username=new@example.com'), isTrue);
          expect(args.last, '111');
          return ProcessResult(0, 0, '', '');
        }
        return ProcessResult(0, 1, '', 'unexpected ${args.join(' ')}');
      },
    );

    final result = await cli.updateUsernames(
      updates: [
        (
          host: 'stripe.com',
          findUsername: 'old@school.edu',
          newUsername: 'new@example.com',
        ),
      ],
    );
    expect(result.updated, 1);
  });

  test('KeePassXcCli requires database path', () async {
    final cli = KeePassXcCli(
      whichCli: () async => 'keepassxc-cli',
      databasePath: null,
      masterPassword: 'secret',
      run: (exe, args, {environment, stdinBytes}) async =>
          ProcessResult(0, 0, '', ''),
    );
    expect(
      () => cli.updateUsernames(
        updates: [
          (
            host: 'a.com',
            findUsername: 'a@b.com',
            newUsername: 'c@d.com',
          ),
        ],
      ),
      throwsA(
        isA<KeePassXcException>()
            .having((e) => e.code, 'code', 'need_database'),
      ),
    );
  });

  test('OnePasswordConnector wraps CLI errors', () async {
    final connector = OnePasswordConnector(
      OnePasswordCli(whichOp: () async => null),
    );
    expect(connector.writeKind, VaultWriteKind.direct);
    expect(await connector.isDirectAvailable(), isFalse);
    expect(
      () => connector.updateUsernames([
        const VaultUsernameUpdate(
          host: 'a.com',
          findUsername: 'a@b.com',
          newUsername: 'c@d.com',
        ),
      ]),
      throwsA(
        isA<VaultConnectorException>()
            .having((e) => e.code, 'code', 'cli_missing'),
      ),
    );
  });

  test('findExecutable prefers an existing windowsExtra path', () async {
    final op = File(
      r'C:\Users\SpencerFields\AppData\Local\Microsoft\WinGet\Links\op.exe',
    );
    final path = await findExecutable(
      'definitely-missing-cli-xyz',
      windowsExtra: [op.path],
      run: (exe, args, {environment, stdinBytes}) async =>
          ProcessResult(0, 1, '', ''),
    );
    if (await op.exists()) {
      expect(path, op.path);
    } else {
      expect(path, isNull);
    }
  });

  test('NordPassCli edits matching login', () async {
    final cli = NordPassCli(
      whichNp: () async => 'np',
      run: (exe, args, {environment, stdinBytes}) async {
        if (args.take(2).join(' ') == 'item list') {
          return ProcessResult(
            0,
            0,
            jsonEncode([
              {
                'id': 'np-1',
                'username': 'old@school.edu',
                'url': 'https://stripe.com',
              },
              {
                'id': 'np-2',
                'username': 'other@x.com',
                'url': 'https://other.com',
              },
            ]),
            '',
          );
        }
        if (args.take(2).join(' ') == 'item edit') {
          expect(args[2], 'np-1');
          expect(args.contains('--username'), isTrue);
          expect(args.contains('new@example.com'), isTrue);
          return ProcessResult(0, 0, '', '');
        }
        return ProcessResult(0, 1, '', 'unexpected ${args.join(' ')}');
      },
    );
    final result = await cli.updateUsernames(
      updates: [
        (
          host: 'stripe.com',
          findUsername: 'old@school.edu',
          newUsername: 'new@example.com',
        ),
      ],
    );
    expect(result.updated, 1);
  });

  test('ProtonPassCli edits matching login email', () async {
    final cli = ProtonPassCli(
      whichPassCli: () async => 'pass-cli',
      run: (exe, args, {environment, stdinBytes}) async {
        if (args.take(2).join(' ') == 'vault list') {
          return ProcessResult(
            0,
            0,
            jsonEncode([
              {'share_id': 'share-1', 'name': 'Personal'},
            ]),
            '',
          );
        }
        if (args.take(2).join(' ') == 'item list') {
          return ProcessResult(
            0,
            0,
            jsonEncode({
              'items': [
                {'item_id': 'item-1'},
              ],
            }),
            '',
          );
        }
        if (args.take(2).join(' ') == 'item view') {
          return ProcessResult(
            0,
            0,
            jsonEncode({
              'item_id': 'item-1',
              'username': '',
              'email': 'old@school.edu',
              'urls': ['https://stripe.com/login'],
            }),
            '',
          );
        }
        if (args.take(2).join(' ') == 'item update') {
          expect(args.contains('--field'), isTrue);
          expect(args.any((a) => a.startsWith('email=new@example.com')), isTrue);
          return ProcessResult(0, 0, '', '');
        }
        return ProcessResult(0, 1, '', 'unexpected ${args.join(' ')}');
      },
    );
    final result = await cli.updateUsernames(
      updates: [
        (
          host: 'stripe.com',
          findUsername: 'old@school.edu',
          newUsername: 'new@example.com',
        ),
      ],
    );
    expect(result.updated, 1);
  });

  test('KeeperCli edits matching login', () async {
    final cli = KeeperCli(
      whichKeeper: () async => 'keeper',
      run: (exe, args, {environment, stdinBytes}) async {
        if (args.first == 'list') {
          return ProcessResult(
            0,
            0,
            jsonEncode([
              {
                'record_uid': 'uid-1',
                'login': 'old@school.edu',
                'login_url': 'https://stripe.com',
              },
            ]),
            '',
          );
        }
        if (args.first == 'record-update') {
          expect(args.contains('-r'), isTrue);
          expect(args.contains('uid-1'), isTrue);
          expect(args.contains('login=new@example.com'), isTrue);
          return ProcessResult(0, 0, '', '');
        }
        return ProcessResult(0, 1, '', 'unexpected ${args.join(' ')}');
      },
    );
    final result = await cli.updateUsernames(
      updates: [
        (
          host: 'stripe.com',
          findUsername: 'old@school.edu',
          newUsername: 'new@example.com',
        ),
      ],
    );
    expect(result.updated, 1);
  });
}
