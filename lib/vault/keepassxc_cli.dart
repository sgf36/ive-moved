import 'dart:convert';
import 'dart:io';

import 'package:ive_moved/vault/host_match.dart';
import 'package:ive_moved/vault/process_util.dart';

/// Errors talking to KeePassXC CLI (`keepassxc-cli`).
class KeePassXcException implements Exception {
  const KeePassXcException(this.code, [this.detail = '']);

  final String code;
  final String detail;

  @override
  String toString() => detail.isEmpty ? code : '$code: $detail';
}

class KeePassXcUpdateResult {
  const KeePassXcUpdateResult({
    required this.updated,
    required this.skipped,
    this.errors = const [],
  });

  final int updated;
  final int skipped;
  final List<String> errors;
}

/// Thin wrapper around keepassxc-cli for username updates after an email move.
///
/// Needs [databasePath] (`.kdbx`) and the master password supplied via
/// [masterPassword] or stdin through [run]. Passwords from entries are never
/// stored in I've Moved.
class KeePassXcCli {
  KeePassXcCli({
    this.run = defaultVaultProcessRun,
    this.whichCli,
    this.databasePath,
    this.masterPassword,
  });

  final VaultProcessRunner run;
  final Future<String?> Function()? whichCli;

  /// Path to the `.kdbx` database. Also read from `IM_KEEPASSXC_DB` when null.
  final String? databasePath;

  /// Master password. Prefer the environment / OS keychain in production;
  /// tests inject a value. Never persisted by I've Moved.
  final String? masterPassword;

  Future<String?> resolveExecutable() async {
    if (whichCli != null) return whichCli!();
    return findExecutable(
      'keepassxc-cli',
      windowsExtra: const [
        r'C:\Program Files\KeePassXC\keepassxc-cli.exe',
        r'C:\Program Files (x86)\KeePassXC\keepassxc-cli.exe',
      ],
      macExtra: const [
        '/usr/local/bin/keepassxc-cli',
        '/opt/homebrew/bin/keepassxc-cli',
        '/Applications/KeePassXC.app/Contents/MacOS/keepassxc-cli',
      ],
      run: run,
    );
  }

  Future<bool> isAvailable() async {
    final path = await resolveExecutable();
    return path != null && path.isNotEmpty;
  }

  String? resolveDatabasePath() {
    final configured = databasePath?.trim();
    if (configured != null && configured.isNotEmpty) return configured;
    final fromEnv = Platform.environment['IM_KEEPASSXC_DB']?.trim();
    if (fromEnv != null && fromEnv.isNotEmpty) return fromEnv;
    return null;
  }

  Future<KeePassXcUpdateResult> updateUsernames({
    required Iterable<({String host, String findUsername, String newUsername})>
        updates,
  }) async {
    final cli = await _requireCli();
    final db = resolveDatabasePath();
    if (db == null || db.isEmpty) {
      throw const KeePassXcException('need_database');
    }
    if (!await File(db).exists()) {
      throw KeePassXcException('need_database', 'missing file');
    }
    final password = masterPassword ??
        Platform.environment['IM_KEEPASSXC_PASSWORD'] ??
        '';
    if (password.isEmpty) {
      throw const KeePassXcException('need_password');
    }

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
      return const KeePassXcUpdateResult(updated: 0, skipped: 0);
    }

    final passwordBytes = utf8.encode('$password\n');

    // List all entries (recursive).
    final listed = await run(
      cli,
      ['ls', '-R', '-f', db],
      stdinBytes: passwordBytes,
    );
    if (listed.exitCode != 0) {
      throw KeePassXcException(
        'list_failed',
        _stderr(listed).isEmpty ? 'keepassxc-cli ls failed' : _stderr(listed),
      );
    }
    final entries = listed.stdout
        .toString()
        .split(RegExp(r'\r?\n'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty && !s.endsWith('/'))
        .toList();

    var updated = 0;
    var skipped = 0;
    final errors = <String>[];

    for (final entry in entries) {
      final shown = await run(
        cli,
        ['show', '-s', '-a', 'UserName', '-a', 'URL', db, entry],
        stdinBytes: passwordBytes,
      );
      if (shown.exitCode != 0) {
        skipped++;
        continue;
      }
      final lines = shown.stdout
          .toString()
          .split(RegExp(r'\r?\n'))
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      // With -a twice, keepassxc-cli prints attribute values in order.
      if (lines.length < 2) {
        skipped++;
        continue;
      }
      final username = lines[0];
      final url = lines[1];
      if (username.isEmpty || url.isEmpty) {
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
        cli,
        ['edit', '--username', match.next, db, entry],
        stdinBytes: passwordBytes,
      );
      if (edited.exitCode != 0) {
        errors.add(_stderr(edited).isEmpty ? entry : _stderr(edited));
        skipped++;
        continue;
      }
      updated++;
    }

    if (updated == 0 && errors.isNotEmpty) {
      throw KeePassXcException('edit_failed', errors.first);
    }
    return KeePassXcUpdateResult(
      updated: updated,
      skipped: skipped,
      errors: errors,
    );
  }

  Future<String> _requireCli() async {
    final path = await resolveExecutable();
    if (path == null || path.isEmpty) {
      throw const KeePassXcException('cli_missing');
    }
    return path;
  }

  static String _stderr(ProcessResult result) =>
      result.stderr.toString().trim();
}
