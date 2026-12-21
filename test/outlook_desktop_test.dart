import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/mail/outlook_desktop.dart';

void main() {
  test('parseOutlookDesktopPayload reads correspondents', () {
    const raw = '''
{"ok":true,"matchedAccount":true,"correspondents":[
  {"email":"Billing@Stripe.com","displayName":"Stripe","messageCount":4,"lastSeen":"2026-12-01T12:00:00.000Z"},
  {"email":"noreply@x.com","displayName":"No","messageCount":9,"lastSeen":null},
  {"email":"hello@notion.so","displayName":"Notion","messageCount":2,"lastSeen":"2026-11-01T00:00:00.000Z"}
]}
''';
    final people = parseOutlookDesktopPayload(raw);
    expect(people.length, 2);
    expect(people.first.email, 'billing@stripe.com');
    expect(people.first.messageCount, 4);
    expect(people.first.lastSeen, isNotNull);
    expect(people[1].email, 'hello@notion.so');
  });

  test('parseOutlookDesktopPayload maps failure codes', () {
    expect(
      () => parseOutlookDesktopPayload(
        '{"ok":false,"code":"outlook_missing","message":"Class not registered"}',
      ),
      throwsA(
        isA<OutlookDesktopException>().having(
          (e) => e.code,
          'code',
          'outlook_missing',
        ),
      ),
    );
  });

  test('outlookDesktopSupported is Windows-only', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(outlookDesktopSupported(), !kIsWeb && Platform.isWindows);
  });

  test('parseOutlookDesktopAccountsPayload lists SMTP identities', () {
    const raw = '''
{"ok":true,"accounts":[
  {"email":"Work@Contoso.com","displayName":"Work"},
  {"email":"work@contoso.com","displayName":"Duplicate"},
  {"email":"personal@outlook.com","displayName":""}
]}
''';
    final accounts = parseOutlookDesktopAccountsPayload(raw);
    expect(accounts.length, 2);
    expect(accounts.first.email, 'work@contoso.com');
    expect(accounts.first.displayName, 'Work');
    expect(accounts.last.email, 'personal@outlook.com');
  });

  test('parseOutlookDesktopAccountsPayload unwraps a single account object', () {
    final accounts = parseOutlookDesktopAccountsPayload(
      '{"ok":true,"accounts":{"email":"only@contoso.com","displayName":"Only"}}',
    );
    expect(accounts.single.email, 'only@contoso.com');
  });

  test('parseOutlookDesktopSendPayload accepts ok', () {
    parseOutlookDesktopSendPayload('{"ok":true}');
  });

  test('parseOutlookDesktopSendPayload maps failure codes', () {
    expect(
      () => parseOutlookDesktopSendPayload(
        '{"ok":false,"code":"outlook_missing","message":"Class not registered"}',
      ),
      throwsA(
        isA<OutlookDesktopException>().having(
          (e) => e.code,
          'code',
          'outlook_missing',
        ),
      ),
    );
  });

  test('sendMail shells to classic Outlook with a payload file', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    if (!Platform.isWindows) return;

    late List<String> args;
    String? payloadContents;
    String? scriptContents;
    final reader = OutlookDesktopReader(
      writeScript: (contents) async {
        scriptContents = contents;
        final file = File(
          '${Directory.systemTemp.path}${Platform.pathSeparator}'
          'ive_moved_send_test.ps1',
        );
        await file.writeAsString(contents);
        return file;
      },
      runProcess:
          (
            executable,
            arguments, {
            String? workingDirectory,
            Map<String, String>? environment,
            bool includeParentEnvironment = true,
            bool runInShell = false,
            Encoding? stdoutEncoding,
            Encoding? stderrEncoding,
          }) async {
            args = arguments;
            final pathIndex = arguments.indexOf('-PayloadPath');
            expect(pathIndex, greaterThan(-1));
            payloadContents = await File(
              arguments[pathIndex + 1],
            ).readAsString();
            return ProcessResult(1, 0, '{"ok":true}', '');
          },
    );

    await reader.sendMail(
      to: 'friend@gmail.com',
      subject: "I've moved — please use my new email",
      bodyText: 'Hello,\nPlease use new@example.com',
      accountEmail: 'old@work.example',
      replyTo: 'new@example.com',
    );

    expect(args, contains('-File'));
    expect(payloadContents, contains('friend@gmail.com'));
    expect(payloadContents, contains('old@work.example'));
    expect(payloadContents, contains('new@example.com'));
    expect(payloadContents, contains('Hello'));
    expect(scriptContents, contains('GetDefaultFolder(16)'));
    expect(scriptContents, contains('SendUsingAccount'));
    expect(scriptContents, contains('/Reply-To'));
    expect(scriptContents, contains(r'$item.Save()'));
    expect(scriptContents, contains('Parent.StoreID'));
    expect(scriptContents, contains('SenderEmailAddress'));
    expect(scriptContents, contains(r'$ns.Accounts.Item($matchedIndex)'));
    expect(scriptContents, contains(r'if ($using -and $using.Trim()'));
    expect(scriptContents, isNot(contains(r'if (-not $using -or $using.Trim()')));
    expect(scriptContents, isNot(contains('.ResolveAll(')));
    expect(scriptContents, isNot(contains('CreateItem(0)')));
  });

  test('COM inventory walks mail folders, not Inbox alone', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    if (!Platform.isWindows) return;

    String? script;
    final reader = OutlookDesktopReader(
      writeScript: (contents) async {
        script = contents;
        final file = File(
          '${Directory.systemTemp.path}${Platform.pathSeparator}'
          'ive_moved_inventory_test.ps1',
        );
        await file.writeAsString(contents);
        return file;
      },
      runProcess:
          (
            executable,
            arguments, {
            String? workingDirectory,
            Map<String, String>? environment,
            bool includeParentEnvironment = true,
            bool runInShell = false,
            Encoding? stdoutEncoding,
            Encoding? stderrEncoding,
          }) async {
            return ProcessResult(
              1,
              0,
              '{"ok":true,"matchedAccount":true,"correspondents":[]}',
              '',
            );
          },
    );

    await reader.listRecentCorrespondents(accountEmail: 'old@work.example');
    expect(script, isNotNull);
    expect(script, contains('Get-StoreMailFolders'));
    expect(script, contains('Add-MailFolders'));
    expect(script, contains('Test-OriginallyToLeaving'));
    expect(script, isNot(contains('Get-StoreInbox')));
  });

  test('sendMail refuses to send without a chosen account', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    if (!Platform.isWindows) return;

    final reader = OutlookDesktopReader(
      runProcess:
          (
            executable,
            arguments, {
            String? workingDirectory,
            Map<String, String>? environment,
            bool includeParentEnvironment = true,
            bool runInShell = false,
            Encoding? stdoutEncoding,
            Encoding? stderrEncoding,
          }) async {
            fail('COM send must not run without an account');
          },
    );

    expect(
      () => reader.sendMail(
        to: 'friend@gmail.com',
        subject: 'Hi',
        bodyText: 'Hello',
      ),
      throwsA(
        isA<OutlookDesktopException>().having(
          (e) => e.code,
          'code',
          'outlook_no_account',
        ),
      ),
    );
  });
}
