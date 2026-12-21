import 'package:flutter/gestures.dart';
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
import 'package:ive_moved/theme.dart';
import 'package:ive_moved/widgets.dart';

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

final _run = MigrationRun(
  id: 'fixture-demo-move',
  oldEmail: 'alex@oldmail.example',
  newEmail: 'alex@newmail.example',
  startedOn: DateTime.utc(2026, 12, 1),
  mailRead: true,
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

Future<void> _pumpApp(
  WidgetTester tester, {
  required Size size,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    IveMovedApp(
      store: MemoryStore([_run]),
      aiKeyStore: MemoryAiKeyStore(),
      aiTransport: _NoNetworkTransport(),
      mailHttp: _NoMailHttp(),
      mailTokens: MemoryMailTokenStore(),
      purchase: MemoryPurchaseService(autoGrantInDebug: false),
      priceSource: PriceSource(localeName: 'en_US'),
      showDevelopmentNote: false,
      showStartupAnimation: false,
      locale: const Locale('en'),
      guidedStepsOpen: true,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('scroll behavior accepts a finger and a stylus', () {
    const behavior = ImovedScrollBehavior();
    expect(behavior.dragDevices, contains(PointerDeviceKind.touch));
    expect(behavior.dragDevices, contains(PointerDeviceKind.stylus));
    expect(behavior.dragDevices, contains(PointerDeviceKind.trackpad));
    expect(behavior.dragDevices, isNot(contains(PointerDeviceKind.mouse)));
  });

  testWidgets('quiet actions keep a 48px tap target', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: Imoved.theme(),
        home: Scaffold(
          body: QuietButton(label: 'Back', onPressed: () {}),
        ),
      ),
    );
    final size = tester.getSize(find.byType(QuietButton));
    expect(size.height, greaterThanOrEqualTo(Imoved.minTap));
  });

  testWidgets('wide window keeps the move rail', (tester) async {
    await _pumpApp(tester, size: const Size(1240, 840));
    expect(find.byKey(const Key('move-rail')), findsOneWidget);
    expect(find.byKey(const Key('open-moves')), findsNothing);
  });

  testWidgets('empty home on a wide window still uses the move rail', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1240, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      IveMovedApp(
        store: MemoryStore(),
        aiKeyStore: MemoryAiKeyStore(),
        aiTransport: _NoNetworkTransport(),
        mailHttp: _NoMailHttp(),
        mailTokens: MemoryMailTokenStore(),
        purchase: MemoryPurchaseService(),
        priceSource: PriceSource(localeName: 'en_US'),
        showDevelopmentNote: false,
        showStartupAnimation: false,
        locale: const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('move-rail')), findsOneWidget);
    expect(find.text('Where should mail go?'), findsOneWidget);
    expect(find.text('How an email move works'), findsOneWidget);
  });

  testWidgets('narrow window uses a drawer instead of the rail', (tester) async {
    await _pumpApp(tester, size: const Size(800, 1280));
    expect(find.byKey(const Key('open-moves')), findsOneWidget);
    expect(find.byKey(const Key('move-rail')), findsNothing);
    await tester.tap(find.byKey(const Key('open-moves')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('move-rail-drawer')), findsOneWidget);
  });

  testWidgets('account rows still open from a finger tap on a tablet', (
    tester,
  ) async {
    await _pumpApp(tester, size: const Size(800, 1280));
    await tester.tap(find.byKey(const Key('continue-next-account')));
    await tester.pumpAndSettle();
    expect(find.textContaining('github.com'), findsWidgets);
  });
}
