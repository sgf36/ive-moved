import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/ai/key_store.dart';
import 'package:ive_moved/ai/transport.dart';
import 'package:ive_moved/app.dart';
import 'package:ive_moved/mail/http_client.dart';
import 'package:ive_moved/mail/token_store.dart';
import 'package:ive_moved/price.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/purchase/purchase_service.dart';
import 'package:ive_moved/store.dart';
import 'package:ive_moved/vault/connector.dart';
import 'package:ive_moved/vault/prefs.dart';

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

  testWidgets('Start fresh leaves the load-error screen', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      IveMovedApp(
        store: _UnreadableThenFreshStore(),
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

    expect(
      find.text('Saved moves could not be read. A copy was kept beside the file.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Start fresh'));
    await tester.pumpAndSettle();

    expect(find.text('Where should mail go?'), findsOneWidget);
    expect(find.text('Start this move'), findsOneWidget);
  });

  Future<void> pumpFileStore(WidgetTester tester, Directory dir) async {
    await tester.pumpWidget(
      IveMovedApp(
        store: FileRunStore(directory: dir),
        aiKeyStore: FileAiKeyStore(directory: dir),
        aiTransport: _NoNetworkTransport(),
        mailHttp: _NoMailHttp(),
        mailTokens: FileMailTokenStore(directory: dir),
        purchase: MemoryPurchaseService(),
        vaultPrefs: FileVaultPrefs(directory: dir),
        vaultConnectors: const <VaultConnector>[],
        priceSource: PriceSource(localeName: 'en_US'),
        showDevelopmentNote: false,
        showStartupAnimation: false,
        locale: const Locale('en'),
      ),
    );
    // dart:io does not complete under fake async, so wait until the file
    // store finishes the first load.
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      if (find.text('Where should mail go?').evaluate().isNotEmpty) return;
      if (find
          .text('Saved moves could not be read. A copy was kept beside the file.')
          .evaluate()
          .isNotEmpty) {
        return;
      }
    }
  }

  testWidgets('FileRunStore first launch opens the start screen', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late Directory dir;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('im-widget-store-');
    });
    addTearDown(() => dir.delete(recursive: true));

    await pumpFileStore(tester, dir);

    expect(find.text('Where should mail go?'), findsOneWidget);
    expect(find.text('Saved moves could not be read. A copy was kept beside the file.'), findsNothing);
  });

  testWidgets('Start fresh rewrites a corrupt FileRunStore', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late Directory dir;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('im-widget-corrupt-');
      await iveMovedDataFile(dir, 'moves.json').writeAsString('{not-json');
    });
    addTearDown(() => dir.delete(recursive: true));

    await pumpFileStore(tester, dir);

    expect(
      find.text('Saved moves could not be read. A copy was kept beside the file.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Start fresh'));
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      if (find.text('Where should mail go?').evaluate().isNotEmpty) break;
    }

    expect(find.text('Where should mail go?'), findsOneWidget);
    late List<MigrationRun> leftover;
    await tester.runAsync(() async {
      leftover = await FileRunStore(directory: dir).load();
    });
    expect(leftover, isEmpty);
  });
}

class _UnreadableThenFreshStore extends MemoryStore {
  var _unreadable = true;

  @override
  Future<List<MigrationRun>> load() async {
    if (_unreadable) throw const StoreException('unreadable');
    return super.load();
  }

  @override
  Future<void> save(List<MigrationRun> next) async {
    _unreadable = false;
    await super.save(next);
  }
}
