import 'dart:convert';
import 'dart:io';

import 'package:ive_moved/vault/host_match.dart';
import 'package:ive_moved/vault/process_util.dart';

/// Errors talking to the Proton Pass CLI (`pass-cli`).
class ProtonPassException implements Exception {
  const ProtonPassException(this.code, [this.detail = '']);

  final String code;
  final String detail;

  @override
  String toString() => detail.isEmpty ? code : '$code: $detail';
}

class ProtonPassUpdateResult {
  const ProtonPassUpdateResult({
    required this.updated,
    required this.skipped,
    this.errors = const [],
  });

  final int updated;
  final int skipped;
  final List<String> errors;
}

/// Thin wrapper around Proton Pass CLI for username/email updates.
///
/// Requires `pass-cli` authenticated. Passwords are never stored in I've Moved.
class ProtonPassCli {
  ProtonPassCli({
    this.run = defaultVaultProcessRun,
    this.whichPassCli,
  });

  final VaultProcessRunner run;
  final Future<String?> Function()? whichPassCli;

  Future<String?> resolveExecutable() async {
    if (whichPassCli != null) return whichPassCli!();
    return findExecutable(
      'pass-cli',
      windowsExtra: const [],
      macExtra: const [
        '/usr/local/bin/pass-cli',
        '/opt/homebrew/bin/pass-cli',
      ],
      run: run,
    );
  }

  Future<bool> isAvailable() async {
    final path = await resolveExecutable();
    return path != null && path.isNotEmpty;
  }

  Future<ProtonPassUpdateResult> updateUsernames({
    required Iterable<({String host, String findUsername, String newUsername})>
        updates,
  }) async {
    final cli = await _requireCli();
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
      return const ProtonPassUpdateResult(updated: 0, skipped: 0);
    }

    final vaults = await _listVaults(cli);
    if (vaults.isEmpty) {
      throw const ProtonPassException('not_signed_in');
    }

    var updated = 0;
    var skipped = 0;
    final errors = <String>[];

    for (final vault in vaults) {
      final listed = await run(
        cli,
        [
          'item',
          'list',
          '--share-id',
          vault.shareId,
          '--filter-type',
          'login',
          '--output',
          'json',
        ],
      );
      if (listed.exitCode != 0) {
        final err = _stderr(listed);
        if (_authError(err)) throw ProtonPassException('not_signed_in', err);
        skipped++;
        continue;
      }

      final items = _itemsFromList(listed.stdout.toString());
      for (final summary in items) {
        final itemId = '${summary['item_id'] ?? summary['id'] ?? ''}'.trim();
        if (itemId.isEmpty) continue;

        final viewed = await run(
          cli,
          [
            'item',
            'view',
            '--share-id',
            vault.shareId,
            '--item-id',
            itemId,
            '--output',
            'json',
          ],
        );
        if (viewed.exitCode != 0) {
          skipped++;
          continue;
        }
        final detail = _asMap(viewed.stdout.toString());
        if (detail == null) {
          skipped++;
          continue;
        }

        final username = _field(detail, 'username');
        final email = _field(detail, 'email');
        final urls = _urls(detail);
        if (urls.isEmpty) {
          skipped++;
          continue;
        }

        ({String host, String find, String next})? match;
        var touchUsername = false;
        var touchEmail = false;
        for (final target in targets) {
          final hostHit = urls.any((u) => vaultHostMatches(u, target.host));
          if (!hostHit) continue;
          if (username.toLowerCase() == target.find) {
            match = target;
            touchUsername = true;
          }
          if (email.toLowerCase() == target.find) {
            match = target;
            touchEmail = true;
          }
          if (match != null) break;
        }
        if (match == null) {
          skipped++;
          continue;
        }
        if (!touchUsername && !touchEmail) {
          skipped++;
          continue;
        }
        if (touchUsername &&
            username.toLowerCase() == match.next.toLowerCase() &&
            (!touchEmail || email.toLowerCase() == match.next.toLowerCase())) {
          skipped++;
          continue;
        }

        final args = <String>[
          'item',
          'update',
          '--share-id',
          vault.shareId,
          '--item-id',
          itemId,
        ];
        if (touchUsername) args.addAll(['--field', 'username=${match.next}']);
        if (touchEmail) args.addAll(['--field', 'email=${match.next}']);

        final edited = await run(cli, args);
        if (edited.exitCode != 0) {
          final err = _stderr(edited);
          if (_authError(err)) throw ProtonPassException('not_signed_in', err);
          errors.add(err.isEmpty ? itemId : err);
          skipped++;
          continue;
        }
        updated++;
      }
    }

    if (updated == 0 && errors.isNotEmpty) {
      throw ProtonPassException('edit_failed', errors.first);
    }
    return ProtonPassUpdateResult(
      updated: updated,
      skipped: skipped,
      errors: errors,
    );
  }

  Future<List<({String shareId, String name})>> _listVaults(String cli) async {
    final result = await run(
      cli,
      const ['vault', 'list', '--output', 'json'],
    );
    if (result.exitCode != 0) {
      final err = _stderr(result);
      if (_authError(err)) throw ProtonPassException('not_signed_in', err);
      throw ProtonPassException(
        'list_failed',
        err.isEmpty ? 'pass-cli vault list failed' : err,
      );
    }
    final decoded = jsonDecode(result.stdout.toString());
    final list = decoded is List
        ? decoded
        : (decoded is Map
            ? (decoded['vaults'] as List? ?? decoded['items'] as List? ?? const [])
            : const []);
    final out = <({String shareId, String name})>[];
    for (final raw in list) {
      if (raw is! Map) continue;
      final shareId =
          '${raw['share_id'] ?? raw['shareId'] ?? raw['id'] ?? ''}'.trim();
      if (shareId.isEmpty) continue;
      final name = '${raw['name'] ?? raw['vault_name'] ?? ''}'.trim();
      out.add((shareId: shareId, name: name));
    }
    return out;
  }

  Future<String> _requireCli() async {
    final path = await resolveExecutable();
    if (path == null || path.isEmpty) {
      throw const ProtonPassException('cli_missing');
    }
    return path;
  }

  static List<Map> _itemsFromList(String raw) {
    final decoded = jsonDecode(raw);
    final list = decoded is Map
        ? (decoded['items'] as List? ?? const [])
        : decoded is List
            ? decoded
            : const [];
    return [
      for (final item in list)
        if (item is Map) item,
    ];
  }

  static Map? _asMap(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is Map) {
      final item = decoded['item'];
      if (item is Map) return {...decoded, ...item};
      final content = decoded['content'];
      if (content is Map) return {...decoded, ...content};
      return decoded;
    }
    return null;
  }

  static String _field(Map item, String name) {
    final direct = item[name];
    if (direct != null && '$direct'.trim().isNotEmpty) {
      return '$direct'.trim();
    }
    final content = item['content'];
    if (content is Map && content[name] != null) {
      return '${content[name]}'.trim();
    }
    final login = item['login'];
    if (login is Map && login[name] != null) {
      return '${login[name]}'.trim();
    }
    final fields = item['fields'];
    if (fields is List) {
      for (final field in fields) {
        if (field is! Map) continue;
        final key = '${field['name'] ?? field['id'] ?? ''}'.toLowerCase();
        if (key == name) return '${field['value'] ?? ''}'.trim();
      }
    }
    if (fields is Map && fields[name] != null) {
      return '${fields[name]}'.trim();
    }
    return '';
  }

  static List<String> _urls(Map item) {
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
      if (text.isEmpty) return;
      if (text.contains(',')) {
        for (final part in text.split(',')) {
          final p = part.trim();
          if (p.isNotEmpty) out.add(p);
        }
        return;
      }
      out.add(text);
    }

    add(item['urls']);
    add(item['url']);
    add(item['website']);
    final content = item['content'];
    if (content is Map) {
      add(content['urls']);
      add(content['url']);
    }
    final login = item['login'];
    if (login is Map) add(login['urls']);
    return out;
  }

  static bool _authError(String err) {
    final lower = err.toLowerCase();
    return lower.contains('auth') ||
        lower.contains('login') ||
        lower.contains('sign') ||
        lower.contains('unlock') ||
        lower.contains('not authenticated') ||
        lower.contains('session');
  }

  static String _stderr(ProcessResult result) =>
      result.stderr.toString().trim();
}
