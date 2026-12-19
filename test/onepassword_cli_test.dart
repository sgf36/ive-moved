import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/vault/onepassword_cli.dart';

void main() {
  test('updateUsernames edits matching login via op', () async {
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
        if (args.first == 'item' && args[1] == 'list') {
          return ProcessResult(
            0,
            0,
            jsonEncode([
              {'id': 'item-1'},
              {'id': 'item-2'},
            ]),
            '',
          );
        }
        if (args.first == 'item' && args[1] == 'get' && args[2] == 'item-1') {
          return ProcessResult(
            0,
            0,
            jsonEncode({
              'id': 'item-1',
              'fields': [
                {'id': 'username', 'value': 'old@school.edu'},
              ],
              'urls': [
                {'href': 'https://stripe.com/login'},
              ],
            }),
            '',
          );
        }
        if (args.first == 'item' && args[1] == 'get' && args[2] == 'item-2') {
          return ProcessResult(
            0,
            0,
            jsonEncode({
              'id': 'item-2',
              'fields': [
                {'id': 'username', 'value': 'other@example.com'},
              ],
              'urls': [
                {'href': 'https://other.com'},
              ],
            }),
            '',
          );
        }
        if (args.first == 'item' && args[1] == 'edit') {
          expect(args[2], 'item-1');
          expect(args[3], 'username=new@example.com');
          return ProcessResult(0, 0, '{}', '');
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
    expect(calls.any((a) => a.contains('edit')), isTrue);
  });

  test('empty account list is CLI integration, not signed-in', () async {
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
        expect(args.take(2).toList(), ['account', 'list']);
        return ProcessResult(0, 0, jsonEncode(const []), '');
      },
    );
    expect(
      () => cli.statusLine(),
      throwsA(
        isA<OnePasswordException>()
            .having((e) => e.code, 'code', 'op_cli_integration'),
      ),
    );
  });

  test('missing CLI surfaces cli_missing', () async {
    final cli = OnePasswordCli(whichOp: () async => null);
    expect(await cli.isAvailable(), isFalse);
    expect(
      () => cli.updateUsernames(
        updates: [
          (
            host: 'stripe.com',
            findUsername: 'a@b.com',
            newUsername: 'c@d.com',
          ),
        ],
      ),
      throwsA(
        isA<OnePasswordException>().having((e) => e.code, 'code', 'cli_missing'),
      ),
    );
  });
}
