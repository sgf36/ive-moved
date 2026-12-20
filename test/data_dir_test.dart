import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/ai/key_store.dart';
import 'package:ive_moved/mail/token_store.dart';
import 'package:ive_moved/models.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:ive_moved/purchase/entitlement.dart';
import 'package:ive_moved/purchase/purchase_service.dart';
import 'package:ive_moved/purchase/store_billing.dart';
import 'package:ive_moved/store.dart';
import 'package:ive_moved/vault/connector.dart';
import 'package:ive_moved/vault/prefs.dart';

class _NoStoreBilling implements StoreBilling {
  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<ProductDetails?> loadProduct(String productId) async => null;

  @override
  Future<PurchaseDetails?> buy(ProductDetails product) async => null;

  @override
  Future<Set<String>> ownedProductIds() async => {};
}

void main() {
  test('Windows keeps the existing APPDATA profile folder', () {
    expect(
      defaultIveMovedDataPath(
        operatingSystem: 'windows',
        environment: {'APPDATA': r'C:\Users\me\AppData\Roaming'},
      ),
      r'C:\Users\me\AppData\Roaming\IveMoved',
    );
  });

  test('iPad, Mac, and Android never use APPDATA or a backslash path', () {
    const support = '/var/mobile/Containers/Data/Application/ABC/Library/Application Support';
    for (final os in ['ios', 'macos', 'android']) {
      final path = defaultIveMovedDataPath(
        operatingSystem: os,
        environment: {
          'APPDATA': r'C:\Users\me\AppData\Roaming',
          'HOME': '/Users/reviewer',
        },
        supportDir: support,
      );
      expect(path, '$support/IveMoved', reason: os);
      expect(path.contains(r'\'), isFalse, reason: os);
      expect(path.toLowerCase().contains('appdata'), isFalse, reason: os);
      expect(path.contains('null'), isFalse, reason: os);
    }
  });

  test('iPad and Mac fall back to HOME Application Support', () {
    expect(
      defaultIveMovedDataPath(
        operatingSystem: 'ios',
        environment: {'HOME': '/var/mobile/Containers/Data/Application/ABC'},
      ),
      '/var/mobile/Containers/Data/Application/ABC/Library/Application Support/IveMoved',
    );
    expect(
      defaultIveMovedDataPath(
        operatingSystem: 'macos',
        environment: {
          'HOME':
              '/Users/reviewer/Library/Containers/com.ivemoved.app/Data',
        },
      ),
      '/Users/reviewer/Library/Containers/com.ivemoved.app/Data/Library/Application Support/IveMoved',
    );
  });

  test('Android without Application Support refuses a guessed folder', () {
    expect(
      () => defaultIveMovedDataPath(
        operatingSystem: 'android',
        environment: {'HOME': '/'},
      ),
      throwsA(isA<StoreException>()),
    );
  });

  test('prepare uses Documents when Application Support fails', () async {
    await prepareIveMovedDataDir(
      supportDir: () async => throw StateError('support missing'),
      documentsDir: () async => '/data/user/0/com.ivemoved.app/app_flutter',
    );
    expect(
      preparedIveMovedSupportDir,
      '/data/user/0/com.ivemoved.app/app_flutter',
    );
  });

  test('this host never resolves a null or APPDATA path off Windows', () {
    if (Platform.isWindows) {
      final path = defaultIveMovedDataPath(
        operatingSystem: Platform.operatingSystem,
        environment: Platform.environment,
      );
      expect(path.toLowerCase().endsWith('ivemoved'), isTrue);
      expect(path.contains('null'), isFalse);
      expect(Platform.environment['APPDATA'], isNotEmpty);
      return;
    }
    expect(
      () => defaultIveMovedDataPath(
        operatingSystem: Platform.operatingSystem,
        environment: Platform.environment,
        supportDir: '/tmp/ive-moved-support',
      ),
      returnsNormally,
    );
  });

  test('missing files load as an empty first launch', () async {
    final dir = await Directory.systemTemp.createTemp('im-store-empty-');
    addTearDown(() => dir.delete(recursive: true));
    final store = FileRunStore(directory: dir);
    expect(await store.load(), isEmpty);
  });

  test('store files sit inside the data folder on this host', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = await Directory.systemTemp.createTemp('im-store-files-');
    addTearDown(() => dir.delete(recursive: true));

    final runs = FileRunStore(directory: dir);
    await runs.save([
      MigrationRun(
        id: 'demo',
        oldEmail: 'alex@oldmail.example',
        newEmail: 'alex@newmail.example',
        startedOn: DateTime.utc(2026, 12, 1),
      ),
    ]);
    expect(iveMovedDataFile(dir, 'moves.json').existsSync(), isTrue);
    expect((await runs.load()).single.oldEmail, 'alex@oldmail.example');

    final keys = FileAiKeyStore(directory: dir);
    await keys.save(const AiSettings(apiKey: 'k'));
    expect(iveMovedDataFile(dir, 'ai-settings.json').existsSync(), isTrue);

    final tokens = FileMailTokenStore(directory: dir);
    await tokens.save(
      MailTokens(
        provider: MailProvider.microsoft,
        accessToken: 'a',
        refreshToken: 'r',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        accountEmail: 'alex@oldmail.example',
      ),
    );
    expect(iveMovedDataFile(dir, 'mail-tokens.json').existsSync(), isTrue);

    final prefs = FileVaultPrefs(directory: dir);
    await prefs.saveSelected(VaultConnectorId.bitwarden);
    expect(iveMovedDataFile(dir, 'vault-settings.json').existsSync(), isTrue);
    expect(await prefs.loadSelected(), VaultConnectorId.bitwarden);

    final purchase = FilePurchaseService(
      directory: dir,
      debugGrant: true,
      billing: _NoStoreBilling(),
    );
    await purchase.saveEntitlement(
      RunEntitlement(
        transactionId: 'dev-1',
        mailboxHash: 'hash',
        purchasedOn: DateTime.utc(2026, 12, 1),
        expiresOn: DateTime.utc(2027, 3, 1),
      ),
    );
    expect(iveMovedDataFile(dir, 'entitlements.json').existsSync(), isTrue);

    if (!Platform.isWindows) {
      final leaked = dir
          .listSync()
          .whereType<File>()
          .where((file) => file.uri.pathSegments.last.contains(r'\'));
      expect(leaked, isEmpty);
    }
  });
}
