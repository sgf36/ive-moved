import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/ai/key_store.dart';
import 'package:ive_moved/ai/transport.dart';
import 'package:ive_moved/app.dart';
import 'package:ive_moved/l10n/locale_packs.dart';
import 'package:ive_moved/mail/http_client.dart';
import 'package:ive_moved/mail/token_store.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/price.dart';
import 'package:ive_moved/purchase/purchase_service.dart';
import 'package:ive_moved/store.dart';

/// Paint Store screenshots with no window.
///
/// Mac App Store (default 1440×900 APP_DESKTOP):
///   set IM_SCREENSHOT_OUT=packaging/mas/screenshots
///   flutter test test/render_store_screenshots_test.dart
///
/// iPad App Store (2732×2048 landscape → APP_IPAD_PRO_3GEN_129):
///   set IM_SCREENSHOT_OUT=packaging/tablet/screenshots
///   set IM_SCREENSHOT_SIZE=2732x2048
///   flutter test test/render_store_screenshots_test.dart
///
/// Skipped during ordinary `flutter test` so CI unit runs stay fast.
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
    AccountItem(
      id: 'acc-netflix',
      name: 'Netflix',
      host: 'netflix.com',
      username: 'alex@oldmail.example',
      path: '/YourAccount',
    ),
  ],
);

const _stages = ['start', 'run', 'account', 'mailbox', 'purchase'];
const _defaultSize = Size(1440, 900);

Size _screenshotSize() {
  final raw = Platform.environment['IM_SCREENSHOT_SIZE']?.trim();
  if (raw == null || raw.isEmpty) return _defaultSize;
  final parts = raw.toLowerCase().split(RegExp(r'[x×]'));
  if (parts.length != 2) {
    fail('IM_SCREENSHOT_SIZE must look like 2732x2048, got "$raw"');
  }
  final w = double.tryParse(parts[0].trim());
  final h = double.tryParse(parts[1].trim());
  if (w == null || h == null || w <= 0 || h <= 0) {
    fail('IM_SCREENSHOT_SIZE must look like 2732x2048, got "$raw"');
  }
  return Size(w, h);
}

Locale _localeForPack(String pack) {
  final parts = pack.split('_');
  if (parts.length >= 2 && (parts[1] == 'Hans' || parts[1] == 'Hant')) {
    return Locale.fromSubtags(languageCode: parts[0], scriptCode: parts[1]);
  }
  return Locale(parts[0]);
}

Future<void> _loadFamily(String family, List<String> paths) async {
  final loader = FontLoader(family);
  var n = 0;
  for (final path in paths) {
    final file = File(path);
    if (!file.existsSync()) continue;
    loader.addFont(Future.value(ByteData.view(file.readAsBytesSync().buffer)));
    n++;
  }
  if (n > 0) await loader.load();
}

/// Widget tests default to a box font. Load the system faces the theme names.
Future<void> _loadStoreFonts() async {
  await _loadFamily('Georgia', const [
    r'C:\Windows\Fonts\georgia.ttf',
    '/System/Library/Fonts/Supplemental/Georgia.ttf',
    '/Library/Fonts/Georgia.ttf',
  ]);
  await _loadFamily('Segoe UI', const [
    r'C:\Windows\Fonts\segoeui.ttf',
    r'C:\Windows\Fonts\segoeuib.ttf',
    r'C:\Windows\Fonts\segoeuisl.ttf',
    '/System/Library/Fonts/SFNSText.ttf',
    '/System/Library/Fonts/SFNS.ttf',
  ]);
  await _loadFamily('SF Pro Text', const [
    '/System/Library/Fonts/SFNSText.ttf',
    '/System/Library/Fonts/SFNS.ttf',
    r'C:\Windows\Fonts\segoeui.ttf',
  ]);
  await _loadFamily('Helvetica Neue', const [
    '/System/Library/Fonts/HelveticaNeue.ttc',
    r'C:\Windows\Fonts\arial.ttf',
  ]);
  // Material 3 widgets default to Roboto when no family is set.
  await _loadFamily('Roboto', const [
    r'C:\Windows\Fonts\segoeui.ttf',
    r'C:\Windows\Fonts\segoeuib.ttf',
    '/System/Library/Fonts/SFNSText.ttf',
    '/System/Library/Fonts/SFNS.ttf',
  ]);
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  await _loadFamily('MaterialIcons', [
    r'C:\src\flutter\bin\cache\artifacts\material_fonts\materialicons-regular.otf',
    if (flutterRoot != null)
      '$flutterRoot${Platform.pathSeparator}bin${Platform.pathSeparator}cache${Platform.pathSeparator}artifacts${Platform.pathSeparator}material_fonts${Platform.pathSeparator}materialicons-regular.otf',
  ]);
}

Future<void> _savePng(WidgetTester tester, File dest) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('store-shot')),
  );
  final image = await boundary.toImage(pixelRatio: 1);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  dest.parent.createSync(recursive: true);
  dest.writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  final outRaw = Platform.environment['IM_SCREENSHOT_OUT']?.trim();
  if (outRaw == null || outRaw.isEmpty) {
    test('render_store_screenshots skipped (set IM_SCREENSHOT_OUT)', () {});
    return;
  }

  setUpAll(_loadStoreFonts);

  final out = Directory(outRaw);
  final packs = <String>['en', ...localePacks.keys];
  final only = Platform.environment['IM_SCREENSHOT_PACKS']?.trim();
  final selected = only == null || only.isEmpty
      ? packs
      : only.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

  final size = _screenshotSize();

  for (final pack in selected) {
    for (final stage in _stages) {
      testWidgets('$pack/$stage', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('store-shot'),
            child: IveMovedApp(
              store: MemoryStore([_fixtureRun]),
              aiKeyStore: MemoryAiKeyStore(),
              aiTransport: _NoNetworkTransport(),
              mailHttp: _NoMailHttp(),
              mailTokens: MemoryMailTokenStore(),
              purchase: MemoryPurchaseService(autoGrantInDebug: false),
              priceSource: PriceSource(localeName: 'en_US'),
              showDevelopmentNote: false,
              showStartupAnimation: false,
              locale: _localeForPack(pack),
              screenshotStage: stage,
              guidedStepsOpen: stage == 'purchase' ? false : true,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.runAsync(() async {
          await _savePng(tester, File('${out.path}/$pack/$stage.png'));
        });
      });
    }
  }
}
