import 'package:ive_moved/mail/forward_headers.dart';
import 'package:ive_moved/models.dart';

/// A recent message from a connected inbox. Never persist or log the text.
class RecentMail {
  const RecentMail({
    required this.mailboxEmail,
    required this.from,
    required this.subject,
    this.preview = '',
    this.received,
  });

  final String mailboxEmail;
  final String from;
  final String subject;
  final String preview;
  final DateTime? received;
}

final _verifyWords = RegExp(
  r'verif(?:y|ication)|confirm(?:ation)?|\botp\b|one[-\s]?time|'
  r'security code|magic link|sign[- ]?in|authenticate|passcode|'
  r'confirm your e-?mail|verify your e-?mail|login code|access code',
  caseSensitive: false,
);

final _codeRe = RegExp(r'\b(\d{4,8})\b');
final _httpsRe = RegExp(r'https://[^\s<>"\]]+', caseSensitive: false);

bool mailboxCoversEmail(Iterable<String> connected, String email) {
  for (final item in connected) {
    if (sameEmail(item, email)) return true;
  }
  return false;
}

List<String> mergeMailboxEmails(Iterable<String> first, [Iterable<String> second = const []]) {
  final seen = <String>{};
  final out = <String>[];
  for (final item in [...first, ...second]) {
    final box = item.trim();
    final key = box.toLowerCase();
    if (box.isEmpty || !box.contains('@') || !seen.add(key)) continue;
    out.add(box);
  }
  return out;
}

/// Exact match, or a connected mailbox the user marked as an alias of [email].
bool mailboxCoversTarget(
  Iterable<String> connected,
  String email, {
  String oldEmail = '',
  String newEmail = '',
  Map<String, String> aliases = const {},
}) {
  if (mailboxCoversEmail(connected, email)) return true;
  final wantLeaving = sameEmail(email, oldEmail);
  final wantArriving = sameEmail(email, newEmail);
  if (!wantLeaving && !wantArriving) return false;
  for (final item in connected) {
    final role = aliases[item.trim().toLowerCase()];
    if (wantLeaving && role == 'leaving') return true;
    if (wantArriving && role == 'arriving') return true;
  }
  return false;
}

bool sameMailboxDomain(String a, String b) {
  final left = registrableHost(domainOf(a));
  final right = registrableHost(domainOf(b));
  return left.isNotEmpty && left == right;
}

Iterable<String> unmatchedConnectedMailboxes({
  required Iterable<String> connected,
  required String oldEmail,
  required String newEmail,
}) sync* {
  for (final item in connected) {
    final box = item.trim();
    if (box.isEmpty) continue;
    if (sameEmail(box, oldEmail) || sameEmail(box, newEmail)) continue;
    yield box;
  }
}

/// True when this connected mailbox is the typed leaving/arriving address,
/// or the user has marked it as an alias of one of those.
bool mailboxParticipatesInMove({
  required String mailboxEmail,
  required String oldEmail,
  required String newEmail,
  Map<String, String> aliases = const {},
}) {
  final box = mailboxEmail.trim().toLowerCase();
  if (box.isEmpty) return false;
  if (sameEmail(box, oldEmail) || sameEmail(box, newEmail)) return true;
  final role = aliases[box];
  return role == 'leaving' || role == 'arriving';
}

/// True when a connected mailbox is neither typed address and the user
/// has not yet said whether it is an alias.
bool mailboxAliasPending({
  required Iterable<String> connected,
  required String oldEmail,
  required String newEmail,
  Map<String, String> aliases = const {},
}) {
  for (final box in unmatchedConnectedMailboxes(
    connected: connected,
    oldEmail: oldEmail,
    newEmail: newEmail,
  )) {
    if (!aliases.containsKey(box.trim().toLowerCase())) return true;
  }
  return false;
}

/// Host labels used to match a login to a message (github.com → github).
Set<String> hostMatchTokens(String host, String accountName) {
  final tokens = <String>{};
  void add(String raw) {
    final cleaned = raw
        .trim()
        .toLowerCase()
        .replaceFirst(RegExp(r'^www\.'), '');
    if (cleaned.isEmpty) return;
    tokens.add(cleaned);
    for (final part in cleaned.split(RegExp(r'[^a-z0-9]+'))) {
      if (part.length >= 3 &&
          part != 'com' &&
          part != 'net' &&
          part != 'org' &&
          part != 'the') {
        tokens.add(part);
      }
    }
  }

  add(host);
  add(accountName);
  return tokens;
}

bool fromMatchesHost(String from, String host) {
  final at = from.lastIndexOf('@');
  if (at < 0 || at == from.length - 1) return false;
  final fromHost = from.substring(at + 1).trim().toLowerCase();
  final site = host.trim().toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
  if (fromHost.isEmpty || site.isEmpty) return false;
  if (fromHost == site || fromHost.endsWith('.$site')) return true;
  final siteLabel = site.split('.').first;
  if (siteLabel.length < 3) return false;
  return fromHost.split('.').contains(siteLabel);
}

/// Keep messages that look like a verification for this login.
List<RecentMail> verificationMailsFor({
  required Iterable<RecentMail> messages,
  required String host,
  String accountName = '',
  DateTime? now,
  Duration window = const Duration(days: 3),
}) {
  final tokens = hostMatchTokens(host, accountName);
  if (tokens.isEmpty) return const [];
  final cutoff = (now ?? DateTime.now()).subtract(window);
  final matched = [
    for (final mail in messages)
      if ((mail.received == null || !mail.received!.isBefore(cutoff)) &&
          isVerificationFor(mail, host: host, tokens: tokens))
        mail,
  ];
  matched.sort((a, b) {
    final aVerify =
        _verifyWords.hasMatch('${a.subject} ${a.preview}'.toLowerCase());
    final bVerify =
        _verifyWords.hasMatch('${b.subject} ${b.preview}'.toLowerCase());
    if (aVerify != bVerify) return bVerify ? 1 : -1;
    final aWhen = a.received ?? DateTime.fromMillisecondsSinceEpoch(0);
    final bWhen = b.received ?? DateTime.fromMillisecondsSinceEpoch(0);
    return bWhen.compareTo(aWhen);
  });
  return matched.take(8).toList();
}

bool isVerificationFor(
  RecentMail mail, {
  required String host,
  Set<String>? tokens,
}) {
  final labels = tokens ?? hostMatchTokens(host, '');
  final hay = '${mail.subject} ${mail.from} ${mail.preview}'.toLowerCase();
  var fromLabelHit = fromMatchesHost(mail.from, host);
  if (!fromLabelHit) {
    final at = mail.from.lastIndexOf('@');
    if (at >= 0) {
      final fromHost = mail.from.substring(at + 1).toLowerCase();
      fromLabelHit = labels.any(
        (token) => token.length >= 3 && fromHost.split('.').contains(token),
      );
    }
  }
  final hostInText = labels.any((token) => hay.contains(token));
  if (!fromLabelHit && !hostInText) return false;
  if (fromLabelHit) return true;
  return _verifyWords.hasMatch(hay);
}

String? extractVerifyCode(String text) {
  for (final match in _codeRe.allMatches(text)) {
    final digits = match.group(1)!;
    final value = int.tryParse(digits);
    if (value == null) continue;
    if (digits.length == 4 && value >= 1900 && value <= 2100) continue;
    return digits;
  }
  return null;
}

String? extractFirstHttps(String text) {
  final match = _httpsRe.firstMatch(text);
  return match?.group(0);
}
