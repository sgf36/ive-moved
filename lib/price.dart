import 'dart:io';

import 'package:intl/intl.dart';

/// One amount from the user's regional currency. Nominal tier 49.99.
class PriceSource {
  PriceSource({String? localeName})
      : localeName = localeName ?? resolveRegionalLocaleName();

  final String localeName;

  static const nominal = 49.99;

  /// Formatted with [NumberFormat.simpleCurrency] for [localeName].
  String get formatted {
    final locale = _intlLocale(localeName);
    return NumberFormat.simpleCurrency(locale: locale).format(nominal);
  }

  static String resolveRegionalLocaleName() {
    if (Platform.isWindows) {
      final fromRegistry = _windowsLocaleName();
      if (fromRegistry != null && fromRegistry.isNotEmpty) return fromRegistry;
    }
    return Platform.localeName;
  }

  static String? _windowsLocaleName() {
    try {
      final result = Process.runSync('reg', [
        'query',
        r'HKCU\Control Panel\International',
        '/v',
        'LocaleName',
      ]);
      if (result.exitCode != 0) return null;
      final out = (result.stdout as String?) ?? '';
      for (final line in out.split('\n')) {
        final trimmed = line.trim();
        if (!trimmed.startsWith('LocaleName')) continue;
        final parts = trimmed.split(RegExp(r'\s+'));
        if (parts.length >= 3) return parts.last.trim();
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  static String _intlLocale(String raw) {
    var value = raw.replaceAll('-', '_');
    final at = value.indexOf('.');
    if (at >= 0) value = value.substring(0, at);
    final hash = value.indexOf('#');
    if (hash >= 0) value = value.substring(0, hash);
    return value.isEmpty ? 'en' : value;
  }
}
