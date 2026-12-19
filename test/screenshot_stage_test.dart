import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/ai/key_store.dart';
import 'package:ive_moved/ai/transport.dart';
import 'package:ive_moved/app.dart';
import 'package:ive_moved/mail/http_client.dart';
import 'package:ive_moved/mail/token_store.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/price.dart';
import 'package:ive_moved/purchase/purchase_service.dart';
import 'package:ive_moved/store.dart';

class _NoNetworkTransport implements AiTransport {
  @override
  Future<AiHttpResponse> send(AiHttpRequest request) async {
    fail('Tests must not hit the network: ${request.url}');
  }
}

class _NoMailHttp implements MailHttp {
  @override
  Future<MailHttpResponse> send(MailHttpRequest request) async {
    fail('Tests must not hit the network: ${request.url}');
  }
}

final _fixtureRun = MigrationRun(
  id: 'fixture-demo-move',
  oldEmail: 'alex@oldmail.example',
  newEmail: 'alex@newmail.example',
  startedOn: DateTime.utc(2026, 12, 1),
  accounts: const [
    AccountItem(
      id: 'acc-github',
      name: 'GitHub',
      host: 'github.com',
      username: 'alex@oldmail.example',
      path: '/settings/emails',
    ),
  ],
);

Future<void> _pumpStage(WidgetTester tester, String stage) async {
  tester.view.physicalSize = const Size(1240, 840);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    IveMovedApp(
      store: MemoryStore([_fixtureRun]),
      aiKeyStore: MemoryAiKeyStore(),
      aiTransport: _NoNetworkTransport(),
      mailHttp: _NoMailHttp(),
      mailTokens: MemoryMailTokenStore(),
      purchase: MemoryPurchaseService(autoGrantInDebug: false),
      priceSource: PriceSource(localeName: 'en_US'),
      showDevelopmentNote: false,
      showStartupAnimation: false,
      locale: const Locale('en'),
      screenshotStage: stage,
      guidedStepsOpen: stage == 'purchase' ? false : true,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('screenshot start shows the first-run form', (tester) async {
    await _pumpStage(tester, 'start');
    expect(find.text('Start this move'), findsOneWidget);
    expect(find.text('GitHub'), findsNothing);
  });

  testWidgets('screenshot run shows the inventory', (tester) async {
    await _pumpStage(tester, 'run');
    expect(find.text('GitHub'), findsWidgets);
  });

  testWidgets('screenshot account opens one login', (tester) async {
    await _pumpStage(tester, 'account');
    expect(find.text('GitHub'), findsWidgets);
    expect(find.textContaining('github.com'), findsWidgets);
  });

  testWidgets('screenshot mailbox opens mailbox connect', (tester) async {
    await _pumpStage(tester, 'mailbox');
    expect(find.textContaining('Mailbox'), findsWidgets);
  });

  testWidgets('screenshot purchase shows the paywall', (tester) async {
    await _pumpStage(tester, 'purchase');
    expect(find.textContaining('\$49.99'), findsOneWidget);
  });
}
