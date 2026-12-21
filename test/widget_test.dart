import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/ai/key_store.dart';
import 'package:ive_moved/ai/transport.dart';
import 'package:ive_moved/app.dart';
import 'package:ive_moved/mail/http_client.dart';
import 'package:ive_moved/mail/outlook_desktop.dart';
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

class _NoOutlook extends OutlookDesktopReader {
  @override
  Future<List<OutlookDesktopAccount>> listAccounts() async => const [];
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
      find.text(
        'Saved moves could not be read. A copy was kept beside the file.',
      ),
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
          .text(
            'Saved moves could not be read. A copy was kept beside the file.',
          )
          .evaluate()
          .isNotEmpty) {
        return;
      }
    }
  }

  testWidgets('FileRunStore first launch opens the start screen', (
    tester,
  ) async {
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
    expect(
      find.text(
        'Saved moves could not be read. A copy was kept beside the file.',
      ),
      findsNothing,
    );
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
      find.text(
        'Saved moves could not be read. A copy was kept beside the file.',
      ),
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

  testWidgets('rail minus removes a move after confirm', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = MemoryStore([
      MigrationRun(
        id: 'move-a',
        oldEmail: 'alex@oldmail.example',
        newEmail: 'alex@newmail.example',
        startedOn: DateTime.utc(2026, 12, 1),
      ),
    ]);

    await tester.pumpWidget(
      IveMovedApp(
        store: store,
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

    expect(find.byKey(const Key('remove-move-move-a')), findsOneWidget);
    await tester.tap(find.byKey(const Key('remove-move-move-a')));
    await tester.pumpAndSettle();
    expect(find.text('Remove this move?'), findsOneWidget);

    await tester.tap(find.text('Keep it'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('remove-move-move-a')), findsOneWidget);

    await tester.tap(find.byKey(const Key('remove-move-move-a')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('remove-move-move-a')), findsNothing);
    expect(find.text('Where should mail go?'), findsOneWidget);
    expect(store.runs, isEmpty);
  });

  testWidgets('Setup restart from clean keeps the move and clears progress', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = MemoryStore([
      MigrationRun(
        id: 'move-a',
        oldEmail: 'alex@oldmail.example',
        newEmail: 'alex@newmail.example',
        startedOn: DateTime.utc(2026, 12, 1),
        mailRead: true,
        alreadyForwards: true,
        accounts: const [
          AccountItem(
            id: 'gh',
            name: 'GitHub',
            host: 'github.com',
            username: 'alex@oldmail.example',
          ),
        ],
        people: const [
          HumanSender(
            email: 'friend@gmail.com',
            displayName: 'Alex Friend',
            messageCount: 4,
          ),
        ],
      ),
    ]);

    await tester.pumpWidget(
      IveMovedApp(
        store: store,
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

    expect(find.textContaining('Logins  1'), findsOneWidget);
    await tester.tap(find.byKey(const Key('run-surface-setup')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('run-setup-restart')));
    await tester.tap(find.byKey(const Key('run-setup-restart')));
    await tester.pumpAndSettle();
    expect(find.text('Restart setup from clean?'), findsOneWidget);

    await tester.tap(find.text('Keep it'));
    await tester.pumpAndSettle();
    expect(store.runs.single.mailRead, isTrue);

    await tester.ensureVisible(find.byKey(const Key('run-setup-restart')));
    await tester.tap(find.byKey(const Key('run-setup-restart')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restart'));
    await tester.pumpAndSettle();

    expect(store.runs, hasLength(1));
    expect(store.runs.single.oldEmail, 'alex@oldmail.example');
    expect(store.runs.single.accounts, isEmpty);
    expect(store.runs.single.people, isEmpty);
    expect(store.runs.single.mailRead, isFalse);
    expect(store.runs.single.alreadyForwards, isNull);
    expect(find.byKey(const Key('run-setup-surface')), findsOneWidget);
    expect(find.text('Yes, it already forwards'), findsOneWidget);
  });

  testWidgets('Draft selected opens one mail-style draft window', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1240, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = MemoryStore([
      MigrationRun(
        id: 'move-a',
        oldEmail: 'alex@oldmail.example',
        newEmail: 'alex@newmail.example',
        startedOn: DateTime.utc(2026, 12, 1),
        mailRead: true,
        alreadyForwards: false,
        accounts: const [
          AccountItem(
            id: 'cu',
            name: 'Cornell',
            host: 'cornell.edu',
            username: 'alex@oldmail.example',
            changeChannel: ChangeChannel.email,
            supportEmail: 'support@cornell.edu',
          ),
          AccountItem(
            id: 'faa',
            name: 'FAA',
            host: 'faa.gov',
            username: 'alex@oldmail.example',
            changeChannel: ChangeChannel.email,
            supportEmail: 'support@faa.gov',
          ),
        ],
      ),
    ]);

    await tester.pumpWidget(
      IveMovedApp(
        store: store,
        aiKeyStore: MemoryAiKeyStore(),
        aiTransport: _NoNetworkTransport(),
        mailHttp: _NoMailHttp(),
        mailTokens: MemoryMailTokenStore(),
        outlookDesktop: _NoOutlook(),
        purchase: MemoryPurchaseService(),
        priceSource: PriceSource(localeName: 'en_US'),
        showDevelopmentNote: false,
        showStartupAnimation: false,
        locale: const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('run-surface-logins')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('provider-ask-checked')), findsOneWidget);
    expect(find.text('2 of 2 checked'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('provider-ask-draft')));
    await tester.tap(find.byKey(const Key('provider-ask-draft')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('draft-wording-dialog')), findsOneWidget);
    expect(find.text('How should these emails be written?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('draft-wording-continue')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('draft-mail-dialog')), findsOneWidget);
    expect(find.byKey(const Key('draft-mail-list')), findsOneWidget);
    expect(find.byKey(const Key('draft-mail-preview')), findsOneWidget);
    expect(find.text('2 drafts'), findsOneWidget);
    expect(find.text('Provider requests'), findsOneWidget);
    expect(find.byKey(const Key('draft-mail-send-selected')), findsOneWidget);
    expect(find.byKey(const Key('draft-mail-send-all')), findsOneWidget);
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
