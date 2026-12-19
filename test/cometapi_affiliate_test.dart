import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/ai/client.dart';
import 'package:ive_moved/ai/key_store.dart';
import 'package:ive_moved/ai/providers.dart';
import 'package:ive_moved/ai/transport.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/pages/settings_page.dart';

class _RecordingTransport implements AiTransport {
  AiHttpRequest? last;
  AiHttpResponse next = const AiHttpResponse(
    statusCode: 200,
    body:
        '{"choices":[{"message":{"content":"{\\"path\\":\\"/email\\",\\"steps\\":[\\"Open\\"],\\"summary\\":\\"ok\\"}"}}]}',
  );

  @override
  Future<AiHttpResponse> send(AiHttpRequest request) async {
    last = request;
    return next;
  }
}

Widget _wrap(Widget child) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

void main() {
  test('CometAPI is the only signup affiliate and uses the Tolt console link', () {
    expect(cometApiSignupUrl, 'https://www.cometapi.com/console/?ref=spencer');
    final comet = providerById('cometapi');
    expect(comet.label, 'CometAPI');
    expect(comet.defaultBaseUrl, 'https://api.cometapi.com/v1');
    expect(comet.signupUrl, cometApiSignupUrl);
    expect(
      aiProviders.where((p) => p.signupUrl != null).map((p) => p.id),
      ['cometapi'],
    );
  });

  test('CometAPI requests hit api.cometapi.com when no leftover base URL',
      () async {
    final transport = _RecordingTransport();
    final client = AiClient(transport: transport);
    await client.suggestSteps(
      settings: const AiSettings(
        providerId: 'cometapi',
        apiKey: 'ck-test',
      ),
      host: 'example.com',
    );
    expect(transport.last!.url, contains('api.cometapi.com'));
    expect(transport.last!.headers['Authorization'], 'Bearer ck-test');
  });

  testWidgets('empty API key shows a beginner primer, not the marketing homepage',
      (tester) async {
    await tester.pumpWidget(
      _wrap(
        SettingsPage(
          settings: const AiSettings(),
          onSave: (_) async {},
          onBack: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Don’t have a key yet?'), findsOneWidget);
    expect(find.textContaining('password from CometAPI'), findsOneWidget);
    expect(find.textContaining('Skip the banners and model lists'), findsOneWidget);
    expect(find.text('Open CometAPI signup'), findsOneWidget);
    expect(find.byKey(const Key('ai-enroll-cometapi')), findsOneWidget);
    expect(find.textContaining('You pay CometAPI, not I’ve Moved'), findsOneWidget);
    expect(
      find.textContaining('https://www.cometapi.com/?ref=spencer'),
      findsNothing,
    );
  });

  testWidgets('CometAPI selection discloses the commission', (tester) async {
    await tester.pumpWidget(
      _wrap(
        SettingsPage(
          settings: const AiSettings(providerId: 'cometapi'),
          onSave: (_) async {},
          onBack: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('CometAPI'), findsOneWidget);
    expect(
      find.textContaining('You pay CometAPI, not I’ve Moved'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Spencer Fields Software a commission'),
      findsOneWidget,
    );
    expect(
      find.textContaining('never receives your API key'),
      findsOneWidget,
    );
    expect(
      find.textContaining('email on that billed account'),
      findsOneWidget,
    );
    expect(
      find.textContaining('whether the referral is active'),
      findsOneWidget,
    );
  });
}
