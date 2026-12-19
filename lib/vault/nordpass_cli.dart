import 'dart:convert';
import 'dart:io';

import 'package:ive_moved/vault/host_match.dart';
import 'package:ive_moved/vault/process_util.dart';

/// Errors talking to the NordPass CLI (`np`).
class NordPassException implements Exception {
  const NordPassException(this.code, [this.detail = '']);

  final String code;
  final String detail;

  @override
  String toString() => detail.isEmpty ? code : '$code: $detail';
}

class NordPassUpdateResult {
  const NordPassUpdateResult({
    required this.updated,
    required this.skipped,
    this.errors = const [],
  });

  final int updated;
  final int skipped;
  final List<String> errors;
}

/// Thin wrapper around NordPass CLI for username updates after an email move.
///
/// Requires `np` on PATH, signed in (`np signin`) and unlocked (`np unlock`).
/// Passwords are never stored in I've Moved.
class NordPassCli {
  NordPassCli({
    this.run = defaultVaultProcessRun,
    this.whichNp,
  });

  final VaultProcessRunner run;
  final Future<String?> Function()? whichNp;

  Future<String?> resolveExecutable() async {
    if (whichNp != null) return whichNp!();
    return findExecutable(
      'np',
      windowsExtra: const [],
      macExtra: const [
        '/usr/local/bin/np',
        '/opt/homebrew/bin/np',
      ],
      run: run,
    );
  }

  Future<bool> isAvailable() async {
    final path = await resolveExecutable();
    return path != null && path.isNotEmpty;
  }

  Future<NordPassUpdateResult> updateUsernames({
    required Iterable<({String host, String findUsername, String newUsername})>
        updates,
  }) async {
    final np = await _requireNp();
    final targets = _targets(updates);
    if (targets.isEmpty) {
      return const NordPassUpdateResult(updated: 0, skipped: 0);
    }

    final listed = await run(
      np,
      const ['item', 'list', '--type', 'password', '--format', 'json'],
    );
    if (listed.exitCode != 0) {
      final err = _stderr(listed);
      if (_locked(err)) throw NordPassException('not_unlocked', err);
      throw NordPassException(
        'list_failed',
        err.isEmpty ? 'np item list failed' : err,
      );
    }

    final items = _asList(listed.stdout.toString());
    var updated = 0;
    var skipped = 0;
    final errors = <String>[];

    for (final raw in items) {
      if (raw is! Map) continue;
      final id = '${raw['id'] ?? raw['uuid'] ?? ''}'.trim();
      if (id.isEmpty) continue;

      Map detail = raw;
      // List payloads are often summaries — fetch full item when needed.
      if (!_hasUsername(detail) || _urlsOf(detail).isEmpty) {
        final got = await run(
          np,
          ['item', 'get', id, '--format', 'json'],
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

      final username = _usernameOf(detail);
      final urls = _urlsOf(detail);
      if (username.isEmpty || urls.isEmpty) {
        skipped++;
        continue;
      }

      final match = _match(targets, username, urls);
      if (match == null) {
        skipped++;
        continue;
      }
      if (username.toLowerCase() == match.next.toLowerCase()) {
        skipped++;
        continue;
      }

      final edited = await run(
        np,
        ['item', 'edit', id, '--username', match.next],
      );
      if (edited.exitCode != 0) {
        final err = _stderr(edited);
        if (_locked(err)) throw NordPassException('not_unlocked', err);
        errors.add(err.isEmpty ? id : err);
        skipped++;
        continue;
      }
      updated++;
    }

    if (updated == 0 && errors.isNotEmpty) {
      throw NordPassException('edit_failed', errors.first);
    }
    return NordPassUpdateResult(
      updated: updated,
      skipped: skipped,
      errors: errors,
    );
  }

  Future<String> _requireNp() async {
    final path = await resolveExecutable();
    if (path == null || path.isEmpty) {
      throw const NordPassException('cli_missing');
    }
    return path;
  }

  static List<({String host, String find, String next})> _targets(
    Iterable<({String host, String findUsername, String newUsername})> updates,
  ) =>
      [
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

  static ({String host, String find, String next})? _match(
    List<({String host, String find, String next})> targets,
    String username,
    List<String> urls,
  ) {
    final user = username.toLowerCase();
    for (final target in targets) {
      if (user != target.find) continue;
      for (final url in urls) {
        if (vaultHostMatches(url, target.host)) return target;
      }
    }
    return null;
  }

  static bool _hasUsername(Map item) => _usernameOf(item).isNotEmpty;

  static String _usernameOf(Map item) {
    final direct = '${item['username'] ?? item['userName'] ?? ''}'.trim();
    if (direct.isNotEmpty) return direct;
    final fields = item['fields'];
    if (fields is Map && fields['username'] != null) {
      return '${fields['username']}'.trim();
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
      if (value is Map && value['url'] != null) {
        out.add('${value['url']}');
        return;
      }
      final text = '$value'.trim();
      if (text.isNotEmpty) out.add(text);
    }

    add(item['url']);
    add(item['urls']);
    add(item['website']);
    final fields = item['fields'];
    if (fields is Map) add(fields['url']);
    return out;
  }

  static List<dynamic> _asList(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is List) return decoded;
    if (decoded is Map) {
      final items = decoded['items'] ?? decoded['data'];
      if (items is List) return items;
    }
    return const [];
  }

  static bool _locked(String err) {
    final lower = err.toLowerCase();
    return lower.contains('unlock') ||
        lower.contains('locked') ||
        lower.contains('sign in') ||
        lower.contains('signin') ||
        lower.contains('not signed');
  }

  static String _stderr(ProcessResult result) =>
      result.stderr.toString().trim();
}
