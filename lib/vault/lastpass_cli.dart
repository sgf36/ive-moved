import 'dart:convert';
import 'dart:io';

import 'package:ive_moved/vault/host_match.dart';
import 'package:ive_moved/vault/process_util.dart';

/// Errors talking to the LastPass CLI (`lpass`).
class LastPassException implements Exception {
  const LastPassException(this.code, [this.detail = '']);

  final String code;
  final String detail;

  @override
  String toString() => detail.isEmpty ? code : '$code: $detail';
}

class LastPassUpdateResult {
  const LastPassUpdateResult({
    required this.updated,
    required this.skipped,
    this.errors = const [],
  });

  final int updated;
  final int skipped;
  final List<String> errors;
}

/// Thin wrapper around lastpass-cli for username updates after an email move.
///
/// Requires `lpass` on PATH and an active agent session (`lpass login`).
/// Passwords are never stored in I've Moved.
class LastPassCli {
  LastPassCli({
    this.run = defaultVaultProcessRun,
    this.whichLpass,
  });

  final VaultProcessRunner run;
  final Future<String?> Function()? whichLpass;

  Future<String?> resolveExecutable() async {
    if (whichLpass != null) return whichLpass!();
    return findExecutable(
      'lpass',
      windowsExtra: const [],
      macExtra: const [
        '/usr/local/bin/lpass',
        '/opt/homebrew/bin/lpass',
      ],
      run: run,
    );
  }

  Future<bool> isAvailable() async {
    final path = await resolveExecutable();
    return path != null && path.isNotEmpty;
  }

  /// Lists logins (username + url only). Password fields from `lpass show`
  /// are never kept.
  Future<List<({String id, String title, String username, String url})>>
      listLogins() async {
    final lpass = await _requireLpass();
    final status = await run(lpass, const ['status', '--quiet']);
    if (status.exitCode != 0) {
      throw const LastPassException('not_signed_in');
    }
    final listed = await run(
      lpass,
      const ['ls', '--sync=no', '--format=%ai'],
    );
    if (listed.exitCode != 0) {
      throw LastPassException(
        'list_failed',
        _stderr(listed).isEmpty ? 'lpass ls failed' : _stderr(listed),
      );
    }
    final ids = listed.stdout
        .toString()
        .split(RegExp(r'\r?\n'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final out = <({String id, String title, String username, String url})>[];
    for (final id in ids) {
      final shown = await run(
        lpass,
        ['show', '--sync=no', '--json', id],
      );
      if (shown.exitCode != 0) continue;
      final item = _parseShow(shown.stdout.toString());
      if (item == null) continue;
      final username = '${item['username'] ?? ''}'.trim();
      final url = '${item['url'] ?? ''}'.trim();
      if (username.isEmpty || url.isEmpty || _isSecureNote(url)) continue;
      final title = '${item['name'] ?? item['fullname'] ?? ''}'.trim();
      out.add((id: id, title: title, username: username, url: url));
    }
    return out;
  }

  static Map? _parseShow(String stdout) {
    try {
      final decoded = jsonDecode(stdout);
      if (decoded is List && decoded.isNotEmpty && decoded.first is Map) {
        return decoded.first as Map;
      }
      if (decoded is Map) return decoded;
    } catch (_) {}
    return null;
  }

  Future<LastPassUpdateResult> updateUsernames({
    required Iterable<({String host, String findUsername, String newUsername})>
        updates,
  }) async {
    final lpass = await _requireLpass();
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
      return const LastPassUpdateResult(updated: 0, skipped: 0);
    }

    final status = await run(lpass, const ['status', '--quiet']);
    if (status.exitCode != 0) {
      throw const LastPassException('not_signed_in');
    }

    // Enumerate ids, then fetch JSON details for matching.
    final listed = await run(
      lpass,
      const ['ls', '--sync=no', '--format=%ai'],
    );
    if (listed.exitCode != 0) {
      throw LastPassException(
        'list_failed',
        _stderr(listed).isEmpty ? 'lpass ls failed' : _stderr(listed),
      );
    }
    final ids = listed.stdout
        .toString()
        .split(RegExp(r'\r?\n'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    var updated = 0;
    var skipped = 0;
    final errors = <String>[];

    for (final id in ids) {
      final shown = await run(
        lpass,
        ['show', '--sync=no', '--json', id],
      );
      if (shown.exitCode != 0) {
        skipped++;
        continue;
      }
      final decoded = jsonDecode(shown.stdout.toString());
      final Map item;
      if (decoded is List && decoded.isNotEmpty && decoded.first is Map) {
        item = decoded.first as Map;
      } else if (decoded is Map) {
        item = decoded;
      } else {
        skipped++;
        continue;
      }

      final username = '${item['username'] ?? ''}'.trim();
      final url = '${item['url'] ?? ''}'.trim();
      if (username.isEmpty || url.isEmpty || _isSecureNote(url)) {
        skipped++;
        continue;
      }

      ({String host, String find, String next})? match;
      for (final target in targets) {
        if (username.toLowerCase() != target.find) continue;
        if (vaultHostMatches(url, target.host)) {
          match = target;
          break;
        }
      }
      if (match == null) {
        skipped++;
        continue;
      }
      if (username.toLowerCase() == match.next.toLowerCase()) {
        skipped++;
        continue;
      }

      final edited = await run(
        lpass,
        [
          'edit',
          '--sync=no',
          '--non-interactive',
          '--username=${match.next}',
          id,
        ],
      );
      if (edited.exitCode != 0) {
        errors.add(_stderr(edited).isEmpty ? id : _stderr(edited));
        skipped++;
        continue;
      }
      updated++;
    }

    if (updated == 0 && errors.isNotEmpty) {
      throw LastPassException('edit_failed', errors.first);
    }
    return LastPassUpdateResult(
      updated: updated,
      skipped: skipped,
      errors: errors,
    );
  }

  Future<String> _requireLpass() async {
    final path = await resolveExecutable();
    if (path == null || path.isEmpty) {
      throw const LastPassException('cli_missing');
    }
    return path;
  }

  static bool _isSecureNote(String url) {
    final lower = url.trim().toLowerCase();
    return lower == 'http://sn' || lower == 'https://sn';
  }

  static String _stderr(ProcessResult result) =>
      result.stderr.toString().trim();
}
