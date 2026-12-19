import 'dart:convert';
import 'dart:io';

import 'package:ive_moved/vault/host_match.dart';
import 'package:ive_moved/vault/process_util.dart';

/// Errors talking to the Bitwarden CLI (`bw`).
class BitwardenException implements Exception {
  const BitwardenException(this.code, [this.detail = '']);

  final String code;
  final String detail;

  @override
  String toString() => detail.isEmpty ? code : '$code: $detail';
}

class BitwardenUpdateResult {
  const BitwardenUpdateResult({
    required this.updated,
    required this.skipped,
    this.errors = const [],
  });

  final int updated;
  final int skipped;
  final List<String> errors;
}

/// Thin wrapper around Bitwarden CLI for username updates after an email move.
///
/// Requires an unlocked session (`BW_SESSION`). Passwords are never stored in
/// I've Moved — only item ids and usernames needed to match and edit.
class BitwardenCli {
  BitwardenCli({
    this.run = defaultVaultProcessRun,
    this.whichBw,
    this.sessionFromEnv,
  });

  final VaultProcessRunner run;

  /// Override for tests.
  final Future<String?> Function()? whichBw;

  /// Override BW_SESSION lookup for tests.
  final String? Function()? sessionFromEnv;

  Future<String?> resolveExecutable() async {
    if (whichBw != null) return whichBw!();
    return findExecutable(
      'bw',
      windowsExtra: [
        r'C:\Program Files\Bitwarden CLI\bw.exe',
        if (Platform.environment['LOCALAPPDATA'] != null)
          '${Platform.environment['LOCALAPPDATA']}\\Microsoft\\WinGet\\Links\\bw.exe',
      ],
      macExtra: const [
        '/usr/local/bin/bw',
        '/opt/homebrew/bin/bw',
      ],
      run: run,
    );
  }

  Future<bool> isAvailable() async {
    final path = await resolveExecutable();
    return path != null && path.isNotEmpty;
  }

  /// Lists login items. Passwords and TOTP are dropped immediately and never
  /// returned.
  Future<List<({String id, String title, String username, List<String> uris, DateTime? revised})>>
      listLogins() async {
    final bw = await _requireBw();
    final session = sessionFromEnv?.call() ?? Platform.environment['BW_SESSION'];
    if (session == null || session.isEmpty) {
      throw const BitwardenException('not_unlocked');
    }
    final env = {...Platform.environment, 'BW_SESSION': session};
    final listed = await run(
      bw,
      const ['list', 'items'],
      environment: env,
    );
    if (listed.exitCode != 0) {
      final err = _stderr(listed);
      if (err.toLowerCase().contains('vault is locked') ||
          err.toLowerCase().contains('session')) {
        throw BitwardenException('not_unlocked', err);
      }
      throw BitwardenException(
        'list_failed',
        err.isEmpty ? 'bw list items failed' : err,
      );
    }
    final items = jsonDecode(listed.stdout.toString());
    if (items is! List) {
      throw const BitwardenException('list_failed', 'bad_json');
    }
    final out = <({String id, String title, String username, List<String> uris, DateTime? revised})>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      final type = raw['type'];
      if (type != 1 && '$type' != '1') continue;
      final id = '${raw['id'] ?? ''}'.trim();
      if (id.isEmpty) continue;
      final login = raw['login'];
      if (login is! Map) continue;
      final username = '${login['username'] ?? ''}'.trim();
      final uris = _uris(login);
      login['password'] = null;
      login['totp'] = null;
      if (username.isEmpty || uris.isEmpty) continue;
      DateTime? revised;
      final stamp = '${raw['revisionDate'] ?? raw['revision_date'] ?? ''}'.trim();
      if (stamp.isNotEmpty) revised = DateTime.tryParse(stamp)?.toLocal();
      final title = '${raw['name'] ?? raw['title'] ?? ''}'.trim();
      out.add(
        (
          id: id,
          title: title,
          username: username,
          uris: uris,
          revised: revised,
        ),
      );
    }
    return out;
  }

  Future<BitwardenUpdateResult> updateUsernames({
    required Iterable<({String host, String findUsername, String newUsername})>
        updates,
  }) async {
    final bw = await _requireBw();
    final session = sessionFromEnv?.call() ?? Platform.environment['BW_SESSION'];
    if (session == null || session.isEmpty) {
      throw const BitwardenException('not_unlocked');
    }
    final env = {...Platform.environment, 'BW_SESSION': session};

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
      return const BitwardenUpdateResult(updated: 0, skipped: 0);
    }

    final listed = await run(
      bw,
      const ['list', 'items'],
      environment: env,
    );
    if (listed.exitCode != 0) {
      final err = _stderr(listed);
      if (err.toLowerCase().contains('vault is locked') ||
          err.toLowerCase().contains('session')) {
        throw BitwardenException('not_unlocked', err);
      }
      throw BitwardenException(
        'list_failed',
        err.isEmpty ? 'bw list items failed' : err,
      );
    }
    final items = jsonDecode(listed.stdout.toString());
    if (items is! List) {
      throw const BitwardenException('list_failed', 'bad_json');
    }

    var updated = 0;
    var skipped = 0;
    final errors = <String>[];

    for (final raw in items) {
      if (raw is! Map) continue;
      // Login type == 1
      final type = raw['type'];
      if (type != 1 && '$type' != '1') {
        skipped++;
        continue;
      }
      final id = '${raw['id'] ?? ''}'.trim();
      if (id.isEmpty) continue;

      final login = raw['login'];
      if (login is! Map) {
        skipped++;
        continue;
      }
      final username = '${login['username'] ?? ''}'.trim();
      final uris = _uris(login);
      if (username.isEmpty || uris.isEmpty) {
        skipped++;
        continue;
      }

      ({String host, String find, String next})? match;
      for (final target in targets) {
        if (username.toLowerCase() != target.find) continue;
        for (final uri in uris) {
          if (vaultHostMatches(uri, target.host)) {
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
      if (username.toLowerCase() == match.next.toLowerCase()) {
        skipped++;
        continue;
      }

      final edited = jsonDecode(jsonEncode(raw)) as Map<String, dynamic>;
      final loginCopy = Map<String, dynamic>.from(edited['login'] as Map);
      loginCopy['username'] = match.next;
      edited['login'] = loginCopy;

      final encoded = base64Encode(utf8.encode(jsonEncode(edited)));
      final result = await run(
        bw,
        ['edit', 'item', id, encoded],
        environment: env,
      );
      if (result.exitCode != 0) {
        errors.add(_stderr(result).isEmpty ? id : _stderr(result));
        skipped++;
        continue;
      }
      updated++;
    }

    if (updated == 0 && errors.isNotEmpty) {
      throw BitwardenException('edit_failed', errors.first);
    }
    return BitwardenUpdateResult(
      updated: updated,
      skipped: skipped,
      errors: errors,
    );
  }

  Future<String> _requireBw() async {
    final path = await resolveExecutable();
    if (path == null || path.isEmpty) {
      throw const BitwardenException('cli_missing');
    }
    return path;
  }

  static List<String> _uris(Map login) {
    final out = <String>[];
    final uris = login['uris'];
    if (uris is List) {
      for (final entry in uris) {
        if (entry is Map && entry['uri'] != null) {
          out.add('${entry['uri']}');
        } else if (entry is String) {
          out.add(entry);
        }
      }
    }
    return out;
  }

  static String _stderr(ProcessResult result) =>
      result.stderr.toString().trim();
}
