import 'dart:convert';
import 'dart:io';

/// Errors talking to the 1Password CLI (`op`).
class OnePasswordException implements Exception {
  const OnePasswordException(this.code, [this.detail = '']);

  final String code;
  final String detail;

  @override
  String toString() => detail.isEmpty ? code : '$code: $detail';
}

/// Thin wrapper around 1Password CLI for username updates after an email move.
///
/// Requires [op](https://developer.1password.com/docs/cli) on PATH (or a known
/// install location) and an unlocked 1Password desktop session / sign-in.
/// Passwords are never read into I've Moved state — only item ids and usernames
/// needed to match and edit.
class OnePasswordCli {
  OnePasswordCli({
    this.runProcess = Process.run,
    this.whichOp,
  });

  final Future<ProcessResult> Function(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    Map<String, String>? environment,
    bool includeParentEnvironment,
    bool runInShell,
    Encoding? stdoutEncoding,
    Encoding? stderrEncoding,
  }) runProcess;

  /// Override for tests. Production resolves `op` on PATH / known folders.
  final Future<String?> Function()? whichOp;

  Future<String?> resolveExecutable() async {
    if (whichOp != null) return whichOp!();
    return _findOpExecutable();
  }

  Future<bool> isAvailable() async {
    final path = await resolveExecutable();
    return path != null && path.isNotEmpty;
  }

  /// Asks the desktop app to authorize CLI (`op signin`). Does not wait.
  ///
  /// With app integration on, 1Password shows an authorize prompt. With it
  /// off, the CLI still starts so the user can finish Settings → Developer.
  Future<bool> requestUnlock({
    Future<bool> Function(String executable, List<String> arguments)?
        startDetached,
  }) async {
    final op = await resolveExecutable();
    if (op == null || op.isEmpty) return false;
    final launch = startDetached ?? _defaultDetachedLaunch;
    return launch(op, const ['signin']);
  }

  static Future<bool> _defaultDetachedLaunch(
    String executable,
    List<String> arguments,
  ) async {
    try {
      await Process.start(
        executable,
        arguments,
        mode: ProcessStartMode.detached,
        runInShell: false,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Confirms CLI works and returns a short status line (account email if any).
  Future<String> statusLine() async {
    final op = await _requireOp();
    final result = await _run(op, const ['account', 'list', '--format=json']);
    if (result.exitCode != 0) {
      throw OnePasswordException(
        'not_signed_in',
        _stderr(result).isEmpty ? 'op account list failed' : _stderr(result),
      );
    }
    final decoded = jsonDecode(result.stdout.toString());
    if (decoded is! List || decoded.isEmpty) {
      // Desktop app can be signed in while CLI integration is off — empty list.
      throw const OnePasswordException('op_cli_integration');
    }
    final first = decoded.first;
    if (first is Map) {
      final email = '${first['email'] ?? first['url'] ?? ''}'.trim();
      if (email.isNotEmpty) return email;
    }
    return '1Password';
  }

  /// Returns username/password for one item. Caller must not persist the password.
  Future<({String username, String password, String title})?> revealItem(
    String itemId,
  ) async {
    final op = await _requireOp();
    final detail = await _run(op, ['item', 'get', itemId, '--format=json']);
    if (detail.exitCode != 0) return null;
    final item = jsonDecode(detail.stdout.toString());
    if (item is! Map) return null;
    final username = _loginUsername(item)?.trim() ?? '';
    final password = _loginPassword(item)?.trim() ?? '';
    if (username.isEmpty && password.isEmpty) return null;
    final title = '${item['title'] ?? item['name'] ?? ''}'.trim();
    return (username: username, password: password, title: title);
  }

  /// Finds a login by host + username and reveals it ephemerally.
  Future<({String username, String password, String title})?>
      revealMatchingLogin({
    required String host,
    required String username,
  }) async {
    final op = await _requireOp();
    final find = username.trim().toLowerCase();
    final targetHost = _normalizeHost(host);
    if (find.isEmpty || targetHost.isEmpty) return null;

    final listed = await _run(op, const [
      'item',
      'list',
      '--categories',
      'Login',
      '--format=json',
    ]);
    if (listed.exitCode != 0) {
      throw OnePasswordException(
        'list_failed',
        _stderr(listed).isEmpty ? 'op item list failed' : _stderr(listed),
      );
    }
    final items = jsonDecode(listed.stdout.toString());
    if (items is! List) return null;

    for (final raw in items) {
      if (raw is! Map) continue;
      final id = '${raw['id'] ?? ''}'.trim();
      if (id.isEmpty) continue;
      final detail = await _run(op, ['item', 'get', id, '--format=json']);
      if (detail.exitCode != 0) continue;
      final item = jsonDecode(detail.stdout.toString());
      if (item is! Map) continue;
      final user = _loginUsername(item)?.trim() ?? '';
      final urls = _loginUrls(item);
      if (user.toLowerCase() != find) continue;
      if (!urls.any((url) => _hostMatches(url, targetHost))) continue;
      final password = _loginPassword(item)?.trim() ?? '';
      final title = '${item['title'] ?? item['name'] ?? ''}'.trim();
      return (username: user, password: password, title: title);
    }
    return null;
  }

  /// Lists Login items from `op item list` only — no per-item get, no passwords.
  ///
  /// Username comes from `additional_information` (CLI list field) or a title
  /// that looks like an email. Items without a usable username are skipped.
  Future<List<({String id, String title, String username, List<String> urls, DateTime? updated})>>
      listLogins() async {
    final op = await _requireOp();
    final listed = await _run(op, const [
      'item',
      'list',
      '--categories',
      'Login',
      '--format=json',
    ]);
    if (listed.exitCode != 0) {
      throw OnePasswordException(
        'list_failed',
        _stderr(listed).isEmpty ? 'op item list failed' : _stderr(listed),
      );
    }
    final items = jsonDecode(listed.stdout.toString());
    if (items is! List) {
      throw const OnePasswordException('list_failed', 'bad_json');
    }
    final out = <({String id, String title, String username, List<String> urls, DateTime? updated})>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      final id = '${raw['id'] ?? ''}'.trim();
      if (id.isEmpty) continue;
      final title = '${raw['title'] ?? raw['name'] ?? ''}'.trim();
      var username = '${raw['additional_information'] ?? ''}'.trim();
      if (username.contains('\n')) {
        username = username.split(RegExp(r'\r?\n')).first.trim();
      }
      if (username.isEmpty && title.contains('@')) username = title;
      if (username.isEmpty) continue;
      final urls = _loginUrls(raw);
      if (urls.isEmpty) continue;
      DateTime? updated;
      final stamp = '${raw['updated_at'] ?? raw['updatedAt'] ?? ''}'.trim();
      if (stamp.isNotEmpty) updated = DateTime.tryParse(stamp)?.toLocal();
      out.add(
        (
          id: id,
          title: title,
          username: username,
          urls: urls,
          updated: updated,
        ),
      );
    }
    return out;
  }

  /// Updates login usernames that match [findUsername] on hosts in [updates].
  Future<OnePasswordUpdateResult> updateUsernames({
    required Iterable<({String host, String findUsername, String newUsername})>
        updates,
  }) async {
    final op = await _requireOp();
    final targets = [
      for (final u in updates)
        if (u.findUsername.trim().isNotEmpty &&
            u.newUsername.trim().isNotEmpty &&
            u.host.trim().isNotEmpty)
          (
            host: _normalizeHost(u.host),
            find: u.findUsername.trim().toLowerCase(),
            next: u.newUsername.trim(),
          ),
    ];
    if (targets.isEmpty) {
      return const OnePasswordUpdateResult(updated: 0, skipped: 0);
    }

    final listed = await _run(op, const [
      'item',
      'list',
      '--categories',
      'Login',
      '--format=json',
    ]);
    if (listed.exitCode != 0) {
      throw OnePasswordException(
        'list_failed',
        _stderr(listed).isEmpty ? 'op item list failed' : _stderr(listed),
      );
    }
    final items = jsonDecode(listed.stdout.toString());
    if (items is! List) {
      throw const OnePasswordException('list_failed', 'bad_json');
    }

    var updated = 0;
    var skipped = 0;
    final errors = <String>[];

    for (final raw in items) {
      if (raw is! Map) continue;
      final id = '${raw['id'] ?? ''}'.trim();
      if (id.isEmpty) continue;

      final listedUser = _listedUsername(raw);
      final listedUrls = _loginUrls(raw);

      ({String host, String find, String next})? listedTarget;
      var alreadyNew = false;
      var hostCouldMatch = listedUrls.isEmpty;
      for (final target in targets) {
        final hostOk = listedUrls.isEmpty
            ? true
            : listedUrls.any((url) => _hostMatches(url, target.host));
        if (!hostOk) continue;
        hostCouldMatch = true;
        if (listedUser.isEmpty) {
          listedTarget ??= target;
          continue;
        }
        final user = listedUser.toLowerCase();
        if (user == target.next.toLowerCase()) {
          alreadyNew = true;
          break;
        }
        if (user == target.find) {
          listedTarget = target;
        }
      }
      if (alreadyNew) {
        skipped++;
        continue;
      }
      if (!hostCouldMatch) {
        skipped++;
        continue;
      }
      if (listedUser.isNotEmpty && listedTarget == null) {
        skipped++;
        continue;
      }
      if (listedUser.isEmpty && listedUrls.isEmpty) {
        skipped++;
        continue;
      }

      final detail = await _run(op, ['item', 'get', id, '--format=json']);
      if (detail.exitCode != 0) {
        skipped++;
        continue;
      }
      final item = jsonDecode(detail.stdout.toString());
      if (item is! Map) {
        skipped++;
        continue;
      }

      final username = _loginUsername(item)?.trim() ?? '';
      final urls = _loginUrls(item);
      if (username.isEmpty || urls.isEmpty) {
        skipped++;
        continue;
      }

      ({String host, String find, String next})? match;
      for (final target in targets) {
        if (username.toLowerCase() != target.find) continue;
        for (final url in urls) {
          if (_hostMatches(url, target.host)) {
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

      final edited = await _run(op, [
        'item',
        'edit',
        id,
        'username=${match.next}',
      ]);
      if (edited.exitCode != 0) {
        errors.add(_stderr(edited).isEmpty ? id : _stderr(edited));
        skipped++;
        continue;
      }
      updated++;
    }

    if (updated == 0 && errors.isNotEmpty) {
      throw OnePasswordException('edit_failed', errors.first);
    }
    return OnePasswordUpdateResult(
      updated: updated,
      skipped: skipped,
      errors: errors,
    );
  }

  Future<String> _requireOp() async {
    final path = await resolveExecutable();
    if (path == null || path.isEmpty) {
      throw const OnePasswordException('cli_missing');
    }
    return path;
  }

  Future<ProcessResult> _run(String op, List<String> args) {
    return runProcess(
      op,
      args,
      runInShell: false,
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
    );
  }

  static String _stderr(ProcessResult result) =>
      result.stderr.toString().trim();

  static String _listedUsername(Map raw) {
    var username = '${raw['additional_information'] ?? ''}'.trim();
    if (username.contains('\n')) {
      username = username.split(RegExp(r'\r?\n')).first.trim();
    }
    if (username.isEmpty) {
      final title = '${raw['title'] ?? raw['name'] ?? ''}'.trim();
      if (title.contains('@')) username = title;
    }
    return username;
  }

  static String? _loginUsername(Map item) {
    final fields = item['fields'];
    if (fields is List) {
      for (final field in fields) {
        if (field is! Map) continue;
        final id = '${field['id'] ?? ''}'.toLowerCase();
        final purpose = '${field['purpose'] ?? ''}'.toLowerCase();
        final label = '${field['label'] ?? ''}'.toLowerCase();
        if (id == 'username' ||
            purpose == 'username' ||
            label == 'username') {
          final value = field['value'];
          if (value != null) return '$value';
        }
      }
    }
    // Older CLI shapes.
    final login = item['login'];
    if (login is Map && login['username'] != null) {
      return '${login['username']}';
    }
    return null;
  }

  static String? _loginPassword(Map item) {
    final fields = item['fields'];
    if (fields is List) {
      for (final field in fields) {
        if (field is! Map) continue;
        final id = '${field['id'] ?? ''}'.toLowerCase();
        final purpose = '${field['purpose'] ?? ''}'.toLowerCase();
        final label = '${field['label'] ?? ''}'.toLowerCase();
        if (id == 'password' ||
            purpose == 'password' ||
            label == 'password') {
          final value = field['value'];
          if (value != null) return '$value';
        }
      }
    }
    final login = item['login'];
    if (login is Map && login['password'] != null) {
      return '${login['password']}';
    }
    return null;
  }

  static List<String> _loginUrls(Map item) {
    final out = <String>[];
    final urls = item['urls'];
    if (urls is List) {
      for (final entry in urls) {
        if (entry is Map && entry['href'] != null) {
          out.add('${entry['href']}');
        } else if (entry is String) {
          out.add(entry);
        }
      }
    }
    final overview = item['overview'];
    if (overview is Map && overview['url'] != null) {
      out.add('${overview['url']}');
    }
    if (item['url'] != null) out.add('${item['url']}');
    return out;
  }

  static String _normalizeHost(String host) {
    var value = host.trim().toLowerCase();
    if (value.contains('://')) {
      value = Uri.tryParse(value)?.host ?? value;
    }
    if (value.startsWith('www.')) value = value.substring(4);
    return value;
  }

  static bool _hostMatches(String urlOrHost, String targetHost) {
    final host = _normalizeHost(urlOrHost);
    if (host.isEmpty || targetHost.isEmpty) return false;
    return host == targetHost ||
        host.endsWith('.$targetHost') ||
        targetHost.endsWith('.$host');
  }
}

class OnePasswordUpdateResult {
  const OnePasswordUpdateResult({
    required this.updated,
    required this.skipped,
    this.errors = const [],
  });

  final int updated;
  final int skipped;
  final List<String> errors;
}

Future<String?> _findOpExecutable() async {
  if (!Platform.isWindows && !Platform.isMacOS && !Platform.isLinux) {
    return null;
  }
  final which = Platform.isWindows ? 'where' : 'which';
  try {
    final result = await Process.run(
      which,
      Platform.isWindows ? ['op.exe'] : ['op'],
      runInShell: false,
    );
    if (result.exitCode == 0) {
      final line = result.stdout
          .toString()
          .split(RegExp(r'\r?\n'))
          .map((s) => s.trim())
          .firstWhere((s) => s.isNotEmpty, orElse: () => '');
      if (line.isNotEmpty && await File(line).exists()) return line;
    }
  } catch (_) {}

  if (Platform.isWindows) {
    final local = Platform.environment['LOCALAPPDATA'];
    final candidates = <String>[
      if (local != null) ...[
        '$local\\Microsoft\\WinGet\\Links\\op.exe',
        '$local\\1Password CLI\\op.exe',
      ],
      r'C:\Program Files\1Password CLI\op.exe',
    ];
    for (final path in candidates) {
      if (await File(path).exists()) return path;
    }
    if (local != null) {
      final winget = Directory('$local\\Microsoft\\WinGet\\Packages');
      if (await winget.exists()) {
        await for (final entity in winget.list(recursive: true)) {
          if (entity is File &&
              entity.path.toLowerCase().endsWith(r'\op.exe')) {
            return entity.path;
          }
        }
      }
    }
  }
  if (Platform.isMacOS) {
    const macPaths = [
      '/usr/local/bin/op',
      '/opt/homebrew/bin/op',
      '/Applications/1Password.app/Contents/MacOS/op',
    ];
    for (final path in macPaths) {
      if (await File(path).exists()) return path;
    }
  }
  return null;
}
