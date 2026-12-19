import 'package:csv/csv.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/vault/connector.dart';
import 'package:ive_moved/vault/ref.dart';

class AccountDraft {
  const AccountDraft({
    required this.name,
    required this.host,
    required this.username,
    this.lastUsed,
    this.vaultItemId,
    this.vaultRef,
  });

  final String name;
  final String host;
  final String username;
  final DateTime? lastUsed;

  /// Password-manager item id from the export when present (never a password).
  final String? vaultItemId;

  /// Stable I've Moved reference for correlating rows without secrets.
  final String? vaultRef;
}

class ImportResult {
  const ImportResult({
    required this.accounts,
    required this.skipped,
    this.errorCode,
  });

  final List<AccountDraft> accounts;
  final int skipped;

  /// Stable codes: `empty`, `unreadable`, `no website column`.
  /// Never includes row content (passwords stay out of messages).
  final String? errorCode;

  bool get ok => errorCode == null && accounts.isNotEmpty;
}

/// Turns live vault inventory (no passwords) into the same drafts CSV import uses.
ImportResult draftsFromVaultLogins(Iterable<VaultLogin> logins) {
  final accounts = <AccountDraft>[];
  final seen = <String>{};
  var skipped = 0;
  for (final login in logins) {
    final host = hostFromCell(login.host) ??
        (login.host.contains('.') ? registrableHost(login.host) : null);
    final username = login.username.trim();
    if (host == null || host.isEmpty || username.isEmpty) {
      skipped++;
      continue;
    }
    final key = '$host|${username.toLowerCase()}';
    if (!seen.add(key)) {
      skipped++;
      continue;
    }
    final title = login.title.trim();
    accounts.add(
      AccountDraft(
        name: title.isEmpty ? host : title,
        host: host,
        username: username,
        lastUsed: login.lastUsed,
        vaultItemId: login.id,
        vaultRef: computeVaultRef(host: host, username: username),
      ),
    );
  }
  if (accounts.isEmpty) {
    return ImportResult(
      accounts: const [],
      skipped: skipped,
      errorCode: 'empty',
    );
  }
  return ImportResult(accounts: accounts, skipped: skipped);
}

/// Parses CSV exports from common password managers and browser vaults.
///
/// Recognized (by header names, any order / letter case):
/// Bitwarden, 1Password, Dashlane (`credentials.csv`), Apple Passwords /
/// Safari, Chrome / Edge / Brave, Firefox, LastPass, KeePassXC, NordPass,
/// Proton Pass, Keeper, Zoho Vault, RoboForm, Enpass, and a generic
/// `url`/`website` + `username` layout.
///
/// Passwords, TOTP, notes, and custom fields are read only to skip columns —
/// they are never stored on the draft.
ImportResult parseVaultCsv(String source) {
  var text = source;
  if (text.startsWith('\uFEFF')) text = text.substring(1);
  text = text.trim();
  if (text.isEmpty) {
    return const ImportResult(
      accounts: [],
      skipped: 0,
      errorCode: 'empty',
    );
  }

  List<List<dynamic>> rows;
  try {
    rows = Csv(dynamicTyping: false).decode(text);
  } catch (_) {
    return const ImportResult(
      accounts: [],
      skipped: 0,
      errorCode: 'unreadable',
    );
  }
  if (rows.isEmpty) {
    return const ImportResult(
      accounts: [],
      skipped: 0,
      errorCode: 'unreadable',
    );
  }
  var header = _header(rows.first);
  if (_urlIndex(header) < 0 && text.contains(';')) {
    try {
      rows = Csv(fieldDelimiter: ';', autoDetect: false, dynamicTyping: false)
          .decode(text);
    } catch (_) {
      return const ImportResult(
        accounts: [],
        skipped: 0,
        errorCode: 'unreadable',
      );
    }
    if (rows.isNotEmpty) header = _header(rows.first);
  }

  // Dashlane ZIP also contains payments/ids/notes CSVs — reject those early.
  if (_isDashlaneNonCredential(header)) {
    return const ImportResult(
      accounts: [],
      skipped: 0,
      errorCode: 'empty',
    );
  }

  final urlIndex = _urlIndex(header);
  if (urlIndex < 0) {
    return const ImportResult(
      accounts: [],
      skipped: 0,
      errorCode: 'no website column',
    );
  }

  final nameIndex = _firstIndex(header, const [
    'name',
    'title',
    'login_name',
    'item name',
    'item_name',
    'account',
    'account name',
    'account_name',
  ]);
  final userIndex = _firstIndex(header, const [
    'login_username',
    'username',
    'user name',
    'user_name',
    'user',
    'email',
    'login',
    'login name',
  ]);
  final typeIndex = _firstIndex(header, const ['type', 'item type', 'item_type']);
  final lastUsedIndex = _firstIndex(header, const [
    'time last used',
    'timelastused',
    'last used',
    'last_used',
    'last used date',
    'last activity',
    'modified',
    'modification date',
    'date modified',
    'updated',
    'updated at',
    'password changed',
    'time password changed',
  ]);
  final idIndex = _vaultIdIndex(header);
  final accounts = <AccountDraft>[];
  final seen = <String>{};
  var skipped = 0;

  for (final row in rows.skip(1)) {
    final cells = row.map(_cell).toList();
    if (cells.every((cell) => cell.isEmpty)) continue;

    final type = _at(cells, typeIndex).toLowerCase();
    if (_shouldSkipType(type)) {
      skipped++;
      continue;
    }

    final rawUrl = _at(cells, urlIndex);
    if (_isSecureNoteUrl(rawUrl)) {
      skipped++;
      continue;
    }

    final host = hostFromCell(rawUrl);
    if (host == null) {
      skipped++;
      continue;
    }
    final username = _at(cells, userIndex);
    final named = _at(cells, nameIndex);
    final key = '$host|${username.toLowerCase()}';
    if (!seen.add(key)) continue;
    final rawId = _at(cells, idIndex).trim();
    final vaultItemId = rawId.isEmpty ? null : rawId;
    accounts.add(
      AccountDraft(
        name: named.isEmpty ? host : named,
        host: host,
        username: username,
        lastUsed: parseVaultTimestamp(_at(cells, lastUsedIndex)),
        vaultItemId: vaultItemId,
        vaultRef: computeVaultRef(host: host, username: username),
      ),
    );
  }

  if (accounts.isEmpty) {
    return ImportResult(
      accounts: const [],
      skipped: skipped,
      errorCode: 'empty',
    );
  }
  return ImportResult(accounts: accounts, skipped: skipped);
}

/// Firefox epoch ms, ISO-8601, or common locale dates from vault exports.
DateTime? parseVaultTimestamp(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return null;
  final asInt = int.tryParse(value);
  if (asInt != null) {
    // Firefox uses epoch milliseconds; reject tiny numbers.
    if (asInt > 100000000000) {
      return DateTime.fromMillisecondsSinceEpoch(asInt, isUtc: true).toLocal();
    }
    if (asInt > 1000000000) {
      return DateTime.fromMillisecondsSinceEpoch(asInt * 1000, isUtc: true)
          .toLocal();
    }
  }
  return DateTime.tryParse(value)?.toLocal();
}

String? hostFromCell(String raw) {
  var value = raw.trim();
  if (value.isEmpty) return null;
  // Bitwarden can store several URIs comma-separated.
  if (value.contains(',') &&
      (value.contains('http') || value.contains('://'))) {
    value = value.split(',').first.trim();
  }
  if (!value.contains('://')) value = 'https://$value';
  final uri = Uri.tryParse(value);
  if (uri == null || uri.host.isEmpty) return null;
  var host = uri.host.toLowerCase();
  if (host.startsWith('www.')) host = host.substring(4);
  if (host.isEmpty || !host.contains('.')) return null;
  return registrableHost(host);
}

bool _shouldSkipType(String type) {
  if (type.isEmpty) return false;
  if (type == 'login' || type == 'password' || type == 'website') return false;
  return _skippedTypes.contains(type) ||
      type.contains('note') ||
      type.contains('card') ||
      type.contains('identity') ||
      type.contains('payment') ||
      type == 'alias';
}

bool _isSecureNoteUrl(String url) {
  final lower = url.trim().toLowerCase();
  return lower == 'http://sn' || lower == 'https://sn';
}

/// Dashlane ZIP files include several CSVs; only `credentials.csv` has logins.
bool _isDashlaneNonCredential(List<String> header) {
  final set = header.toSet();
  if (set.contains('routing number')) return true; // payments.csv
  if (set.contains('place of issue')) return true; // ids.csv
  if (set.contains('first name') && set.contains('item name')) return true;
  // securenotes.csv: title + note (+ category), no url
  if (_urlIndex(header) < 0 &&
      set.contains('title') &&
      set.contains('note') &&
      !set.contains('password')) {
    return true;
  }
  return false;
}

const _skippedTypes = {
  'note',
  'card',
  'identity',
  'securenote',
  'secure note',
  'secure_note',
  'bank',
  'credit card',
  'credit_card',
  'payment',
};

List<String> _header(List<dynamic> row) =>
    row.map((cell) => _normalizeHeader(_cell(cell))).toList();

String _normalizeHeader(String value) {
  return value
      .toLowerCase()
      .replaceAll('_', ' ')
      .replaceAll('-', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

int _urlIndex(List<String> header) {
  return _firstIndex(
    header,
    const [
      'login uri',
      'login url',
      'website address',
      'web site',
      'website',
      'web address',
      'url',
      'uri',
      'site',
      'hostname',
      'host',
      'address',
    ],
  );
}

/// Password-manager item ids / I've Moved refs — never password columns.
int _vaultIdIndex(List<String> header) {
  return _firstIndex(
    header,
    const [
      'ive moved ref',
      'ive_moved_ref',
      'record uid',
      'record_uid',
      'item id',
      'item_id',
      'login uuid',
      'login_uuid',
      'guid',
      'uuid',
      'id',
    ],
  );
}

int _firstIndex(List<String> header, List<String> names) {
  final normalizedNames = names.map(_normalizeHeader).toList();
  for (final name in normalizedNames) {
    final index = header.indexOf(name);
    if (index >= 0) return index;
  }
  return -1;
}

String _at(List<String> cells, int index) {
  if (index < 0 || index >= cells.length) return '';
  return cells[index];
}

String _cell(Object? value) => value?.toString().trim() ?? '';

/// Result of rewriting usernames in a full password-manager export.
class VaultRewriteResult {
  const VaultRewriteResult({
    required this.csv,
    required this.updated,
    required this.loginRows,
    this.errorCode,
  });

  /// Full CSV including passwords. Never persist this in app state — write and discard.
  final String csv;
  final int updated;
  final int loginRows;
  final String? errorCode;

  bool get ok => errorCode == null && csv.isNotEmpty;
}

/// Rewrites username/email cells for moved logins inside a full vault export.
///
/// Passwords and every other column are left untouched. Matching is by vault
/// item id / I've Moved ref when present, otherwise website host + the pre-move
/// username. Every login row gets an `ive_moved_ref` stamped for later
/// correlation. The returned [csv] must not be stored in I've Moved — only
/// written to a user-chosen file for import.
VaultRewriteResult rewriteVaultExportUsernames({
  required String source,
  required Iterable<
          ({
            String host,
            String findUsername,
            String newUsername,
            String? vaultItemId,
            String? vaultRef,
          })>
      updates,
  String fieldDelimiter = ',',
}) {
  final targets = [
    for (final update in updates)
      if (update.findUsername.trim().isNotEmpty &&
          update.newUsername.trim().isNotEmpty)
        (
          host: registrableHost(update.host.trim().toLowerCase()),
          find: update.findUsername.trim(),
          next: update.newUsername.trim(),
          vaultItemId: update.vaultItemId?.trim(),
          vaultRef: update.vaultRef?.trim(),
        ),
  ].where((t) => t.host.isNotEmpty).toList();
  if (targets.isEmpty) {
    return const VaultRewriteResult(
      csv: '',
      updated: 0,
      loginRows: 0,
      errorCode: 'no_updates',
    );
  }

  var text = source;
  if (text.startsWith('\uFEFF')) text = text.substring(1);
  text = text.trim();
  if (text.isEmpty) {
    return const VaultRewriteResult(
      csv: '',
      updated: 0,
      loginRows: 0,
      errorCode: 'empty',
    );
  }

  var delimiter = fieldDelimiter;
  List<List<dynamic>> rows;
  try {
    rows = Csv(dynamicTyping: false).decode(text);
  } catch (_) {
    return const VaultRewriteResult(
      csv: '',
      updated: 0,
      loginRows: 0,
      errorCode: 'unreadable',
    );
  }
  if (rows.isEmpty) {
    return const VaultRewriteResult(
      csv: '',
      updated: 0,
      loginRows: 0,
      errorCode: 'unreadable',
    );
  }
  var header = _header(rows.first);
  if (_urlIndex(header) < 0 && text.contains(';')) {
    try {
      rows = Csv(fieldDelimiter: ';', autoDetect: false, dynamicTyping: false)
          .decode(text);
      delimiter = ';';
    } catch (_) {
      return const VaultRewriteResult(
        csv: '',
        updated: 0,
        loginRows: 0,
        errorCode: 'unreadable',
      );
    }
    if (rows.isEmpty) {
      return const VaultRewriteResult(
        csv: '',
        updated: 0,
        loginRows: 0,
        errorCode: 'unreadable',
      );
    }
    header = _header(rows.first);
  }

  final urlIndex = _urlIndex(header);
  final userIndex = _firstIndex(header, const [
    'login_username',
    'username',
    'user name',
    'user_name',
    'user',
    'email',
    'login',
    'login name',
  ]);
  if (urlIndex < 0) {
    return const VaultRewriteResult(
      csv: '',
      updated: 0,
      loginRows: 0,
      errorCode: 'no website column',
    );
  }
  if (userIndex < 0) {
    return const VaultRewriteResult(
      csv: '',
      updated: 0,
      loginRows: 0,
      errorCode: 'no_username_column',
    );
  }

  // Detect a password column so we refuse "checklist-only" files by mistake.
  final passwordIndex = _firstIndex(header, const [
    'login password',
    'password',
    'pass',
    'passwd',
    'login_password',
  ]);
  if (passwordIndex < 0) {
    return const VaultRewriteResult(
      csv: '',
      updated: 0,
      loginRows: 0,
      errorCode: 'no_password_column',
    );
  }

  var idIndex = _vaultIdIndex(header);
  var refIndex = _firstIndex(header, const ['ive moved ref', 'ive_moved_ref']);
  final headerCells = [for (final cell in rows.first) cell?.toString() ?? ''];
  final addedRefColumn = refIndex < 0;
  if (addedRefColumn) {
    headerCells.add('ive_moved_ref');
    refIndex = headerCells.length - 1;
    // Keep idIndex pointing at an existing id column when present.
    if (idIndex < 0) idIndex = refIndex;
  }

  var updated = 0;
  var loginRows = 0;
  final out = <List<dynamic>>[headerCells];
  for (final row in rows.skip(1)) {
    final cells = [for (final cell in row) cell?.toString() ?? ''];
    while (cells.length < headerCells.length) {
      cells.add('');
    }
    final host = hostFromCell(cells[urlIndex]);
    final username = cells[userIndex].trim();
    if (host != null && username.isNotEmpty) {
      loginRows++;
      final hostKey = registrableHost(host);
      final rowId = idIndex >= 0 ? cells[idIndex].trim() : '';
      final rowRef = refIndex >= 0 ? cells[refIndex].trim() : '';
      final computedRef = computeVaultRef(host: host, username: username);

      ({
        String host,
        String find,
        String next,
        String? vaultItemId,
        String? vaultRef,
      })? match;
      for (final target in targets) {
        final idHit = target.vaultItemId != null &&
            target.vaultItemId!.isNotEmpty &&
            (rowId == target.vaultItemId || rowRef == target.vaultItemId);
        final refHit = target.vaultRef != null &&
            target.vaultRef!.isNotEmpty &&
            (rowRef == target.vaultRef || rowId == target.vaultRef);
        final hostHit =
            hostKey == target.host && sameAddress(username, target.find);
        if (idHit || refHit || hostHit) {
          match = target;
          break;
        }
      }

      // Always stamp a stable non-secret ref for later correlation.
      if (refIndex >= 0) {
        final preferred = match?.vaultRef?.trim();
        cells[refIndex] = (preferred != null && preferred.isNotEmpty)
            ? preferred
            : (rowRef.isNotEmpty ? rowRef : computedRef);
      }

      if (match != null) {
        cells[userIndex] = match.next;
        updated++;
      }
    }
    out.add(cells);
  }

  if (updated == 0) {
    return VaultRewriteResult(
      csv: '',
      updated: 0,
      loginRows: loginRows,
      errorCode: 'none_matched',
    );
  }

  final encoded = Csv(
    fieldDelimiter: delimiter,
    autoDetect: false,
    dynamicTyping: false,
  ).encode(out);
  return VaultRewriteResult(
    csv: encoded,
    updated: updated,
    loginRows: loginRows,
  );
}
