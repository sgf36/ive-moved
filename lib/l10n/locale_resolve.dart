import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// Resolve [requested] against [supported] with English fallback.
///
/// Order: exact → language+script → language → English.
/// Maps `no`/`nn` → `nb`. Chinese: Hant or TW/HK/MO → `zh_Hant`, else `zh_Hans`.
Locale resolveAppLocale(Locale requested, Iterable<Locale> supported) {
  final normalized = normalizeLocale(requested);
  final list = supported.toList();

  Locale? matchExact() {
    for (final locale in list) {
      if (_sameLanguage(locale, normalized) &&
          _sameScript(locale, normalized) &&
          _sameCountry(locale, normalized)) {
        return locale;
      }
    }
    return null;
  }

  Locale? matchLanguageScript() {
    if (normalized.scriptCode == null) return null;
    for (final locale in list) {
      if (_sameLanguage(locale, normalized) &&
          locale.scriptCode == normalized.scriptCode) {
        return locale;
      }
    }
    return null;
  }

  Locale? matchLanguage() {
    for (final locale in list) {
      if (_sameLanguage(locale, normalized)) return locale;
    }
    return null;
  }

  return matchExact() ??
      matchLanguageScript() ??
      matchLanguage() ??
      const Locale('en');
}

Locale normalizeLocale(Locale locale) {
  var language = locale.languageCode.toLowerCase();
  var script = locale.scriptCode;
  final country = locale.countryCode?.toUpperCase();

  if (language == 'no' || language == 'nn') {
    language = 'nb';
  }

  if (language == 'zh') {
    final isHant = script == 'Hant' ||
        country == 'TW' ||
        country == 'HK' ||
        country == 'MO';
    script = isHant ? 'Hant' : 'Hans';
  }

  return Locale.fromSubtags(
    languageCode: language,
    scriptCode: script,
    countryCode: country,
  );
}

bool _sameLanguage(Locale a, Locale b) =>
    a.languageCode.toLowerCase() == b.languageCode.toLowerCase();

bool _sameScript(Locale a, Locale b) {
  if (a.scriptCode == null && b.scriptCode == null) return true;
  return a.scriptCode == b.scriptCode;
}

bool _sameCountry(Locale a, Locale b) {
  if (a.countryCode == null && b.countryCode == null) return true;
  if (a.countryCode == null || b.countryCode == null) return false;
  return a.countryCode!.toUpperCase() == b.countryCode!.toUpperCase();
}

/// Locales Flutter Material can render (via [kMaterialSupportedLanguages]).
List<Locale> materialRenderableLocales() {
  return [
    for (final code in kMaterialSupportedLanguages)
      if (code == 'zh') ...[
        const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
        const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
      ] else
        Locale(code),
  ];
}
