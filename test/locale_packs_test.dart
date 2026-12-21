import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/l10n/locale_packs.dart';
import 'package:ive_moved/l10n/translations.dart';

/// Product / technical strings that may stay English in every pack.
const _keepEnglish = {
  'vaultKeeperOnePassword',
  'vaultKeeperBitwarden',
  'vaultKeeperLastPass',
  'vaultKeeperKeePassXc',
  'vaultKeeperDashlane',
  'vaultKeeperApplePasswords',
  'vaultKeeperChrome',
  'vaultKeeperEdge',
  'vaultKeeperFirefox',
  'vaultKeeperNordPass',
  'vaultKeeperProtonPass',
  'vaultKeeperKeeper',
  'vaultLinkDetailOpCli',
  'vaultUpdateRecommended',
  'vaultUpdateIfUnavailable',
  'vaultUpdatePasteYourself',
  'vaultUpdateLastResortLabel',
  'theWayThrough',
  'theWayThroughBody',
  'playbookIntro',
  'csvHint',
  'vaultLinkCsvShort',
  'vaultLinkDetailAccount',
  'vaultLinkDetailBwSession',
  'fastmailMailbox',
  'gmxMailbox',
  // People-notify surface (21 Dec 2026). English until a paid i18n pass.
  'peopleWorkTitle',
  'peopleSurfaceTitle',
  'peopleSurfaceBody',
  'peopleFind',
  'peopleFromOutlook',
  'peopleFinding',
  'peopleFound',
  'peopleNone',
  'peopleNeedMailbox',
  'peopleHigh',
  'peopleNotify',
  'peopleNotified',
  'peopleCannotSend',
  'peoplePreviewTo',
  // Short technical labels that often match English spelling.
  'host',
};

void _expectNoEnglishLeftovers(String lang, Map<String, String> pack) {
  for (final key in englishStrings.keys) {
    if (_keepEnglish.contains(key)) continue;
    expect(
      pack[key],
      isNot(equals(englishStrings[key])),
      reason: '$lang.$key must not leave English in place',
    );
  }
}

void main() {
  test('every pack covers all English keys without spreading English', () {
    expect(localePacks.length, greaterThanOrEqualTo(45));
    for (final entry in localePacks.entries) {
      final pack = entry.value;
      expect(
        pack.keys.toSet(),
        englishStrings.keys.toSet(),
        reason: '${entry.key} must include every English key',
      );
      _expectNoEnglishLeftovers(entry.key, pack);
      for (final key in englishStrings.keys) {
        final en = englishStrings[key]!;
        if (!en.contains("I've Moved") && !en.contains('I’ve Moved')) {
          continue;
        }
        final got = pack[key]!;
        expect(
          got.contains("I've Moved") || got.contains('I’ve Moved'),
          isTrue,
          reason: '${entry.key}.$key must keep brand name',
        );
      }
    }
  });

  test('tables do not fall back to English via spread for pack locales', () {
    final es = lookupTranslations(const Locale('es'));
    expect(es['startThisMove'], isNot(equals(englishStrings['startThisMove'])));
    expect(identical(es, englishStrings), isFalse);
    for (final code in [
      'da',
      'fi',
      'hi',
      'th',
      'uk',
      'fa',
      'ca',
      'bn',
      'fil',
      'af',
      'gl',
      'eu',
      'ta',
      'ne',
    ]) {
      final table = lookupTranslations(Locale(code));
      expect(
        table['yourMoves'],
        isNot(equals(englishStrings['yourMoves'])),
        reason: '$code must resolve its own pack, not English',
      );
      expect(identical(table, englishStrings), isFalse);
    }
  });
}
