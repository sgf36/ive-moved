import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/ai/client.dart';
import 'package:ive_moved/ai/key_store.dart';
import 'package:ive_moved/ai/providers.dart';
import 'package:ive_moved/ai/transport.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/pages/settings_page.dart';
import 'package:ive_moved/theme.dart';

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
  test(
    'CometAPI is the only signup affiliate and uses the Tolt console link',
    () {
      expect(
        cometApiSignupUrl,
        'https://www.cometapi.com/console/?ref=spencer',
      );
      final comet = providerById('cometapi');
      expect(comet.label, 'CometAPI');
      expect(comet.defaultBaseUrl, 'https://api.cometapi.com/v1');
      expect(comet.signupUrl, cometApiSignupUrl);
      expect(aiProviders.where((p) => p.signupUrl != null).map((p) => p.id), [
        'cometapi',
      ]);
    },
  );

  test(
    'CometAPI requests hit api.cometapi.com when no leftover base URL',
    () async {
      final transport = _RecordingTransport();
      final client = AiClient(transport: transport);
      await client.suggestSteps(
        settings: const AiSettings(
          providerId: 'cometapi',
          apiKey: 'ck-test',
          model: 'auto',
        ),
        host: 'example.com',
      );
      expect(transport.last!.url, contains('api.cometapi.com'));
      expect(transport.last!.headers['Authorization'], 'Bearer ck-test');
    },
  );

  testWidgets(
    'empty API key shows a beginner primer, not the marketing homepage',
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
      expect(
        find.textContaining('Skip the banners and model lists'),
        findsOneWidget,
      );
      expect(find.text('Open CometAPI signup'), findsOneWidget);
      expect(find.byKey(const Key('ai-enroll-cometapi')), findsOneWidget);
      expect(
        find.textContaining('You pay CometAPI, not I’ve Moved'),
        findsOneWidget,
      );
      expect(
        find.textContaining('https://www.cometapi.com/?ref=spencer'),
        findsNothing,
      );
    },
  );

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
    expect(find.textContaining('never receives your API key'), findsOneWidget);
    expect(find.textContaining('email on that billed account'), findsOneWidget);
    expect(
      find.textContaining('whether the referral is active'),
      findsOneWidget,
    );
  });

  testWidgets('Test connection uses the form values and reports both AI uses', (
    tester,
  ) async {
    AiSettings? seen;
    await tester.pumpWidget(
      _wrap(
        SettingsPage(
          settings: const AiSettings(
            providerId: 'cometapi',
            apiKey: 'ck-test',
            model: 'auto',
          ),
          onSave: (_) async {},
          onBack: () {},
          onTestConnection: (settings) async {
            seen = settings;
            return const AiConnectionCheck.ok();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ai-test-connection')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('ai-test-connection')));
    await tester.tap(find.byKey(const Key('ai-test-connection')));
    await tester.pumpAndSettle();

    expect(seen, isNotNull);
    expect(seen!.providerId, 'cometapi');
    expect(seen!.apiKey, 'ck-test');
    expect(seen!.model, 'auto');
    expect(find.byKey(const Key('ai-test-result')), findsOneWidget);
    expect(
      find.textContaining('suggest login steps and research'),
      findsOneWidget,
    );
  });

  testWidgets('Test connection asks for a key before calling the provider', (
    tester,
  ) async {
    var called = false;
    await tester.pumpWidget(
      _wrap(
        SettingsPage(
          settings: const AiSettings(),
          onSave: (_) async {},
          onBack: () {},
          onTestConnection: (_) async {
            called = true;
            return const AiConnectionCheck.ok();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('ai-test-connection')));
    await tester.tap(find.byKey(const Key('ai-test-connection')));
    await tester.pumpAndSettle();
    expect(called, isFalse);
    expect(find.text('Paste an API key first.'), findsOneWidget);
  });

  testWidgets('Find models lists the connection and asks the user to choose', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        SettingsPage(
          settings: const AiSettings(
            providerId: 'anthropic',
            apiKey: 'ant-key',
          ),
          onSave: (_) async {},
          onBack: () {},
          onListModels: (settings) async {
            expect(settings.providerId, 'anthropic');
            expect(settings.apiKey, 'ant-key');
            return const AiModelList(
              providerId: 'anthropic',
              providerLabel: 'Anthropic',
              models: ['claude-test', 'claude-other'],
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('does not pick one for you'), findsOneWidget);
    expect(
      find.textContaining('Anthropic offers these models'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.byKey(const Key('ai-find-models')));
    await tester.tap(find.byKey(const Key('ai-find-models')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Anthropic offers these models'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.byKey(const Key('ai-model-claude-test')));
    await tester.tap(find.byKey(const Key('ai-model-claude-test')));
    await tester.pumpAndSettle();
    expect(find.text('Using claude-test'), findsOneWidget);
    expect(find.byKey(const Key('ai-model-selected-mark')), findsOneWidget);
    final selected = tester.widget<Material>(
      find.descendant(
        of: find.byKey(const Key('ai-model-claude-test')),
        matching: find.byType(Material),
      ),
    );
    expect(selected.color, Imoved.ink);
  });
}
