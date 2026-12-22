import 'dart:convert';

import 'package:intl/intl.dart';
import 'package:ive_moved/l10n/app_localizations.dart';

const moveWindowDays = 90;

enum Outcome { unset, changed, bothInboxes, support, impossible }

/// How a login email is changed — website settings vs emailing the provider.
enum ChangeChannel { unknown, web, email, impossible }

ChangeChannel changeChannelFromWire(String? raw) {
  for (final value in ChangeChannel.values) {
    if (value.name == raw) return value;
  }
  return ChangeChannel.unknown;
}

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

/// Local date and time, for when a background job last finished.
String formatDayTime(DateTime when, [String? locale]) {
  final local = when.toLocal();
  return '${DateFormat.yMMMMd(locale).format(local)}, ${DateFormat.jm(locale).format(local)}';
}

bool _sameMailbox(String? a, String? b) {
  final left = (a ?? '').trim().toLowerCase();
  final right = (b ?? '').trim().toLowerCase();
  return left.isNotEmpty && left == right;
}

/// True when [email] is the leaving address or a confirmed leaving alias.
bool isLeavingSendEmail({
  required String email,
  required String oldEmail,
  Map<String, String> aliases = const {},
}) {
  final box = email.trim().toLowerCase();
  if (box.isEmpty) return false;
  if (_sameMailbox(box, oldEmail)) return true;
  return aliases[box] == 'leaving';
}

/// Pick the mailbox that should send a migration notice.
///
/// Provider requests and change-of-address mail should come from the leaving
/// address whenever that mailbox can send. A remembered From is used only
/// when no leaving-side mailbox is available.
String? preferredSendEmail({
  required Iterable<String> choices,
  required String oldEmail,
  Map<String, String> aliases = const {},
  String? remembered,
}) {
  final list = <String>[
    for (final choice in choices)
      if (choice.trim().contains('@')) choice.trim().toLowerCase(),
  ];
  if (list.isEmpty) return null;
  final leaving = [
    for (final choice in list)
      if (isLeavingSendEmail(
        email: choice,
        oldEmail: oldEmail,
        aliases: aliases,
      ))
        choice,
  ];
  final old = oldEmail.trim().toLowerCase();
  if (leaving.contains(old)) return old;
  if (leaving.length == 1) return leaving.single;
  if (leaving.isNotEmpty) return leaving.first;
  final rememberedBox = (remembered ?? '').trim().toLowerCase();
  if (rememberedBox.isNotEmpty && list.contains(rememberedBox)) {
    return rememberedBox;
  }
  if (list.length == 1) return list.single;
  return null;
}

/// A Reply-To address safe to put on a draft or outbound message.
String? safeReplyToAddress(String? email) {
  final box = (email ?? '').trim();
  if (box.isEmpty || !box.contains('@')) return null;
  if (box.contains('\n') || box.contains('\r') || box.contains(' ')) {
    return null;
  }
  return box;
}

/// Fill `{host}`, `{old}`, `{new}`, and `{username}` in a provider draft.
String fillProviderDraftTemplate(
  String template, {
  required String host,
  required String oldEmail,
  required String newEmail,
  required String username,
}) {
  return template
      .replaceAll('{host}', host)
      .replaceAll('{old}', oldEmail)
      .replaceAll('{new}', newEmail)
      .replaceAll('{username}', username);
}

Map<String, DateTime> jobTimesFromJson(Object? raw) {
  if (raw is! Map) return const {};
  final out = <String, DateTime>{};
  for (final entry in raw.entries) {
    final key = '${entry.key}'.trim();
    final parsed = DateTime.tryParse('${entry.value}');
    if (key.isEmpty || parsed == null) continue;
    out[key] = parsed.toLocal();
  }
  return out;
}

Map<String, String> jobTimesToJson(Map<String, DateTime> times) => {
  for (final entry in times.entries)
    if (entry.key.trim().isNotEmpty)
      entry.key.trim(): entry.value.toUtc().toIso8601String(),
};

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
  final labels = host
      .toLowerCase()
      .split('.')
      .where((part) => part.isNotEmpty)
      .toList();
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

/// True when [raw] is a page URL (scheme or dotted host), not a lone path.
bool looksLikePageUrl(String raw) {
  final value = raw.trim();
  if (value.isEmpty || value.startsWith('/')) return false;
  if (value.contains('://')) return true;
  final slash = value.indexOf('/');
  final hostPart = slash < 0 ? value : value.substring(0, slash);
  return hostPart.contains('.');
}

Uri? tryParsePageUri(String raw) {
  final value = raw.trim();
  if (!looksLikePageUrl(value)) return null;
  final withScheme = value.contains('://') ? value : 'https://$value';
  final uri = Uri.tryParse(withScheme);
  if (uri == null) return null;
  if (uri.scheme != 'http' && uri.scheme != 'https') return null;
  if (uri.host.trim().isEmpty) return null;
  return uri;
}

bool playbookHostsAlign(String left, String right) {
  final a = registrableHost(left.trim().toLowerCase());
  final b = registrableHost(right.trim().toLowerCase());
  return a.isNotEmpty && a == b;
}

/// Path stored on a playbook card. Same-site page URLs become `/account`.
String playbookPathOf(String raw, {String host = ''}) {
  final value = raw.trim();
  if (value.isEmpty) return '';
  if (value.startsWith('/')) return value;
  final uri = tryParsePageUri(value);
  if (uri == null) return value;
  if (host.isNotEmpty && !playbookHostsAlign(uri.host, host)) return value;
  final path = uri.path.trim().isEmpty ? '/' : uri.path.trim();
  return path.startsWith('/') ? path : '/$path';
}

bool _pathHasDisallowedBits(String path) {
  return path.contains('?') ||
      path.contains('#') ||
      path.contains(' ') ||
      path.contains('@') ||
      path.contains('://');
}

String? pathProblemCode(String path, {String host = ''}) {
  final value = path.trim();
  if (value.isEmpty) return null;
  if (value.startsWith('/')) {
    return _pathHasDisallowedBits(value) ? 'query' : null;
  }
  final uri = tryParsePageUri(value);
  if (uri != null) {
    if (host.isNotEmpty && !playbookHostsAlign(uri.host, host)) {
      return 'offsite';
    }
    final extracted = playbookPathOf(value, host: host);
    if (!extracted.startsWith('/') || _pathHasDisallowedBits(extracted)) {
      return 'query';
    }
    return null;
  }
  return 'slash';
}

/// Localized path problem; prefer [pathProblemCode] + UI.
String? pathProblem(String path, AppLocalizations l10n, {String host = ''}) {
  return switch (pathProblemCode(path, host: host)) {
    'slash' => l10n.pathNeedsSlash,
    'query' => l10n.pathNoQuery,
    'offsite' => l10n.pathOffSite,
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
    this.changeChannel = ChangeChannel.unknown,
    this.supportEmail = '',
    this.providerNotified = false,
    this.changeChannelSource = '',
    this.hidden = false,
    this.vaultAlreadyUpdated = false,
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

  /// Whether this login is changed on the website or by emailing the provider.
  final ChangeChannel changeChannel;

  /// Provider support / helpdesk address. Never a password. May be empty.
  final String supportEmail;

  /// True after a provider-support request for this login was sent.
  final bool providerNotified;

  /// `catalog`, `playbook`, `research`, or `user`.
  final String changeChannelSource;

  /// Dropped from this move. Kept so a later vault or mail pass does not
  /// put the same login back.
  final bool hidden;

  /// The vault username is already the new address — do not rewrite it.
  final bool vaultAlreadyUpdated;

  bool matches(String oldEmail) =>
      sameAddress(username, oldEmail) ||
      (previousUsername != null && sameAddress(previousUsername!, oldEmail));

  String get fingerprint =>
      '$host|${playbookPathOf(path, host: host)}|${steps.join('\u001f')}|${outcome.name}';

  bool get playbookCurrent =>
      savedFingerprint != null && savedFingerprint == fingerprint;

  bool get noteContainsAddress {
    final blob = '${path.trim()} ${steps.join(' ')}';
    return blob.contains('@');
  }

  Map<String, Object> playbookCard() {
    return {
      'host': host,
      'path': playbookPathOf(path, host: host),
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
    ChangeChannel? changeChannel,
    String? supportEmail,
    bool? providerNotified,
    String? changeChannelSource,
    bool? hidden,
    bool? vaultAlreadyUpdated,
  }) {
    return AccountItem(
      id: id,
      name: name,
      host: host,
      username: username ?? this.username,
      outcome: outcome ?? this.outcome,
      path: path ?? this.path,
      steps: steps ?? this.steps,
      savedFingerprint: clearSaved
          ? null
          : savedFingerprint ?? this.savedFingerprint,
      lastUsed: clearLastUsed ? null : lastUsed ?? this.lastUsed,
      mailHits: mailHits ?? this.mailHits,
      previousUsername: clearPreviousUsername
          ? null
          : previousUsername ?? this.previousUsername,
      vaultItemId: clearVaultItemId ? null : vaultItemId ?? this.vaultItemId,
      vaultRef: clearVaultRef ? null : vaultRef ?? this.vaultRef,
      changeChannel: changeChannel ?? this.changeChannel,
      supportEmail: supportEmail ?? this.supportEmail,
      providerNotified: providerNotified ?? this.providerNotified,
      changeChannelSource: changeChannelSource ?? this.changeChannelSource,
      hidden: hidden ?? this.hidden,
      vaultAlreadyUpdated: vaultAlreadyUpdated ?? this.vaultAlreadyUpdated,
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
    if (changeChannel != ChangeChannel.unknown)
      'changeChannel': changeChannel.name,
    if (supportEmail.trim().isNotEmpty)
      'supportEmail': supportEmail.trim().toLowerCase(),
    if (providerNotified) 'providerNotified': true,
    if (changeChannelSource.trim().isNotEmpty)
      'changeChannelSource': changeChannelSource.trim(),
    if (hidden) 'hidden': true,
    if (vaultAlreadyUpdated) 'vaultAlreadyUpdated': true,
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
      changeChannel: changeChannelFromWire(json['changeChannel'] as String?),
      supportEmail: (json['supportEmail'] as String? ?? '')
          .trim()
          .toLowerCase(),
      providerNotified: json['providerNotified'] == true,
      changeChannelSource: json['changeChannelSource'] as String? ?? '',
      hidden: json['hidden'] == true,
      vaultAlreadyUpdated: json['vaultAlreadyUpdated'] == true,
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
    this.hidden = false,
  });

  final String email;
  final String displayName;
  final int messageCount;
  final DateTime? lastSeen;
  final bool notified;

  /// Dropped from Tell people. Kept so a later mail pass does not put them back.
  final bool hidden;

  HumanSender copyWith({bool? notified, bool? hidden}) {
    return HumanSender(
      email: email,
      displayName: displayName,
      messageCount: messageCount,
      lastSeen: lastSeen,
      notified: notified ?? this.notified,
      hidden: hidden ?? this.hidden,
    );
  }

  Map<String, Object?> toJson() => {
    'email': email,
    'displayName': displayName,
    'messageCount': messageCount,
    'lastSeen': lastSeen?.toUtc().toIso8601String(),
    'notified': notified,
    if (hidden) 'hidden': true,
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
      messageCount: rawCount is int ? rawCount : int.tryParse('$rawCount') ?? 0,
      lastSeen: lastSeen,
      notified: json['notified'] == true,
      hidden: json['hidden'] == true,
    );
  }
}

/// Host-level mail activity kept so ranking can run after vault import.
///
/// No message bodies, headers, or sender addresses.
class MailHostActivity {
  const MailHostActivity({required this.messageCount, this.lastSeen});

  final int messageCount;
  final DateTime? lastSeen;

  Map<String, Object?> toJson() => {
    'messageCount': messageCount,
    if (lastSeen != null) 'lastSeen': lastSeen!.toUtc().toIso8601String(),
  };

  factory MailHostActivity.fromJson(Map<String, Object?> json) {
    final rawHits = json['messageCount'];
    final rawSeen = json['lastSeen'] as String?;
    return MailHostActivity(
      messageCount: rawHits is int ? rawHits : int.tryParse('$rawHits') ?? 0,
      lastSeen: rawSeen == null || rawSeen.isEmpty
          ? null
          : DateTime.tryParse(rawSeen)?.toLocal(),
    );
  }
}

Map<String, MailHostActivity> mailActivityFromJson(Object? raw) {
  if (raw is! Map) return const {};
  final out = <String, MailHostActivity>{};
  for (final entry in raw.entries) {
    final host = '${entry.key}'.trim().toLowerCase();
    if (host.isEmpty || entry.value is! Map) continue;
    out[host] = MailHostActivity.fromJson(
      (entry.value as Map).cast<String, Object?>(),
    );
  }
  return out;
}

class MigrationRun {
  const MigrationRun({
    required this.id,
    required this.oldEmail,
    required this.newEmail,
    required this.startedOn,
    this.accounts = const [],
    this.people = const [],
    this.sendFromEmail,
    this.peopleSourceEmails = const [],
    this.alreadyForwards,
    this.mailRead = false,
    this.mailboxAliases = const {},
    this.outlookEmails = const [],
    this.mailActivity = const {},
    this.jobCompletedAt = const {},
    this.providerDraftSubject,
    this.providerDraftBody,
  });

  final String id;
  final String oldEmail;
  final String newEmail;
  final DateTime startedOn;
  final List<AccountItem> accounts;

  /// Human senders to notify. Separate from [accounts].
  final List<HumanSender> people;

  /// Last mailbox the user picked for Outlook inventory / notices.
  final String? sendFromEmail;

  /// Mailboxes the current people list was read from.
  final List<String> peopleSourceEmails;

  /// Whether the old inbox already forwards to [newEmail].
  ///
  /// `null` means not answered yet. Header mining of the new mailbox runs
  /// only when this is `true`.
  final bool? alreadyForwards;

  /// True after Setup has read connected mailboxes (or Outlook) once.
  ///
  /// Logins ranking and Tell people are filled from that pass. Those tabs
  /// do not read the mailbox again.
  final bool mailRead;

  /// Connected mailbox → `leaving`, `arriving`, or `none`.
  ///
  /// Used when the signed-in address is not the typed old or new address
  /// (aliases). Unanswered mailboxes are omitted.
  final Map<String, String> mailboxAliases;

  /// Classic Outlook Desktop (COM) inboxes used for this move.
  ///
  /// These are not OAuth sessions. They still count as covering leaving /
  /// arriving when the SMTP matches, or after an alias answer.
  final List<String> outlookEmails;

  /// Registrable host → recent-mail counts from the Setup mail pass.
  ///
  /// Kept so vault import after Read mail can still rank logins. Hosts only.
  final Map<String, MailHostActivity> mailActivity;

  /// When a Setup / Logins / Tell people background job last finished.
  ///
  /// Keys are job ids such as `mailRead`. Values are local times.
  final Map<String, DateTime> jobCompletedAt;

  /// Subject line the user chose for provider-request drafts.
  ///
  /// Placeholders: `{host}`, `{old}`, `{new}`, `{username}`.
  final String? providerDraftSubject;

  /// Message body the user chose for provider-request drafts.
  final String? providerDraftBody;

  DateTime get lastDay =>
      dateOnly(startedOn).add(const Duration(days: moveWindowDays));

  bool isOpenOn(DateTime day) {
    final today = dateOnly(day);
    final start = dateOnly(startedOn);
    return !today.isBefore(start) && !today.isAfter(lastDay);
  }

  List<AccountItem> get visibleAccounts => [
    for (final account in accounts)
      if (!account.hidden) account,
  ];

  List<HumanSender> get visiblePeople => [
    for (final person in people)
      if (!person.hidden) person,
  ];

  int get recordedCount => visibleAccounts
      .where((account) => account.outcome != Outcome.unset)
      .length;

  MigrationRun copyWith({
    List<AccountItem>? accounts,
    List<HumanSender>? people,
    String? sendFromEmail,
    List<String>? peopleSourceEmails,
    bool? alreadyForwards,
    bool? mailRead,
    Map<String, String>? mailboxAliases,
    List<String>? outlookEmails,
    Map<String, MailHostActivity>? mailActivity,
    Map<String, DateTime>? jobCompletedAt,
    String? providerDraftSubject,
    String? providerDraftBody,
  }) {
    return MigrationRun(
      id: id,
      oldEmail: oldEmail,
      newEmail: newEmail,
      startedOn: startedOn,
      accounts: accounts ?? this.accounts,
      people: people ?? this.people,
      sendFromEmail: sendFromEmail ?? this.sendFromEmail,
      peopleSourceEmails: peopleSourceEmails ?? this.peopleSourceEmails,
      alreadyForwards: alreadyForwards ?? this.alreadyForwards,
      mailRead: mailRead ?? this.mailRead,
      mailboxAliases: mailboxAliases ?? this.mailboxAliases,
      outlookEmails: outlookEmails ?? this.outlookEmails,
      mailActivity: mailActivity ?? this.mailActivity,
      jobCompletedAt: jobCompletedAt ?? this.jobCompletedAt,
      providerDraftSubject: providerDraftSubject ?? this.providerDraftSubject,
      providerDraftBody: providerDraftBody ?? this.providerDraftBody,
    );
  }

  MigrationRun markJobDone(String job, DateTime when) {
    return copyWith(jobCompletedAt: {...jobCompletedAt, job: when});
  }

  MigrationRun replaceAccount(AccountItem account) {
    return copyWith(
      accounts: [
        for (final current in accounts)
          if (current.id == account.id) account else current,
      ],
    );
  }

  /// Same move (id, addresses, window) with Setup / Logins / Tell people empty.
  MigrationRun restartSetup() {
    return MigrationRun(
      id: id,
      oldEmail: oldEmail,
      newEmail: newEmail,
      startedOn: startedOn,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'oldEmail': oldEmail,
    'newEmail': newEmail,
    'startedOn': dateOnly(startedOn).toIso8601String(),
    'accounts': accounts.map((account) => account.toJson()).toList(),
    'people': people.map((person) => person.toJson()).toList(),
    if (sendFromEmail != null && sendFromEmail!.trim().isNotEmpty)
      'sendFromEmail': sendFromEmail!.trim().toLowerCase(),
    if (peopleSourceEmails.isNotEmpty)
      'peopleSourceEmails': [
        for (final email in peopleSourceEmails)
          if (email.trim().isNotEmpty) email.trim().toLowerCase(),
      ],
    if (alreadyForwards != null) 'alreadyForwards': alreadyForwards,
    if (mailRead) 'mailRead': true,
    if (mailboxAliases.isNotEmpty)
      'mailboxAliases': {
        for (final entry in mailboxAliases.entries)
          if (entry.key.trim().isNotEmpty &&
              (entry.value == 'leaving' ||
                  entry.value == 'arriving' ||
                  entry.value == 'none'))
            entry.key.trim().toLowerCase(): entry.value,
      },
    if (outlookEmails.isNotEmpty)
      'outlookEmails': [
        for (final email in outlookEmails)
          if (email.trim().isNotEmpty) email.trim().toLowerCase(),
      ],
    if (mailActivity.isNotEmpty)
      'mailActivity': {
        for (final entry in mailActivity.entries)
          if (entry.key.trim().isNotEmpty)
            entry.key.trim().toLowerCase(): entry.value.toJson(),
      },
    if (jobCompletedAt.isNotEmpty)
      'jobCompletedAt': jobTimesToJson(jobCompletedAt),
    if (providerDraftSubject != null && providerDraftSubject!.trim().isNotEmpty)
      'providerDraftSubject': providerDraftSubject!.trim(),
    if (providerDraftBody != null && providerDraftBody!.trim().isNotEmpty)
      'providerDraftBody': providerDraftBody!.trim(),
  };

  factory MigrationRun.fromJson(Map<String, Object?> json) {
    final rawAccounts = json['accounts'];
    final rawPeople = json['people'];
    final rawSendFrom = (json['sendFromEmail'] as String?)?.trim();
    final rawSources = json['peopleSourceEmails'];
    final rawOutlook = json['outlookEmails'];
    return MigrationRun(
      id: json['id'] as String? ?? '',
      oldEmail: json['oldEmail'] as String? ?? '',
      newEmail: json['newEmail'] as String? ?? '',
      startedOn: DateTime.parse(json['startedOn'] as String),
      sendFromEmail: rawSendFrom == null || rawSendFrom.isEmpty
          ? null
          : rawSendFrom.toLowerCase(),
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
      peopleSourceEmails: rawSources is List
          ? [
              for (final email in rawSources)
                if ('$email'.trim().isNotEmpty) '$email'.trim().toLowerCase(),
            ]
          : const [],
      alreadyForwards: json['alreadyForwards'] is bool
          ? json['alreadyForwards'] as bool
          : null,
      mailRead: json['mailRead'] == true,
      mailboxAliases: mailboxAliasesFromJson(json['mailboxAliases']),
      outlookEmails: rawOutlook is List
          ? [
              for (final email in rawOutlook)
                if ('$email'.trim().isNotEmpty) '$email'.trim().toLowerCase(),
            ]
          : const [],
      mailActivity: mailActivityFromJson(json['mailActivity']),
      jobCompletedAt: jobTimesFromJson(json['jobCompletedAt']),
      providerDraftSubject: (json['providerDraftSubject'] as String?)?.trim(),
      providerDraftBody: (json['providerDraftBody'] as String?)?.trim(),
    );
  }
}

const mailboxAliasRoles = {'leaving', 'arriving', 'none'};

Map<String, String> mailboxAliasesFromJson(Object? raw) {
  if (raw is! Map) return const {};
  final out = <String, String>{};
  for (final entry in raw.entries) {
    final key = '${entry.key}'.trim().toLowerCase();
    final value = '${entry.value}'.trim().toLowerCase();
    if (key.isEmpty || !mailboxAliasRoles.contains(value)) continue;
    out[key] = value;
  }
  return out;
}

String encodeMoves(List<MigrationRun> runs) {
  final encoded = const JsonEncoder.withIndent(
    '  ',
  ).convert({'version': 1, 'moves': runs.map((run) => run.toJson()).toList()});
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
