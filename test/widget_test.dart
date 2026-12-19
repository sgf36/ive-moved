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
  testWidgets('start screen asks for both addresses', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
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

    expect(find.text('Where should mail go?'), findsOneWidget);
    expect(find.text('Start this move'), findsOneWidget);
    expect(find.byKey(const Key('move-rail')), findsOneWidget);
    expect(find.textContaining('\$49.99'), findsOneWidget);
    expect(find.textContaining('£49.99'), findsNothing);
  });
}
