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
    final reader = OutlookDesktopReader(
      writeScript: (contents) async {
        final file = File(
          '${Directory.systemTemp.path}${Platform.pathSeparator}'
          'ive_moved_send_test.ps1',
        );
        await file.writeAsString(contents);
        return file;
      },
      runProcess: (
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
        payloadContents = await File(arguments[pathIndex + 1]).readAsString();
        return ProcessResult(1, 0, '{"ok":true}', '');
      },
    );

    await reader.sendMail(
      to: 'friend@gmail.com',
      subject: "I've moved — please use my new email",
      bodyText: 'Hello,\nPlease use new@example.com',
      accountEmail: 'old@work.example',
    );

    expect(args, contains('-File'));
    expect(payloadContents, contains('friend@gmail.com'));
    expect(payloadContents, contains('old@work.example'));
    expect(payloadContents, contains('Hello'));
  });
}
