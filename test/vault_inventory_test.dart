import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/priority.dart';
import 'package:ive_moved/vault/bitwarden_cli.dart';
import 'package:ive_moved/vault/connector.dart';
import 'package:ive_moved/vault/connectors.dart';
import 'package:ive_moved/vault/onepassword_cli.dart';
import 'package:ive_moved/vault_csv.dart';

void main() {
  test('csv connectors throw use_csv from listLogins', () async {
    final dashlane = allVaultConnectors()
        .firstWhere((c) => c.id == VaultConnectorId.dashlane);
    expect(dashlane.supportsInventory, isFalse);
    expect(
      () => dashlane.listLogins(),
      throwsA(
        isA<VaultConnectorException>()
            .having((e) => e.code, 'code', 'use_csv'),
      ),
    );
  });

  test('1Password and Bitwarden connectors advertise inventory', () {
    final connectors = allVaultConnectors();
    expect(
      connectors.firstWhere((c) => c.id == VaultConnectorId.onePassword)
          .supportsInventory,
      isTrue,
    );
    expect(
      connectors.firstWhere((c) => c.id == VaultConnectorId.bitwarden)
          .supportsInventory,
      isTrue,
    );
    expect(
      connectors.firstWhere((c) => c.id == VaultConnectorId.lastpass)
          .supportsInventory,
      isTrue,
    );
    expect(
      connectors.firstWhere((c) => c.id == VaultConnectorId.keepassxc)
          .supportsInventory,
      isFalse,
    );
  });

  test('OnePasswordCli listLogins uses list JSON only — no item get, no password',
      () async {
    final calls = <List<String>>[];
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
        calls.add(args);
        if (args.contains('list')) {
          return ProcessResult(
            0,
            0,
            jsonEncode([
              {
                'id': 'abc',
                'title': 'GitHub',
                'additional_information': 'alex@oldmail.example',
                'urls': [
                  {'href': 'https://github.com'},
                ],
                'updated_at': '2026-11-01T12:00:00Z',
              },
              {
                'id': 'skip',
                'title': 'No user',
                'urls': [
                  {'href': 'https://example.com'},
                ],
              },
            ]),
            '',
          );
        }
        fail('must not call ${args.join(' ')}');
      },
    );
    final items = await cli.listLogins();
    expect(items, hasLength(1));
    expect(items.first.username, 'alex@oldmail.example');
    expect(items.first.urls.first, contains('github.com'));
    expect(calls.every((a) => !a.contains('get')), isTrue);
  });

  test('BitwardenCli listLogins drops password and totp', () async {
    final cli = BitwardenCli(
      whichBw: () async => 'bw',
      sessionFromEnv: () => 'session-token',
      run: (exe, args, {environment, stdinBytes}) async {
        expect(args, ['list', 'items']);
        return ProcessResult(
          0,
          0,
          jsonEncode([
            {
              'id': 'login-1',
              'type': 1,
              'name': 'Stripe',
              'revisionDate': '2026-10-02T00:00:00.000Z',
              'login': {
                'username': 'old@school.edu',
                'password': 'secret-must-not-leak',
                'totp': 'otpauth://x',
                'uris': [
                  {'uri': 'https://stripe.com'},
                ],
              },
            },
          ]),
          '',
        );
      },
    );
    final items = await cli.listLogins();
    expect(items, hasLength(1));
    expect(items.first.username, 'old@school.edu');
    expect(items.first.title, 'Stripe');
    expect(items.first.uris, ['https://stripe.com']);
  });

  test('draftsFromVaultLogins feed lastUsed into priority', () {
    final result = draftsFromVaultLogins([
      VaultLogin(
        id: '1',
        title: 'GitHub',
        host: 'github.com',
        username: 'alex@oldmail.example',
        lastUsed: DateTime.utc(2026, 11, 1),
      ),
      VaultLogin(
        id: '2',
        title: 'Unused',
        host: 'unused.example',
        username: 'other@x.com',
      ),
    ]);
    expect(result.ok, isTrue);
    expect(result.accounts.first.lastUsed, DateTime.utc(2026, 11, 1));
    final accounts = [
      for (final draft in result.accounts)
        AccountItem(
          id: draft.host,
          name: draft.name,
          host: draft.host,
          username: draft.username,
          lastUsed: draft.lastUsed,
        ),
    ];
    final sorted = sortByPriority(accounts, 'alex@oldmail.example');
    expect(sorted.first.host, 'github.com');
  });
}
