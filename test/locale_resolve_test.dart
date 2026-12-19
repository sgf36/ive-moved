import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/l10n/locale_resolve.dart';

void main() {
  final supported = materialRenderableLocales();

  test('no and nn map to nb', () {
    expect(normalizeLocale(const Locale('no')).languageCode, 'nb');
    expect(normalizeLocale(const Locale('nn')).languageCode, 'nb');
  });

  test('Chinese script and region rules', () {
    expect(normalizeLocale(const Locale('zh', 'TW')).scriptCode, 'Hant');
    expect(normalizeLocale(const Locale('zh', 'HK')).scriptCode, 'Hant');
    expect(normalizeLocale(const Locale('zh', 'MO')).scriptCode, 'Hant');
    expect(
      normalizeLocale(const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'))
          .scriptCode,
      'Hant',
    );
    expect(normalizeLocale(const Locale('zh', 'CN')).scriptCode, 'Hans');
    expect(normalizeLocale(const Locale('zh')).scriptCode, 'Hans');
  });

  test('falls back to English for unsupported languages', () {
    final resolved = resolveAppLocale(const Locale('chr'), supported);
    expect(resolved.languageCode, 'en');
  });

  test('brand name is never translated', () {
    expect(brandName, "I've Moved");
  });

  test('German table resolves for de', () {
    final resolved = resolveAppLocale(const Locale('de', 'DE'), supported);
    expect(resolved.languageCode, 'de');
    final l10n = AppLocalizations(resolved);
    expect(l10n.startThisMove, isNot(equals('Start this move')));
  });
}
