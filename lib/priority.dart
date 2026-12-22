import 'package:ive_moved/mail/inventory.dart';
import 'package:ive_moved/models.dart';

/// How often / how recently a host shows up in recent mailbox traffic.
class HostActivity {
  const HostActivity({
    required this.messageCount,
    this.lastSeen,
  });

  final int messageCount;
  final DateTime? lastSeen;

  HostActivity merge(HostActivity other) {
    final last = lastSeen == null
        ? other.lastSeen
        : other.lastSeen == null
            ? lastSeen
            : lastSeen!.isAfter(other.lastSeen!)
                ? lastSeen
                : other.lastSeen;
    return HostActivity(
      messageCount: messageCount + other.messageCount,
      lastSeen: last,
    );
  }
}

/// Personal inbox domains — mail from these should not boost random logins.
const consumerMailDomains = {
  'gmail.com',
  'googlemail.com',
  'outlook.com',
  'hotmail.com',
  'live.com',
  'msn.com',
  'yahoo.com',
  'ymail.com',
  'icloud.com',
  'me.com',
  'mac.com',
  'aol.com',
  'proton.me',
  'protonmail.com',
  'pm.me',
  'gmx.com',
  'gmx.net',
  'mail.com',
  'zoho.com',
  'fastmail.com',
  'hey.com',
};

/// Migration priority tabs — Essential → Disregard.
enum PriorityBand {
  essential,
  important,
  judgment,
  optional,
  disregard,
}

const priorityBandsInOrder = PriorityBand.values;

/// Collapse correspondents to registrable hosts usable against [AccountItem.host].
Map<String, HostActivity> activityFromCorrespondents(
  Iterable<MailCorrespondent> correspondents,
) {
  final out = <String, HostActivity>{};
  for (final person in correspondents) {
    final domain = registrableHost(domainOf(person.email));
    if (domain.isEmpty || consumerMailDomains.contains(domain)) continue;
    final next = HostActivity(
      messageCount: person.messageCount,
      lastSeen: person.lastSeen,
    );
    final existing = out[domain];
    out[domain] = existing == null ? next : existing.merge(next);
  }
  return out;
}

int mailHitsFor(AccountItem account, Map<String, HostActivity> activity) {
  return activity[registrableHost(account.host)]?.messageCount ??
      account.mailHits;
}

DateTime? mailLastSeenFor(
  AccountItem account,
  Map<String, HostActivity> activity,
) {
  return activity[registrableHost(account.host)]?.lastSeen;
}

int? _daysSince(DateTime? when, DateTime clock) {
  if (when == null) return null;
  return clock.difference(when).inDays;
}

/// Classify a login into a migration tab.
///
/// Without mailbox / last-used signals, most old-address logins land in
/// [PriorityBand.judgment] — that is intentional until ranking runs.
PriorityBand priorityBand(
  AccountItem account,
  String oldEmail, {
  Map<String, HostActivity> activity = const {},
  DateTime? now,
}) {
  final clock = now ?? DateTime.now();
  final hits = mailHitsFor(account, activity);
  final usedDays = _daysSince(account.lastUsed, clock);
  final mailDays = _daysSince(mailLastSeenFor(account, activity), clock);

  if (!account.matches(oldEmail)) {
    // Other vault usernames: only promote if mail clearly cares.
    if (hits >= 5 || (hits >= 2 && (mailDays ?? 999) <= 60)) {
      return PriorityBand.optional;
    }
    return PriorityBand.disregard;
  }

  final veryRecentUse = usedDays != null && usedDays <= 30;
  final recentUse = usedDays != null && usedDays <= 180;
  final midUse = usedDays != null && usedDays <= 730;
  final staleUse = usedDays != null && usedDays > 730;
  final recentMail = hits > 0 && (mailDays == null || mailDays <= 120);

  if (hits >= 3 || (hits >= 1 && veryRecentUse) || (recentMail && hits >= 2)) {
    return PriorityBand.essential;
  }
  if (hits >= 1 || recentUse || (veryRecentUse && hits == 0)) {
    return PriorityBand.important;
  }
  if (staleUse && hits == 0) {
    return PriorityBand.optional;
  }
  if (midUse || usedDays == null) {
    return PriorityBand.judgment;
  }
  return PriorityBand.judgment;
}

Map<PriorityBand, List<AccountItem>> groupByPriority(
  List<AccountItem> accounts,
  String oldEmail, {
  Map<String, HostActivity> activity = const {},
  DateTime? now,
}) {
  final groups = {
    for (final band in priorityBandsInOrder) band: <AccountItem>[],
  };
  for (final account in sortByPriority(
    accounts,
    oldEmail,
    activity: activity,
    now: now,
  )) {
    if (account.hidden) continue;
    groups[priorityBand(account, oldEmail, activity: activity, now: now)]!
        .add(account);
  }
  return groups;
}

/// Higher score = migrate sooner.
int priorityScore(
  AccountItem account,
  String oldEmail, {
  Map<String, HostActivity> activity = const {},
  DateTime? now,
}) {
  final clock = now ?? DateTime.now();
  final band = priorityBand(
    account,
    oldEmail,
    activity: activity,
    now: clock,
  );
  // Band weight dominates; within a band, mail + recency decide order.
  var score = (PriorityBand.disregard.index - band.index) * 100000000;

  if (account.matches(oldEmail)) score += 10000000;
  if (account.outcome == Outcome.unset) score += 1000000;

  final hits = mailHitsFor(account, activity);
  score += hits * 100000;

  final mailSeen = mailLastSeenFor(account, activity);
  if (mailSeen != null) {
    final ageDays = clock.difference(mailSeen).inDays.clamp(0, 3650);
    score += (3650 - ageDays) * 100;
  }

  final used = account.lastUsed;
  if (used != null) {
    final ageDays = clock.difference(used).inDays.clamp(0, 3650);
    score += (3650 - ageDays) * 10;
  }

  return score;
}

List<AccountItem> sortByPriority(
  List<AccountItem> accounts,
  String oldEmail, {
  Map<String, HostActivity> activity = const {},
  DateTime? now,
}) {
  final copy = [...accounts];
  copy.sort((a, b) {
    final score = priorityScore(b, oldEmail, activity: activity, now: now)
        .compareTo(priorityScore(a, oldEmail, activity: activity, now: now));
    if (score != 0) return score;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return copy;
}

Map<String, HostActivity> activityFromMailStamps(
  Map<String, MailHostActivity> stamps,
) {
  return {
    for (final entry in stamps.entries)
      entry.key: HostActivity(
        messageCount: entry.value.messageCount,
        lastSeen: entry.value.lastSeen,
      ),
  };
}

Map<String, MailHostActivity> stampsFromActivity(
  Map<String, HostActivity> activity,
) {
  return {
    for (final entry in activity.entries)
      entry.key: MailHostActivity(
        messageCount: entry.value.messageCount,
        lastSeen: entry.value.lastSeen,
      ),
  };
}

/// Stamp mail hit counts onto accounts (persisted so ranking survives relaunch).
List<AccountItem> applyMailActivity(
  List<AccountItem> accounts,
  Map<String, HostActivity> activity,
) {
  if (activity.isEmpty) {
    return [
      for (final account in accounts)
        account.mailHits == 0 ? account : account.copyWith(mailHits: 0),
    ];
  }
  return [
    for (final account in accounts)
      account.copyWith(
        mailHits: activity[registrableHost(account.host)]?.messageCount ?? 0,
      ),
  ];
}
