import 'dart:convert';
import 'dart:io';

import 'package:ive_moved/vault/host_match.dart';
import 'package:ive_moved/vault/process_util.dart';

/// Errors talking to Keeper Commander (`keeper`).
class KeeperException implements Exception {
  const KeeperException(this.code, [this.detail = '']);

  final String code;
  final String detail;

  @override
  String toString() => detail.isEmpty ? code : '$code: $detail';
}

class KeeperUpdateResult {
  const KeeperUpdateResult({
    required this.updated,
    required this.skipped,
    this.errors = const [],
  });

  final int updated;
  final int skipped;
  final List<String> errors;
}

/// Thin wrapper around Keeper Commander for username updates after an email move.
///
/// Requires `keeper` on PATH and an authenticated Commander session.
/// Passwords are never stored in I've Moved.
class KeeperCli {
  KeeperCli({
    this.run = defaultVaultProcessRun,
    this.whichKeeper,
  });

  final VaultProcessRunner run;
  final Future<String?> Function()? whichKeeper;

  Future<String?> resolveExecutable() async {
    if (whichKeeper != null) return whichKeeper!();
    return findExecutable(
      'keeper',
      windowsExtra: const [],
      macExtra: const [
        '/usr/local/bin/keeper',
        '/opt/homebrew/bin/keeper',
      ],
      run: run,
    );
  }

  Future<bool> isAvailable() async {
    final path = await resolveExecutable();
    return path != null && path.isNotEmpty;
  }

  Future<KeeperUpdateResult> updateUsernames({
    required Iterable<({String host, String findUsername, String newUsername})>
        updates,
  }) async {
    final keeper = await _requireKeeper();
    final targets = [
      for (final u in updates)
        if (u.findUsername.trim().isNotEmpty &&
            u.newUsername.trim().isNotEmpty &&
            u.host.trim().isNotEmpty)
          (
            host: normalizeVaultHost(u.host),
            find: u.findUsername.trim().toLowerCase(),
            next: u.newUsername.trim(),
          ),
    ];
    if (targets.isEmpty) {
      return const KeeperUpdateResult(updated: 0, skipped: 0);
    }

    final listed = await run(
      keeper,
      const ['list', '--format=json'],
    );
    if (listed.exitCode != 0) {
      final err = _stderr(listed);
      if (_authError(err)) throw KeeperException('not_signed_in', err);
      throw KeeperException(
        'list_failed',
        err.isEmpty ? 'keeper list failed' : err,
      );
    }

    final records = _asList(listed.stdout.toString());
    var updated = 0;
    var skipped = 0;
    final errors = <String>[];

    for (final raw in records) {
      if (raw is! Map) continue;
      final uid =
          '${raw['record_uid'] ?? raw['uid'] ?? raw['id'] ?? ''}'.trim();
      if (uid.isEmpty) continue;

      Map detail = raw;
      if (_loginOf(detail).isEmpty || _urlsOf(detail).isEmpty) {
        final got = await run(
          keeper,
          ['get', uid, '--format=json'],
        );
        if (got.exitCode != 0) {
          skipped++;
          continue;
        }
        final decoded = jsonDecode(got.stdout.toString());
        if (decoded is Map) {
          detail = decoded;
        } else if (decoded is List && decoded.isNotEmpty && decoded.first is Map) {
          detail = decoded.first as Map;
        } else {
          skipped++;
          continue;
        }
      }

      final login = _loginOf(detail);
      final urls = _urlsOf(detail);
      if (login.isEmpty || urls.isEmpty) {
        skipped++;
        continue;
      }

      ({String host, String find, String next})? match;
      for (final target in targets) {
        if (login.toLowerCase() != target.find) continue;
        for (final url in urls) {
          if (vaultHostMatches(url, target.host)) {
            match = target;
            break;
          }
        }
        if (match != null) break;
      }
      if (match == null) {
        skipped++;
        continue;
      }
      if (login.toLowerCase() == match.next.toLowerCase()) {
        skipped++;
        continue;
      }

      final edited = await run(
        keeper,
        [
          'record-update',
          '-r',
          uid,
          'login=${match.next}',
        ],
      );
      if (edited.exitCode != 0) {
        final err = _stderr(edited);
        if (_authError(err)) throw KeeperException('not_signed_in', err);
        errors.add(err.isEmpty ? uid : err);
        skipped++;
        continue;
      }
      updated++;
    }

    if (updated == 0 && errors.isNotEmpty) {
      throw KeeperException('edit_failed', errors.first);
    }
    return KeeperUpdateResult(
      updated: updated,
      skipped: skipped,
      errors: errors,
    );
  }

  Future<String> _requireKeeper() async {
    final path = await resolveExecutable();
    if (path == null || path.isEmpty) {
      throw const KeeperException('cli_missing');
    }
    return path;
  }

  static String _loginOf(Map item) {
    final direct = '${item['login'] ?? item['username'] ?? ''}'.trim();
    if (direct.isNotEmpty) return direct;
    final fields = item['fields'];
    if (fields is List) {
      for (final field in fields) {
        if (field is! Map) continue;
        final type = '${field['type'] ?? field['field_type'] ?? ''}'.toLowerCase();
        final label = '${field['label'] ?? ''}'.toLowerCase();
        if (type == 'login' ||
            type == 'username' ||
            label == 'login' ||
            label == 'username') {
          final value = field['value'] ?? field['data'];
          if (value is List && value.isNotEmpty) return '${value.first}'.trim();
          if (value != null) return '$value'.trim();
        }
      }
    }
    return '';
  }

  static List<String> _urlsOf(Map item) {
    final out = <String>[];
    void add(Object? value) {
      if (value == null) return;
      if (value is List) {
        for (final entry in value) {
          add(entry);
        }
        return;
      }
      final text = '$value'.trim();
      if (text.isNotEmpty) out.add(text);
    }

    add(item['login_url']);
    add(item['url']);
    add(item['link']);
    final fields = item['fields'];
    if (fields is List) {
      for (final field in fields) {
        if (field is! Map) continue;
        final type = '${field['type'] ?? ''}'.toLowerCase();
        if (type == 'url' || type == 'website') {
          add(field['value']);
        }
      }
    }
    return out;
  }

  static List<dynamic> _asList(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is List) return decoded;
    if (decoded is Map) {
      final items = decoded['records'] ?? decoded['data'] ?? decoded['items'];
      if (items is List) return items;
    }
    return const [];
  }

  static bool _authError(String err) {
    final lower = err.toLowerCase();
    return lower.contains('auth') ||
        lower.contains('login') ||
        lower.contains('not logged') ||
        lower.contains('session') ||
        lower.contains('password');
  }

  static String _stderr(ProcessResult result) =>
      result.stderr.toString().trim();
}
