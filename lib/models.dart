import 'dart:convert';

import 'package:intl/intl.dart';
import 'package:ive_moved/l10n/app_localizations.dart';

const moveWindowDays = 90;

enum Outcome { unset, changed, bothInboxes, support, impossible }

extension OutcomeText on Outcome {
  /// Wire name stays English in JSON / playbook.
  String get wireName => name;

  String listLabel(AppLocalizations l10n) => switch (this) {
        Outcome.unset => l10n.outcomeUnset,
        Outcome.changed => l10n.outcomeChanged,
        Outcome.bothInboxes => l10n.outcomeBothInboxes,
        Outcome.support => l10n.outcomeSupport,
        Outcome.impossible => l10n.outcomeImpossible,
      };

  String title(AppLocalizations l10n) => switch (this) {
        Outcome.unset => l10n.outcomeUnset,
        Outcome.changed => l10n.outcomeChangedTitle,
        Outcome.bothInboxes => l10n.outcomeBothInboxesTitle,
        Outcome.support => l10n.outcomeSupportTitle,
        Outcome.impossible => l10n.outcomeImpossibleTitle,
      };

  String detail(AppLocalizations l10n) => switch (this) {
        Outcome.unset => '',
        Outcome.changed => l10n.outcomeChangedDetail,
        Outcome.bothInboxes => l10n.outcomeBothInboxesDetail,
        Outcome.support => l10n.outcomeSupportDetail,
        Outcome.impossible => l10n.outcomeImpossibleDetail,
      };
}

Outcome outcomeFromWire(String? raw) {
  for (final outcome in Outcome.values) {
    if (outcome.name == raw) return outcome;
  }
  return Outcome.unset;
}

String formatDay(DateTime day, [String? locale]) {
  return DateFormat.yMMMMd(locale).format(day);
}

DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

bool isEmail(String value) {
  return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value.trim());
}

bool sameAddress(String a, String b) =>
    a.trim().toLowerCase() == b.trim().toLowerCase();

String domainOf(String email) {
  final trimmed = email.trim();
  final at = trimmed.lastIndexOf('@');
  if (at < 0 || at == trimmed.length - 1) return trimmed;
  return trimmed.substring(at + 1);
}

String registrableHost(String host) {
  final labels =
      host.toLowerCase().split('.').where((part) => part.isNotEmpty).toList();
  if (labels.length <= 2) return labels.join('.');
  const multi = {
    'co.uk',
    'org.uk',
    'ac.uk',
    'gov.uk',
    'com.au',
    'co.nz',
    'com.br',
  };
  final tail = labels.sublist(labels.length - 2).join('.');
  if (multi.contains(tail)) return labels.sublist(labels.length - 3).join('.');
  return tail;
}

String? pathProblemCode(String path) {
  final value = path.trim();
  if (value.isEmpty) return null;
  if (!value.startsWith('/')) return 'slash';
  if (value.contains('?') ||
      value.contains('#') ||
      value.contains(' ') ||
      value.contains('@') ||
      value.contains('://')) {
    return 'query';
  }
  return null;
}

/// Localized path problem; prefer [pathProblemCode] + UI.
String? pathProblem(String path, AppLocalizations l10n) {
  return switch (pathProblemCode(path)) {
    'slash' => l10n.pathNeedsSlash,
    'query' => l10n.pathNoQuery,
    _ => null,
  };
}

class AccountItem {
  const AccountItem({
    required this.id,
    required this.name,
    required this.host,
    required this.username,
    this.outcome = Outcome.unset,
    this.path = '',
    this.steps = const [],
    this.savedFingerprint,
    this.lastUsed,
    this.mailHits = 0,
    this.previousUsername,
    this.vaultItemId,
    this.vaultRef,
  });

  final String id;
  final String name;
  final String host;
  final String username;
  final Outcome outcome;
  final String path;
  final List<String> steps;
  final String? savedFingerprint;

  /// From vault CSV when the export includes a last-used / modified column.
  final DateTime? lastUsed;

  /// How often this host appeared in a recent mailbox sample (0 = unknown).
  final int mailHits;

  /// Username before an in-app vault migration (usually the old email).
  final String? previousUsername;

  /// Password-manager item id from the vault export when present (never a password).
  final String? vaultItemId;

  /// Stable I've Moved reference (`im_…`) for correlating rows without secrets.
  final String? vaultRef;

  bool matches(String oldEmail) =>
      sameAddress(username, oldEmail) ||
      (previousUsername != null && sameAddress(previousUsername!, oldEmail));

  String get fingerprint =>
      '$host|${path.trim()}|${steps.join('\u001f')}|${outcome.name}';

  bool get playbookCurrent =>
      savedFingerprint != null && savedFingerprint == fingerprint;

  bool get noteContainsAddress {
    final blob = '${path.trim()} ${steps.join(' ')}';
    return blob.contains('@');
  }

  Map<String, Object> playbookCard() {
    return {
      'host': host,
      'path': path.trim(),
      'steps': steps,
      'result': outcome.wireName,
    };
  }

  AccountItem copyWith({
    Outcome? outcome,
    String? path,
    List<String>? steps,
    String? savedFingerprint,
    bool clearSaved = false,
    DateTime? lastUsed,
    bool clearLastUsed = false,
    int? mailHits,
    String? username,
    String? previousUsername,
    bool clearPreviousUsername = false,
    String? vaultItemId,
    bool clearVaultItemId = false,
    String? vaultRef,
    bool clearVaultRef = false,
  }) {
    return AccountItem(
      id: id,
      name: name,
      host: host,
      username: username ?? this.username,
      outcome: outcome ?? this.outcome,
      path: path ?? this.path,
      steps: steps ?? this.steps,
      savedFingerprint:
          clearSaved ? null : savedFingerprint ?? this.savedFingerprint,
      lastUsed: clearLastUsed ? null : lastUsed ?? this.lastUsed,
      mailHits: mailHits ?? this.mailHits,
      previousUsername: clearPreviousUsername
          ? null
          : previousUsername ?? this.previousUsername,
      vaultItemId:
          clearVaultItemId ? null : vaultItemId ?? this.vaultItemId,
      vaultRef: clearVaultRef ? null : vaultRef ?? this.vaultRef,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'host': host,
        'username': username,
        'outcome': outcome.name,
        'path': path,
        'steps': steps,
        'savedFingerprint': savedFingerprint,
        'lastUsed': lastUsed?.toUtc().toIso8601String(),
        'mailHits': mailHits,
        'previousUsername': previousUsername,
        'vaultItemId': vaultItemId,
        'vaultRef': vaultRef,
      };

  factory AccountItem.fromJson(Map<String, Object?> json) {
    final rawSteps = json['steps'];
    final rawLast = json['lastUsed'];
    DateTime? lastUsed;
    if (rawLast is String && rawLast.isNotEmpty) {
      lastUsed = DateTime.tryParse(rawLast)?.toLocal();
    }
    final rawHits = json['mailHits'];
    return AccountItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      host: json['host'] as String? ?? '',
      username: json['username'] as String? ?? '',
      outcome: outcomeFromWire(json['outcome'] as String?),
      path: json['path'] as String? ?? '',
      steps: rawSteps is List
          ? rawSteps.map((step) => step.toString()).toList()
          : const [],
      savedFingerprint: json['savedFingerprint'] as String?,
      lastUsed: lastUsed,
      mailHits: rawHits is int ? rawHits : int.tryParse('$rawHits') ?? 0,
      previousUsername: json['previousUsername'] as String?,
      vaultItemId: json['vaultItemId'] as String?,
      vaultRef: json['vaultRef'] as String?,
    );
  }
}

/// A person who wrote to the old address — not a website login.
class HumanSender {
  const HumanSender({
    required this.email,
    required this.displayName,
    required this.messageCount,
    this.lastSeen,
    this.notified = false,
  });

  final String email;
  final String displayName;
  final int messageCount;
  final DateTime? lastSeen;
  final bool notified;

  HumanSender copyWith({bool? notified}) {
    return HumanSender(
      email: email,
      displayName: displayName,
      messageCount: messageCount,
      lastSeen: lastSeen,
      notified: notified ?? this.notified,
    );
  }

  Map<String, Object?> toJson() => {
        'email': email,
        'displayName': displayName,
        'messageCount': messageCount,
        'lastSeen': lastSeen?.toUtc().toIso8601String(),
        'notified': notified,
      };

  factory HumanSender.fromJson(Map<String, Object?> json) {
    final rawLast = json['lastSeen'];
    DateTime? lastSeen;
    if (rawLast is String && rawLast.isNotEmpty) {
      lastSeen = DateTime.tryParse(rawLast)?.toLocal();
    }
    final rawCount = json['messageCount'];
    return HumanSender(
      email: (json['email'] as String? ?? '').trim().toLowerCase(),
      displayName: json['displayName'] as String? ?? '',
      messageCount:
          rawCount is int ? rawCount : int.tryParse('$rawCount') ?? 0,
      lastSeen: lastSeen,
      notified: json['notified'] == true,
    );
  }
}

class MigrationRun {
  const MigrationRun({
    required this.id,
    required this.oldEmail,
    required this.newEmail,
    required this.startedOn,
    this.accounts = const [],
    this.people = const [],
  });

  final String id;
  final String oldEmail;
  final String newEmail;
  final DateTime startedOn;
  final List<AccountItem> accounts;

  /// Human senders to notify. Separate from [accounts].
  final List<HumanSender> people;

  DateTime get lastDay =>
      dateOnly(startedOn).add(const Duration(days: moveWindowDays));

  bool isOpenOn(DateTime day) {
    final today = dateOnly(day);
    final start = dateOnly(startedOn);
    return !today.isBefore(start) && !today.isAfter(lastDay);
  }

  int get recordedCount =>
      accounts.where((account) => account.outcome != Outcome.unset).length;

  MigrationRun copyWith({
    List<AccountItem>? accounts,
    List<HumanSender>? people,
  }) {
    return MigrationRun(
      id: id,
      oldEmail: oldEmail,
      newEmail: newEmail,
      startedOn: startedOn,
      accounts: accounts ?? this.accounts,
      people: people ?? this.people,
    );
  }

  MigrationRun replaceAccount(AccountItem account) {
    return copyWith(
      accounts: [
        for (final current in accounts)
          if (current.id == account.id) account else current,
      ],
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'oldEmail': oldEmail,
        'newEmail': newEmail,
        'startedOn': dateOnly(startedOn).toIso8601String(),
        'accounts': accounts.map((account) => account.toJson()).toList(),
        'people': people.map((person) => person.toJson()).toList(),
      };

  factory MigrationRun.fromJson(Map<String, Object?> json) {
    final rawAccounts = json['accounts'];
    final rawPeople = json['people'];
    return MigrationRun(
      id: json['id'] as String? ?? '',
      oldEmail: json['oldEmail'] as String? ?? '',
      newEmail: json['newEmail'] as String? ?? '',
      startedOn: DateTime.parse(json['startedOn'] as String),
      accounts: rawAccounts is List
          ? [
              for (final account in rawAccounts)
                if (account is Map)
                  AccountItem.fromJson(account.cast<String, Object?>()),
            ]
          : const [],
      people: rawPeople is List
          ? [
              for (final person in rawPeople)
                if (person is Map)
                  HumanSender.fromJson(person.cast<String, Object?>()),
            ]
          : const [],
    );
  }
}

String encodeMoves(List<MigrationRun> runs) {
  final encoded = const JsonEncoder.withIndent('  ').convert({
    'version': 1,
    'moves': runs.map((run) => run.toJson()).toList(),
  });
  return '$encoded\n';
}

List<MigrationRun> decodeMoves(String source) {
  final Object? decoded;
  try {
    decoded = jsonDecode(source);
  } on FormatException {
    throw const FormatException('unreadable');
  }
  if (decoded is! Map) throw const FormatException('unreadable');
  if (decoded['version'] != 1) throw const FormatException('unreadable');
  final rawMoves = decoded['moves'];
  if (rawMoves is! List) throw const FormatException('unreadable');
  return [
    for (final move in rawMoves)
      if (move is Map) MigrationRun.fromJson(move.cast<String, Object?>()),
  ];
}
