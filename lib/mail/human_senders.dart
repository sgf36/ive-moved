import 'package:ive_moved/mail/inventory.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/priority.dart';

/// High = someone they actually correspond with, not a leftover bulk sender.
enum HumanImportance { high, other }

const _extraPersonalInboxes = {
  'hotmail.co.uk',
  'outlook.co.uk',
  'live.co.uk',
  'yahoo.co.uk',
  'btinternet.com',
  'sky.com',
  'virginmedia.com',
  'comcast.net',
  'att.net',
  'sbcglobal.net',
  'verizon.net',
  'web.de',
  'gmx.de',
  't-online.de',
  'orange.fr',
  'wanadoo.fr',
  'free.fr',
  'libero.it',
  'seznam.cz',
  'wp.pl',
  'yandex.ru',
  'mail.ru',
  'qq.com',
  'naver.com',
};

const _roleLocals = {
  'abuse',
  'account',
  'accounts',
  'admin',
  'alert',
  'alerts',
  'administration',
  'alumni',
  'autoresponse',
  'autoresponder',
  'billing',
  'bookings',
  'bot',
  'bounce',
  'bounces',
  'bulletin',
  'care',
  'careers',
  'community',
  'confirm',
  'confirmation',
  'contact',
  'contacts',
  'crew',
  'customer',
  'customercare',
  'customerservice',
  'daemon',
  'deals',
  'delivery',
  'digest',
  'donotreply',
  'editors',
  'editorial',
  'email',
  'emails',
  'event',
  'events',
  'feedback',
  'hello',
  'help',
  'helpdesk',
  'hey',
  'hi',
  'hr',
  'info',
  'invite',
  'invoice',
  'invoices',
  'jobs',
  'legal',
  'list',
  'lists',
  'listserv',
  'mail',
  'mailer',
  'mailing',
  'member',
  'memberservices',
  'mailman',
  'majordomo',
  'marketing',
  'media',
  'members',
  'membership',
  'messages',
  'news',
  'newsletter',
  'newsletters',
  'newsroom',
  'noresponder',
  'noreply',
  'notificacion',
  'notificaciones',
  'notification',
  'notifications',
  'notify',
  'office',
  'offers',
  'order',
  'orders',
  'payment',
  'payments',
  'postmaster',
  'press',
  'privacy',
  'promo',
  'promotions',
  'receipt',
  'receipts',
  'reservations',
  'responder',
  'root',
  'rsvp',
  'sales',
  'security',
  'service',
  'services',
  'shipping',
  'shop',
  'store',
  'support',
  'survey',
  'surveys',
  'system',
  'team',
  'tracking',
  'unsubscribe',
  'update',
  'updates',
  'webmaster',
};

const _bulkHostLabels = {
  'alumni',
  'bounce',
  'bounces',
  'business',
  'campaign',
  'click',
  'cmail',
  'e',
  'em',
  'email',
  'go',
  'info',
  'link',
  'loyalty',
  'mail',
  'marketing',
  'mg',
  'news',
  'newsletter',
  'notificacion',
  'notificaciones',
  'notifications',
  'notify',
  'promo',
  'send',
  'smtp',
  'spark',
  'track',
  'tracking',
  'updates',
  'welcome',
};

/// Substrings that mark a bulk or desk local-part, not a person.
const _bulkLocalBits = {
  'admin',
  'alert',
  'billing',
  'care',
  'club',
  'confirm',
  'customer',
  'digest',
  'direct',
  'exclusive',
  'express',
  'health',
  'info',
  'invoice',
  'mail',
  'member',
  'message',
  'news',
  'notice',
  'notify',
  'offer',
  'office',
  'order',
  'promo',
  'receipt',
  'response',
  'service',
  'shop',
  'store',
  'support',
  'team',
  'travel',
  'update',
  'warehouse',
  'weekly',
};

const _orgNameWords = {
  'affairs',
  'airways',
  'alumni',
  'app',
  'associates',
  'bank',
  'bulletin',
  'capital',
  'care',
  'club',
  'company',
  'corp',
  'corporation',
  'daily',
  'digest',
  'express',
  'fund',
  'funds',
  'gmbh',
  'group',
  'health',
  'holdings',
  'hotel',
  'inc',
  'international',
  'journal',
  'leadership',
  'limited',
  'llc',
  'llp',
  'ltd',
  'magazine',
  'management',
  'member',
  'news',
  'newsletter',
  'notificaciones',
  'notifications',
  'official',
  'partners',
  'plc',
  'relations',
  'services',
  'shop',
  'solutions',
  'store',
  'support',
  'team',
  'technologies',
  'times',
  'weekly',
};

String _localPart(String email) {
  final at = email.indexOf('@');
  if (at <= 0) return email.toLowerCase();
  var local = email.substring(0, at).toLowerCase();
  final plus = local.indexOf('+');
  if (plus >= 0) local = local.substring(0, plus);
  return local;
}

String _compact(String value) => value.replaceAll(RegExp(r'[._-]'), '');

Iterable<String> _tokens(String value) =>
    value.split(RegExp(r'[._-]')).where((part) => part.isNotEmpty);

bool _looksAutomated(String email) {
  final local = _localPart(email);
  final compact = _compact(local);
  if (compact.contains('noreply') ||
      compact.contains('donotreply') ||
      compact.contains('noresponder') ||
      compact.contains('naorespond') ||
      compact.contains('nepasrepond') ||
      local.contains('no-reply') ||
      local.contains('no_reply')) {
    return true;
  }
  if (local == 'mailer-daemon' || compact == 'mailerdaemon') return true;
  for (final token in _tokens(local)) {
    if (token.startsWith('notif') || token == 'responder') return true;
  }
  if (local.startsWith('newsletter') ||
      local.startsWith('notification') ||
      local.startsWith('mailer') ||
      local.startsWith('bounce') ||
      local.startsWith('autoresponse') ||
      compact.startsWith('autoconfirm') ||
      compact.startsWith('autoresponse')) {
    return true;
  }
  return false;
}

bool _isRoleLocal(String local) {
  if (_roleLocals.contains(local) || _roleLocals.contains(_compact(local))) {
    return true;
  }
  for (final token in _tokens(local)) {
    if (_roleLocals.contains(token) || token.startsWith('notif')) return true;
  }
  for (final prefix in [
    'noreply',
    'newsletter',
    'notification',
    'notificacion',
    'mailer',
    'bounce',
    'support',
    'helpdesk',
  ]) {
    if (local.startsWith(prefix) || _compact(local).startsWith(prefix)) {
      return true;
    }
  }
  return false;
}

bool _isBulkSubdomain(String email) {
  final host = domainOf(email).toLowerCase();
  final labels = host.split('.').where((part) => part.isNotEmpty).toList();
  if (labels.length < 3) return false;
  for (final label in labels.take(labels.length - 2)) {
    if (_bulkHostLabels.contains(label) || label.startsWith('notif')) {
      return true;
    }
  }
  return false;
}

bool _isBulkLocal(String local) {
  final compact = _compact(local);
  for (final bit in _bulkLocalBits) {
    if (compact.contains(bit)) return true;
  }
  return false;
}

bool _localIsHostBrand(String email) {
  final local = _compact(_localPart(email));
  final host = registrableHost(domainOf(email));
  if (host.isEmpty || local.isEmpty) return false;
  final brand = host.split('.').first.replaceAll('-', '');
  if (brand.length < 3) return false;
  if (local == brand) return true;
  return brand.length >= 4 && local.contains(brand);
}

bool isPersonalInbox(String email) {
  final host = registrableHost(domainOf(email));
  return consumerMailDomains.contains(host) ||
      _extraPersonalInboxes.contains(host);
}

bool _tokenLooksLikeGivenName(String token) {
  if (token.length < 3 || token.length > 20) return false;
  if (!RegExp(r'^[a-z]+$').hasMatch(token)) return false;
  return !_roleLocals.contains(token);
}

bool _localLooksLikePerson(String local) {
  final parts = local
      .split(RegExp(r'[._-]'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.length < 2) return false;
  final nameToken = RegExp(r"^[a-z]{2,}$");
  if (!parts.every((part) => nameToken.hasMatch(part))) return false;
  return !_roleLocals.contains(parts.first);
}

bool _localLooksLikeGivenName(String local) {
  final parts = local
      .split(RegExp(r'[._-]'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.length != 1) return false;
  final token = parts.single;
  if (token.length < 3 || token.length > 8) return false;
  return _tokenLooksLikeGivenName(token) && !_isBulkLocal(token);
}

String _normalizedDisplayName(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return '';
  if (RegExp(r'\S+@\S+\.\S+').hasMatch(trimmed)) return trimmed;
  return trimmed.replaceAll('@', ' at ');
}

bool _localAppearsInDisplay(String email, String displayName) {
  final token = _localPart(email).split(RegExp(r'[._-]')).first;
  if (token.length < 3) return false;
  final display = _normalizedDisplayName(displayName).toLowerCase();
  if (display.isEmpty) return false;
  return RegExp('\\b${RegExp.escape(token)}\\b').hasMatch(display);
}

bool _displayNameLooksLikePerson(String name) {
  final trimmed = _normalizedDisplayName(name);
  if (trimmed.isEmpty || RegExp(r'\S+@\S+\.\S+').hasMatch(trimmed)) {
    return false;
  }
  final words = trimmed
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .toList();
  if (words.isEmpty || words.length > 5) return false;
  // "Richard at Quo" / "Jane at Acme" is a person at an organisation.
  if (words.length >= 3 && words[1].toLowerCase() == 'at') {
    return _personNameWord(words.first);
  }
  if (words.length < 2) return false;
  for (final word in words) {
    final lower = word.toLowerCase().replaceAll(RegExp(r"[^a-z]"), '');
    if (lower == 'of' ||
        lower == 'the' ||
        lower == 'and' ||
        lower == 'for') {
      return false;
    }
    if (lower.startsWith('notif')) return false;
    if (_orgNameWords.contains(lower)) return false;
  }
  return words.every(_personNameWord);
}

bool _personNameWord(String word) {
  final nameToken = RegExp(r"^[A-Z][a-z]+(?:['’][A-Za-z]+)?$");
  final initial = RegExp(r'^[A-Z]\.$');
  return nameToken.hasMatch(word) || initial.hasMatch(word);
}

/// True when a notice to this address could reasonably change how they write back.
bool isLikelyHumanSender({
  required String email,
  String displayName = '',
}) {
  final address = email.trim().toLowerCase();
  if (address.isEmpty || !address.contains('@')) return false;
  if (_looksAutomated(address)) return false;
  if (_isRoleLocal(_localPart(address))) return false;
  if (_isBulkSubdomain(address)) return false;
  if (_isBulkLocal(_localPart(address))) return false;
  if (_localIsHostBrand(address) && !isPersonalInbox(address)) return false;
  if (isPersonalInbox(address)) return true;
  if (_localLooksLikePerson(_localPart(address))) return true;
  if (_displayNameLooksLikePerson(displayName)) return true;
  if (_localAppearsInDisplay(address, displayName)) return true;
  // A short given-name local can still be a person when the From line is the firm.
  return _localLooksLikeGivenName(_localPart(address));
}

/// People who wrote to the old inbox (or whose mail was forwarded from it),
/// ranked by how often and how recently.
///
/// Does **not** use [consumerMailDomains] to *exclude* anyone. Personal inbox
/// domains are a keep signal. Login hosts stay on the accounts path.
List<HumanSender> humanSendersFromCorrespondents(
  Iterable<MailCorrespondent> correspondents, {
  required String oldEmail,
  required String newEmail,
  Iterable<String> loginHosts = const [],
  Iterable<HumanSender> previouslyNotified = const [],
  DateTime? now,
}) {
  // Login hosts belong on the Logins tab. Do not drop a colleague just
  // because their workplace domain is also in the password manager.
  assert(loginHosts.isEmpty || loginHosts.isNotEmpty);
  final notified = {
    for (final person in previouslyNotified)
      if (person.notified) person.email.trim().toLowerCase(),
  };
  final hiddenPeople = [
    for (final person in previouslyNotified)
      if (person.hidden) person,
  ];
  final hidden = {
    for (final person in hiddenPeople) person.email.trim().toLowerCase(),
  };
  final merged = <String, HumanSender>{};
  for (final row in correspondents) {
    final email = row.email.trim().toLowerCase();
    if (email.isEmpty || !email.contains('@')) continue;
    if (hidden.contains(email)) continue;
    if (sameAddress(email, oldEmail) || sameAddress(email, newEmail)) {
      continue;
    }
    if (!isLikelyHumanSender(email: email, displayName: row.displayName)) {
      continue;
    }
    final host = registrableHost(domainOf(email));
    if (host.isEmpty) continue;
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
  return [...hiddenPeople, ...list];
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
  if (days == null) return HumanImportance.other;
  if (days <= 45) return HumanImportance.high;
  if (person.messageCount >= 3 && days <= 180) return HumanImportance.high;
  return HumanImportance.other;
}
