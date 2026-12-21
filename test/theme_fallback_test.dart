import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/theme.dart';

void main() {
  test('theme text falls back to CJK and other script faces', () {
    final theme = Imoved.theme();
    expect(theme.textTheme.bodyMedium?.fontFamilyFallback, Imoved.uiFallback);
    expect(Imoved.body.fontFamilyFallback, contains('Yu Gothic'));
    expect(Imoved.body.fontFamilyFallback, contains('Microsoft YaHei'));
    expect(
      Imoved.body.fontFamilyFallback!.indexOf('Microsoft YaHei'),
      lessThan(Imoved.body.fontFamilyFallback!.indexOf('Yu Gothic')),
    );
    expect(Imoved.body.fontFamilyFallback, contains('Malgun Gothic'));
    expect(Imoved.body.fontFamilyFallback, contains('Nirmala UI'));
    expect(Imoved.body.fontFamilyFallback, contains('Leelawadee UI'));
  });

  test('script locales use a primary face that contains those glyphs', () {
    expect(Imoved.theme(locale: const Locale('ja')).textTheme.bodyMedium?.fontFamily, 'Yu Gothic');
    expect(
      Imoved.theme(locale: const Locale('zh')).textTheme.bodyMedium?.fontFamily,
      'Microsoft YaHei',
    );
    expect(
      Imoved.theme(
        locale: const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
      ).textTheme.bodyMedium?.fontFamily,
      'Microsoft JhengHei',
    );
    expect(Imoved.theme(locale: const Locale('ko')).textTheme.bodyMedium?.fontFamily, 'Malgun Gothic');
    expect(Imoved.theme(locale: const Locale('th')).textTheme.bodyMedium?.fontFamily, 'Leelawadee UI');
    expect(Imoved.theme(locale: const Locale('hi')).textTheme.bodyMedium?.fontFamily, 'Nirmala UI');
    expect(Imoved.theme(locale: const Locale('ar')).textTheme.bodyMedium?.fontFamily, 'Noto Sans Arabic');
  });
}
