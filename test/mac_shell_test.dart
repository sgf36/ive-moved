import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/ai/key_store.dart';
import 'package:ive_moved/ai/transport.dart';
import 'package:ive_moved/app.dart';
import 'package:ive_moved/mail/http_client.dart';
import 'package:ive_moved/mail/token_store.dart';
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

void main() {
  test('Mac shell tokens match a split-view desktop app', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(Imoved.macShell, isTrue);
    expect(Imoved.sidebarWidth, 248);
    expect(Imoved.macTitlebarInset, 36);
    expect(Imoved.pane(windows: 520).maxWidth, 680);
  });

  test('Windows keeps the Partner Center measure', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(Imoved.macShell, isFalse);
    expect(Imoved.sidebarWidth, 236);
    expect(Imoved.pane(windows: 520).maxWidth, 520);
  });

  test('Android tablets use the wide split-view measure', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(Imoved.androidShell, isTrue);
    expect(Imoved.tabletShell, isTrue);
    expect(Imoved.sidebarWidth, 268);
    expect(Imoved.guideWidth, 400);
    expect(Imoved.pane(windows: 520).maxWidth, 560);
  });

  testWidgets('Mac first-run uses the sidebar, not a centred column', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1440, 900);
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
        priceSource: PriceSource(localeName: 'en_GB'),
        showDevelopmentNote: false,
        showStartupAnimation: false,
        locale: const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('move-rail')), findsOneWidget);
    expect(find.text('Where should mail go?'), findsOneWidget);
    expect(find.text('How an email move works'), findsOneWidget);
    final rail = tester.getRect(find.byType(MoveRail));
    expect(rail.width, 248);
    expect(rail.top, 0);
    // Brand sits below the traffic-light inset, not in a centred 440px card.
    final title = tester.getRect(find.text('Where should mail go?'));
    expect(title.left, greaterThan(248));
    // A centred 440px hero sat around x=500 on a 1440 frame. The split
    // view pins the heading in the content pane, just after the sidebar.
    expect(title.left, lessThan(400));
    debugDefaultTargetPlatformOverride = null;
  });
}
