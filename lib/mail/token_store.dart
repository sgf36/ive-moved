import 'dart:convert';
import 'dart:io';

import 'package:ive_moved/mail/providers.dart';
import 'package:ive_moved/store.dart';

export 'package:ive_moved/mail/providers.dart' show MailProvider, MailProviderX;

/// Stable store key — provider alone is not enough (two Gmail / two M365).
String mailAccountKey(MailProvider provider, String email) =>
    '${provider.name}|${email.trim().toLowerCase()}';

class MailTokens {
  const MailTokens({
    required this.provider,
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAt,
    required this.accountEmail,
    this.scopes = const [],
    this.imapHost,
  });

  final MailProvider provider;
  final String accessToken;
  final String refreshToken;
  final DateTime expiresAt;
  final String accountEmail;
  final List<String> scopes;

  /// IMAP hostname for app-password providers (`other` requires this).
  final String? imapHost;

  String get accountKey => mailAccountKey(provider, accountEmail);

  bool get isExpired =>
      DateTime.now().isAfter(expiresAt.subtract(const Duration(minutes: 2)));

  MailTokens copyWith({
    String? accessToken,
    String? refreshToken,
    DateTime? expiresAt,
    String? imapHost,
  }) {
    return MailTokens(
      provider: provider,
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      expiresAt: expiresAt ?? this.expiresAt,
      accountEmail: accountEmail,
      scopes: scopes,
      imapHost: imapHost ?? this.imapHost,
    );
  }

  Map<String, Object?> toJson() => {
        'provider': provider.name,
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'expiresAt': expiresAt.toIso8601String(),
        'accountEmail': accountEmail,
        'scopes': scopes,
        if (imapHost != null && imapHost!.isNotEmpty) 'imapHost': imapHost,
      };

  factory MailTokens.fromJson(Map<String, Object?> json) {
    final providerName = json['provider'] as String? ?? 'microsoft';
    return MailTokens(
      provider: MailProvider.values.firstWhere(
        (p) => p.name == providerName,
        orElse: () => MailProvider.microsoft,
      ),
      accessToken: json['accessToken'] as String? ?? '',
      refreshToken: json['refreshToken'] as String? ?? '',
      expiresAt: DateTime.tryParse(json['expiresAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      accountEmail: json['accountEmail'] as String? ?? '',
      scopes: (json['scopes'] is List)
          ? (json['scopes'] as List).map((s) => s.toString()).toList()
          : const [],
      imapHost: json['imapHost'] as String?,
    );
  }
}

abstract class MailTokenStore {
  Future<MailTokens?> load({
    required MailProvider provider,
    required String email,
  });
  Future<List<MailTokens>> loadForProvider(MailProvider provider);
  Future<void> save(MailTokens tokens);
  Future<void> clear({
    required MailProvider provider,
    required String email,
  });
  Future<List<MailTokens>> loadAll();
}

class MemoryMailTokenStore implements MailTokenStore {
  final Map<String, MailTokens> _tokens = {};

  @override
  Future<MailTokens?> load({
    required MailProvider provider,
    required String email,
  }) async =>
      _tokens[mailAccountKey(provider, email)];

  @override
  Future<List<MailTokens>> loadForProvider(MailProvider provider) async =>
      _tokens.values.where((t) => t.provider == provider).toList();

  @override
  Future<void> save(MailTokens tokens) async {
    if (tokens.accountEmail.trim().isEmpty) return;
    _tokens[tokens.accountKey] = tokens;
  }

  @override
  Future<void> clear({
    required MailProvider provider,
    required String email,
  }) async {
    _tokens.remove(mailAccountKey(provider, email));
  }

  @override
  Future<List<MailTokens>> loadAll() async => _tokens.values.toList();
}

/// Tokens live in mail-tokens.json — never in moves.json or the playbook.
class FileMailTokenStore implements MailTokenStore {
  FileMailTokenStore({Directory? directory})
      : _directory = directory; // ignore: prefer_initializing_formals

  final Directory? _directory;

  Future<Directory> _folder() async {
    final directory = resolveIveMovedDataDir(_directory);
    await directory.create(recursive: true);
    return directory;
  }

  File _file(Directory folder) => iveMovedDataFile(folder, 'mail-tokens.json');

  Future<Map<String, MailTokens>> _readMap() async {
    final file = _file(await _folder());
    if (!file.existsSync()) return {};
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return {};
      final out = <String, MailTokens>{};
      var migrated = false;
      decoded.forEach((key, value) {
        if (value is! Map) return;
        final tokens = MailTokens.fromJson(value.cast<String, Object?>());
        final rawKey = key.toString();
        // Legacy: keyed only by provider name (one account per provider).
        if (!rawKey.contains('|')) {
          if (tokens.accountEmail.trim().isEmpty) return;
          out[tokens.accountKey] = tokens;
          migrated = true;
          return;
        }
        out[rawKey] = tokens;
      });
      if (migrated) await _writeMap(out);
      return out;
    } on FormatException {
      return {};
    }
  }

  Future<void> _writeMap(Map<String, MailTokens> map) async {
    final encoded = {
      for (final entry in map.entries) entry.key: entry.value.toJson(),
    };
    final file = _file(await _folder());
    await file.writeAsString(
      '${const JsonEncoder.withIndent('  ').convert(encoded)}\n',
    );
  }

  @override
  Future<MailTokens?> load({
    required MailProvider provider,
    required String email,
  }) async {
    final map = await _readMap();
    return map[mailAccountKey(provider, email)];
  }

  @override
  Future<List<MailTokens>> loadForProvider(MailProvider provider) async {
    final map = await _readMap();
    return map.values.where((t) => t.provider == provider).toList();
  }

  @override
  Future<void> save(MailTokens tokens) async {
    if (tokens.accountEmail.trim().isEmpty) return;
    final map = await _readMap();
    map[tokens.accountKey] = tokens;
    await _writeMap(map);
  }

  @override
  Future<void> clear({
    required MailProvider provider,
    required String email,
  }) async {
    final map = await _readMap();
    map.remove(mailAccountKey(provider, email));
    await _writeMap(map);
  }

  @override
  Future<List<MailTokens>> loadAll() async =>
      (await _readMap()).values.toList();
}
