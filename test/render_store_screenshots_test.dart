import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/ai/key_store.dart';
import 'package:ive_moved/ai/transport.dart';
import 'package:ive_moved/app.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/l10n/locale_packs.dart';
import 'package:ive_moved/mail/http_client.dart';
import 'package:ive_moved/mail/token_store.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/price.dart';
import 'package:ive_moved/purchase/purchase_service.dart';
import 'package:ive_moved/store.dart';

/// Paint Store screenshots with no window.
///
/// Mac App Store (default 1440×900 APP_DESKTOP @1x logical):
///   set IM_SCREENSHOT_OUT=packaging/mas/screenshots
///   flutter test test/render_store_screenshots_test.dart
///
/// iPad App Store (2732×2048 pixels = 1366×1024 pt @2x, APP_IPAD_PRO_3GEN_129):
///   set IM_SCREENSHOT_OUT=packaging/tablet/screenshots
///   set IM_SCREENSHOT_SIZE=2732x2048
///   set IM_SCREENSHOT_DPR=2
///   set IM_SCREENSHOT_PLATFORM=ios
///   flutter test test/render_store_screenshots_test.dart
///
/// Never paint iPad shots at 2732×2048 with DPR 1 — that is ~2× real iPad
/// logical size and makes type/chrome look tiny (Things/Craft are ~1366 pt).
///
/// Google Play tablets only (16:9, 24-bit PNG after flatten):
///   7-inch 1920×1080 @1.2x, 10-inch 2560×1440 @1.6x (logical 1600×900)
///   set IM_SCREENSHOT_PLATFORM=android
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
  mailRead: true,
  mailActivity: {
    'github.com': MailHostActivity(
      messageCount: 4,
      lastSeen: DateTime.utc(2026, 12, 18),
    ),
    'netflix.com': MailHostActivity(
      messageCount: 2,
      lastSeen: DateTime.utc(2026, 12, 16),
    ),
    'chase.com': MailHostActivity(
      messageCount: 1,
      lastSeen: DateTime.utc(2026, 12, 12),
    ),
  },
  people: [
    HumanSender(
      email: 'jordan.hale@example.net',
      displayName: 'Jordan Hale',
      messageCount: 6,
      lastSeen: DateTime.utc(2026, 12, 18),
    ),
    HumanSender(
      email: 'sam.ortiz@example.net',
      displayName: 'Sam Ortiz',
      messageCount: 3,
      lastSeen: DateTime.utc(2026, 12, 16),
    ),
  ],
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
    AccountItem(
      id: 'acc-chase',
      name: 'Chase',
      host: 'chase.com',
      username: 'alex@oldmail.example',
      changeChannel: ChangeChannel.email,
      supportEmail: 'support@chase.com',
      changeChannelSource: 'catalog',
    ),
  ],
);

const _stages = [
  'start',
  'setup',
  'run',
  'people',
  'account',
  'mailbox',
  'purchase',
];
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

/// Pixel density for [Size] above. iPad store shots are @2x (1366×1024 pt).
double _screenshotDpr(Size pixelSize) {
  final raw = Platform.environment['IM_SCREENSHOT_DPR']?.trim();
  if (raw != null && raw.isNotEmpty) {
    final v = double.tryParse(raw);
    if (v == null || v <= 0) {
      fail('IM_SCREENSHOT_DPR must be a positive number, got "$raw"');
    }
    return v;
  }
  // Default: 12.9″ / 13″ iPad landscape store size → @2x.
  if (pixelSize.width == 2732 && pixelSize.height == 2048) return 2;
  if (pixelSize.width == 2752 && pixelSize.height == 2064) return 2;
  return 1;
}

TargetPlatform? _screenshotPlatformOverride() {
  final raw = Platform.environment['IM_SCREENSHOT_PLATFORM']?.trim().toLowerCase();
  if (raw == null || raw.isEmpty) {
    // Infer iOS chrome when painting the iPad store size.
    final size = _screenshotSize();
    if ((size.width == 2732 && size.height == 2048) ||
        (size.width == 2752 && size.height == 2064)) {
      return TargetPlatform.iOS;
    }
    return null;
  }
  return switch (raw) {
    'ios' || 'ipad' => TargetPlatform.iOS,
    'macos' || 'mac' => TargetPlatform.macOS,
    'windows' || 'win' => TargetPlatform.windows,
    'android' => TargetPlatform.android,
    _ => null,
  };
}

String _priceLocaleForPack(String pack) {
  return switch (pack) {
    'en' => 'en_GB',
    'zh_Hans' => 'zh_CN',
    'zh_Hant' => 'zh_TW',
    'ja' => 'ja_JP',
    'ko' => 'ko_KR',
    'pt' => 'pt_PT',
    'nb' => 'nb_NO',
    _ => pack,
  };
}

Locale _localeForPack(String pack) {
  final parts = pack.split('_');
  if (parts.length >= 2 && (parts[1] == 'Hans' || parts[1] == 'Hant')) {
    return Locale.fromSubtags(languageCode: parts[0], scriptCode: parts[1]);
  }
  return Locale(parts[0]);
}

String _extractedFont(String stem) {
  return 'packaging${Platform.pathSeparator}.screenshot-fonts${Platform.pathSeparator}$stem.ttf';
}

Future<void> _loadFamily(String family, List<String> paths) async {
  // Load one face per family. Mixing a working TTF with a later extracted
  // face made Flutter paint Latin letters as solid bars.
  for (final path in paths) {
    final file = File(path);
    if (!file.existsSync()) continue;
    final loader = FontLoader(family);
    final bytes = file.readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
    return;
  }
}

/// Widget tests default to a box font. Load the system faces the theme names.
Future<void> _loadStoreFonts() async {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? r'C:\src\flutter';
  final materialFonts =
      '$flutterRoot${Platform.pathSeparator}bin${Platform.pathSeparator}cache${Platform.pathSeparator}artifacts${Platform.pathSeparator}material_fonts';
  await _loadFamily('Georgia', [
    r'C:\Windows\Fonts\georgia.ttf',
    '/System/Library/Fonts/Supplemental/Georgia.ttf',
    '/Library/Fonts/Georgia.ttf',
    '/usr/share/fonts/truetype/liberation/LiberationSerif-Regular.ttf',
    '/usr/share/fonts/truetype/liberation2/LiberationSerif-Regular.ttf',
  ]);
  await _loadFamily('Segoe UI', [
    r'C:\Windows\Fonts\segoeui.ttf',
    r'C:\Windows\Fonts\segoeuib.ttf',
    r'C:\Windows\Fonts\segoeuisl.ttf',
    '/System/Library/Fonts/SFNSText.ttf',
    '/System/Library/Fonts/SFNS.ttf',
    '/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf',
    '/usr/share/fonts/truetype/liberation2/LiberationSans-Regular.ttf',
    '$materialFonts${Platform.pathSeparator}Roboto-Regular.ttf',
    '$materialFonts${Platform.pathSeparator}roboto-regular.ttf',
  ]);
  await _loadFamily('SF Pro Text', [
    '/System/Library/Fonts/SFNSText.ttf',
    '/System/Library/Fonts/SFNS.ttf',
    r'C:\Windows\Fonts\segoeui.ttf',
    '/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf',
    '$materialFonts${Platform.pathSeparator}Roboto-Regular.ttf',
  ]);
  await _loadFamily('Helvetica Neue', [
    '/System/Library/Fonts/HelveticaNeue.ttc',
    r'C:\Windows\Fonts\arial.ttf',
    '/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf',
  ]);
  // Material 3 widgets default to Roboto when no family is set.
  await _loadFamily('Roboto', [
    r'C:\Windows\Fonts\segoeui.ttf',
    r'C:\Windows\Fonts\segoeuib.ttf',
    '/System/Library/Fonts/SFNSText.ttf',
    '/System/Library/Fonts/SFNS.ttf',
    '$materialFonts${Platform.pathSeparator}Roboto-Regular.ttf',
    '$materialFonts${Platform.pathSeparator}Roboto-Bold.ttf',
    '$materialFonts${Platform.pathSeparator}roboto-regular.ttf',
  ]);
  await _loadFamily('MaterialIcons', [
    r'C:\src\flutter\bin\cache\artifacts\material_fonts\materialicons-regular.otf',
    '$materialFonts${Platform.pathSeparator}materialicons-regular.otf',
    '$materialFonts${Platform.pathSeparator}MaterialIcons-Regular.otf',
  ]);
  // Widget tests do not inherit OS font fallback, so CJK and other scripts
  // paint as tofu unless these faces are loaded under the theme family names.
  await _loadFamily('Yu Gothic', [
    r'C:\Windows\Fonts\YuGothR.ttc',
    r'C:\Windows\Fonts\YuGothB.ttc',
    _extractedFont('YuGothic-Regular'),
    _extractedFont('YuGothic-Bold'),
    '/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc',
    '/System/Library/Fonts/Hiragino Sans GB.ttc',
    '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
    '/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc',
  ]);
  await _loadFamily('Microsoft YaHei', [
    r'C:\Windows\Fonts\simhei.ttf',
    r'C:\Windows\Fonts\msyh.ttc',
    r'C:\Windows\Fonts\msyhbd.ttc',
    _extractedFont('MicrosoftYaHei-Regular'),
    _extractedFont('MicrosoftYaHei-Bold'),
    r'C:\Windows\Fonts\simsunb.ttf',
    '/System/Library/Fonts/PingFang.ttc',
    '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
    '/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc',
  ]);
  await _loadFamily('Microsoft JhengHei', [
    r'C:\Windows\Fonts\msjh.ttc',
    _extractedFont('MicrosoftJhengHei-Regular'),
    '/System/Library/Fonts/PingFang.ttc',
    '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
  ]);
  await _loadFamily('Malgun Gothic', [
    r'C:\Windows\Fonts\malgun.ttf',
    r'C:\Windows\Fonts\malgunbd.ttf',
    _extractedFont('MalgunGothic-Regular'),
    '/System/Library/Fonts/AppleSDGothicNeo.ttc',
    '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
  ]);
  await _loadFamily('Nirmala UI', [
    _extractedFont('NirmalaUI-Regular'),
    r'C:\Windows\Fonts\Nirmala.ttc',
    '/usr/share/fonts/truetype/noto/NotoSansDevanagari-Regular.ttf',
    '/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf',
  ]);
  await _loadFamily('Leelawadee UI', [
    r'C:\Windows\Fonts\LeelawUI.ttf',
    r'C:\Windows\Fonts\LEELAWAD.TTF',
    '/usr/share/fonts/truetype/noto/NotoSansThai-Regular.ttf',
  ]);
  await _loadFamily('Noto Sans Arabic', [
    r'C:\Windows\Fonts\NotoSansArabic-Regular.ttf',
    '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf',
    '/System/Library/Fonts/SFArabic.ttf',
  ]);
  await _loadFamily('Noto Sans Hebrew', [
    r'C:\Windows\Fonts\NotoSansHebrew-Regular.ttf',
    '/usr/share/fonts/truetype/noto/NotoSansHebrew-Regular.ttf',
  ]);
  await _loadFamily('Noto Sans', [
    r'C:\Windows\Fonts\NotoSans-Regular.ttf',
    '/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf',
  ]);
  await _loadFamily('PingFang SC', [
    _extractedFont('MicrosoftYaHei-Regular'),
    '/System/Library/Fonts/PingFang.ttc',
    r'C:\Windows\Fonts\simhei.ttf',
    r'C:\Windows\Fonts\msyh.ttc',
    '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
  ]);
  await _loadFamily('Hiragino Sans', [
    _extractedFont('YuGothic-Regular'),
    '/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc',
    r'C:\Windows\Fonts\YuGothR.ttc',
    '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
  ]);
  await _loadFamily('Apple SD Gothic Neo', [
    _extractedFont('MalgunGothic-Regular'),
    '/System/Library/Fonts/AppleSDGothicNeo.ttc',
    r'C:\Windows\Fonts\malgun.ttf',
    '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
  ]);
  await _loadFamily('Noto Sans CJK SC', [
    _extractedFont('MicrosoftYaHei-Regular'),
    '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
    '/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc',
    r'C:\Windows\Fonts\simhei.ttf',
    r'C:\Windows\Fonts\msyh.ttc',
  ]);
  await _loadFamily('Noto Sans CJK JP', [
    _extractedFont('YuGothic-Regular'),
    '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
    r'C:\Windows\Fonts\YuGothR.ttc',
  ]);
  await _loadFamily('Noto Sans CJK KR', [
    _extractedFont('MalgunGothic-Regular'),
    '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
    r'C:\Windows\Fonts\malgun.ttf',
  ]);
}

Future<void> _savePng(WidgetTester tester, File dest, double dpr) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('store-shot')),
  );
  // Match devicePixelRatio so 1366×1024 pt @2x becomes 2732×2048 px.
  final image = await boundary.toImage(pixelRatio: dpr);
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
  final dpr = _screenshotDpr(size);
  final platformOverride = _screenshotPlatformOverride();

  for (final pack in selected) {
    for (final stage in _stages) {
      testWidgets('$pack/$stage', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = dpr;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        if (platformOverride != null) {
          debugDefaultTargetPlatformOverride = platformOverride;
        }
        try {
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
                priceSource: PriceSource(localeName: _priceLocaleForPack(pack)),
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
          if (stage == 'mailbox') {
            // iPad 4:3 and some longer translations clip the first Connect
            // button. Scroll only far enough to show that button, then
            // restore the mailbox title if the nudge pushed it off the top.
            final l10n = AppLocalizations(_localeForPack(pack));
            final connect = find.widgetWithText(FilledButton, l10n.connect);
            if (connect.evaluate().isNotEmpty) {
              final box = tester.renderObject<RenderBox>(connect.first);
              final bottom =
                  box.localToGlobal(Offset.zero).dy + box.size.height;
              final viewHeight =
                  tester.view.physicalSize.height / tester.view.devicePixelRatio;
              const bottomPad = 20.0;
              const titlePad = 12.0;
              final position =
                  Scrollable.of(tester.element(connect.first)).position;
              if (bottom > viewHeight - bottomPad) {
                final overflow = bottom - (viewHeight - bottomPad);
                position.jumpTo(
                  (position.pixels + overflow).clamp(
                    0.0,
                    position.maxScrollExtent,
                  ),
                );
                await tester.pump();
              }
              final title = find.text(l10n.connectMailbox);
              if (title.evaluate().isNotEmpty) {
                final titleBox = tester.renderObject<RenderBox>(title.first);
                final titleTop = titleBox.localToGlobal(Offset.zero).dy;
                if (titleTop < titlePad) {
                  final before = position.pixels;
                  position.jumpTo(
                    (position.pixels - (titlePad - titleTop)).clamp(
                      0.0,
                      position.maxScrollExtent,
                    ),
                  );
                  await tester.pump();
                  final restored = tester.renderObject<RenderBox>(connect.first);
                  final restoredBottom =
                      restored.localToGlobal(Offset.zero).dy +
                          restored.size.height;
                  if (restoredBottom > viewHeight - bottomPad) {
                    position.jumpTo(before);
                    await tester.pump();
                  }
                }
              }
            }
          }
          await tester.runAsync(() async {
            await _savePng(tester, File('${out.path}/$pack/$stage.png'), dpr);
          });
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });
    }
  }
}
