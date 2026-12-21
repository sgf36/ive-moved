import 'package:ive_moved/mail/inventory.dart';
import 'package:ive_moved/models.dart';

/// High = frequent or recent human mail. Not [PriorityBand] (that is logins).
enum HumanImportance { high, other }

bool _looksAutomated(String email) {
  final local = email.split('@').first;
  return email.contains('noreply') ||
      email.contains('no-reply') ||
      local == 'mailer-daemon' ||
      local == 'postmaster' ||
      local.startsWith('notifications') ||
      local.startsWith('newsletter');
}

/// People who wrote to the old inbox, ranked by how often and how recently.
///
/// Does **not** use [consumerMailDomains]. That filter is login-ranking only:
/// Gmail/Outlook/iCloud senders are the people this list is for.
/// Login hosts are excluded so website mail stays on the accounts path.
List<HumanSender> humanSendersFromCorrespondents(
  Iterable<MailCorrespondent> correspondents, {
  required String oldEmail,
  required String newEmail,
  Iterable<String> loginHosts = const [],
  Iterable<HumanSender> previouslyNotified = const [],
  DateTime? now,
}) {
  final skipHosts = {
    for (final host in loginHosts)
      if (host.trim().isNotEmpty) registrableHost(host),
  };
  final notified = {
    for (final person in previouslyNotified)
      if (person.notified) person.email.trim().toLowerCase(),
  };
  final merged = <String, HumanSender>{};
  for (final row in correspondents) {
    final email = row.email.trim().toLowerCase();
    if (email.isEmpty || !email.contains('@')) continue;
    if (sameAddress(email, oldEmail) || sameAddress(email, newEmail)) {
      continue;
    }
    if (_looksAutomated(email)) continue;
    final host = registrableHost(domainOf(email));
    if (host.isEmpty || skipHosts.contains(host)) continue;
    final next = HumanSender(
      email: email,
      displayName: row.displayName.trim().isEmpty ? email : row.displayName.trim(),
      messageCount: row.messageCount,
      lastSeen: row.lastSeen,
      notified: notified.contains(email),
    );
    final existing = merged[email];
    merged[email] = existing == null ? next : _combine(existing, next);
  }
  final clock = now ?? DateTime.now();
  final list = merged.values.toList()
    ..sort((a, b) {
      // [HumanImportance.high] is index 0 — keep those first.
      final band = humanImportance(a, clock).index
          .compareTo(humanImportance(b, clock).index);
      if (band != 0) return band;
      final count = b.messageCount.compareTo(a.messageCount);
      if (count != 0) return count;
      final aSeen = a.lastSeen;
      final bSeen = b.lastSeen;
      if (aSeen == null && bSeen == null) {
        return a.email.compareTo(b.email);
      }
      if (aSeen == null) return 1;
      if (bSeen == null) return -1;
      return bSeen.compareTo(aSeen);
    });
  return list;
}

HumanSender _combine(HumanSender a, HumanSender b) {
  final last = a.lastSeen == null
      ? b.lastSeen
      : b.lastSeen == null
          ? a.lastSeen
          : a.lastSeen!.isAfter(b.lastSeen!)
              ? a.lastSeen
              : b.lastSeen;
  return HumanSender(
    email: a.email,
    displayName: a.displayName.isNotEmpty ? a.displayName : b.displayName,
    messageCount: a.messageCount + b.messageCount,
    lastSeen: last,
    notified: a.notified || b.notified,
  );
}

HumanImportance humanImportance(HumanSender person, DateTime now) {
  final days = person.lastSeen == null
      ? null
      : now.difference(person.lastSeen!).inDays;
  if (person.messageCount >= 3 ||
      (person.messageCount >= 1 && days != null && days <= 120)) {
    return HumanImportance.high;
  }
  return HumanImportance.other;
}
