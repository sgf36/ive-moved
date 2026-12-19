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
}
