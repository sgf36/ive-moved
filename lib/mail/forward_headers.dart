/// On-device detection of mail that landed in the *new* inbox because the
/// *old* address was already forwarding there.
///
/// Parses RFC822-style header names and values only. Callers must not log
/// header text, put it in exceptions, or persist it beyond correspondent
/// aggregates (email, display name, count, last seen).
library;

class HeaderBag {
  HeaderBag();

  final Map<String, List<String>> _values = {};

  void add(String name, String? value) {
    final key = name.trim().toLowerCase();
    final text = (value ?? '').trim();
    if (key.isEmpty || text.isEmpty) return;
    _values.putIfAbsent(key, () => []).add(text);
  }

  List<String> values(String name) =>
      List.unmodifiable(_values[name.trim().toLowerCase()] ?? const []);

  Iterable<String> addresses(String name) sync* {
    for (final value in values(name)) {
      yield* emailsIn(value);
    }
  }

  bool containsAddress(String email) {
    final want = email.trim().toLowerCase();
    if (want.isEmpty) return false;
    for (final values in _values.values) {
      for (final value in values) {
        if (emailsIn(value).contains(want)) return true;
      }
    }
    return false;
  }

  (String email, String name)? fromMailbox() {
    for (final value in values('from')) {
      final parsed = parseFromHeader(value);
      if (parsed != null) return parsed;
    }
    return null;
  }
}

final _emailRe = RegExp(
  r'[A-Z0-9._%+\-]+@[A-Z0-9.\-]+\.[A-Z]{2,}',
  caseSensitive: false,
);

final _fromRe = RegExp(
  r'(?:"?([^"<]*)"?\s*)?<?([^<>\s]+@[^<>\s]+)>?',
);

/// True when [a] and [b] are the same mailbox, ignoring case and surrounding space.
bool sameEmail(String? a, String? b) {
  final left = (a ?? '').trim().toLowerCase();
  final right = (b ?? '').trim().toLowerCase();
  if (left.isEmpty || right.isEmpty) return false;
  return left == right;
}

/// Read the arriving (new) mailbox for originals that were addressed to
/// [leavingEmail] — only when this session *is* that new mailbox.
bool shouldScanForwardedHeaders({
  required String mailboxEmail,
  required String leavingEmail,
  required String arrivingEmail,
  bool alreadyForwards = false,
  Map<String, String> aliases = const {},
}) {
  if (!alreadyForwards) return false;
  final box = mailboxEmail.trim().toLowerCase();
  final leaving = leavingEmail.trim().toLowerCase();
  final arriving = arrivingEmail.trim().toLowerCase();
  if (box.isEmpty || leaving.isEmpty || arriving.isEmpty) return false;
  final role = aliases[box];
  if (box == leaving || role == 'leaving') return false;
  if (box == arriving || role == 'arriving') return true;
  return false;
}

Iterable<String> emailsIn(String? text) sync* {
  if (text == null || text.isEmpty) return;
  for (final match in _emailRe.allMatches(text)) {
    yield match.group(0)!.toLowerCase();
  }
}

(String email, String name)? parseFromHeader(String value) {
  final match = _fromRe.firstMatch(value.trim());
  if (match == null) return null;
  final email = (match.group(2) ?? '').trim().toLowerCase();
  if (email.isEmpty || !email.contains('@')) return null;
  final name = (match.group(1) ?? '').trim();
  return (email, name.isEmpty ? email : name);
}

const _originalRecipientHeaders = {
  'to',
  'cc',
  'bcc',
  'resent-to',
  'resent-cc',
  'x-original-to',
  'x-forwarded-for',
  'envelope-to',
  'x-envelope-to',
  'apparently-to',
  'x-apparently-to',
  'x-gmail-original-to',
  'delivered-to',
  'x-ms-exchange-organization-originalrecipient',
};

/// Whether this message, already in the arriving inbox, was originally sent
/// to [leavingEmail] (auto-forward, alias, or server redirect).
///
/// Manual client forwards (`From` is the user) are skipped. Header names are
/// matched case-insensitively.
bool isForwardedOriginallyToLeaving({
  required HeaderBag headers,
  required String leavingEmail,
  required String arrivingEmail,
}) {
  final leaving = leavingEmail.trim().toLowerCase();
  final arriving = arrivingEmail.trim().toLowerCase();
  if (leaving.isEmpty || arriving.isEmpty || leaving == arriving) return false;

  final from = headers.addresses('from').toSet();
  if (from.contains(leaving) || from.contains(arriving)) return false;

  var leavingAsOriginal = false;
  for (final name in _originalRecipientHeaders) {
    if (headers.addresses(name).contains(leaving)) {
      leavingAsOriginal = true;
      break;
    }
  }
  if (!leavingAsOriginal) {
    final forLeaving = RegExp(
      'for\\s+<?${RegExp.escape(leaving)}>?',
      caseSensitive: false,
    );
    leavingAsOriginal =
        headers.values('received').any((line) => forLeaving.hasMatch(line));
  }
  return leavingAsOriginal;
}

/// Learns which headers carried the leaving address on confirmed forwards,
/// then checks those headers first. A miss still runs the full header check.
class ForwardHeaderPattern {
  final _names = <String>{};

  bool get isEmpty => _names.isEmpty;

  Set<String> get names => Set.unmodifiable(_names);

  void observe({
    required HeaderBag headers,
    required String leavingEmail,
  }) {
    final leaving = leavingEmail.trim().toLowerCase();
    if (leaving.isEmpty) return;
    for (final name in _originalRecipientHeaders) {
      if (headers.addresses(name).contains(leaving)) {
        _names.add(name);
      }
    }
    final forLeaving = RegExp(
      'for\\s+<?${RegExp.escape(leaving)}>?',
      caseSensitive: false,
    );
    if (headers.values('received').any((line) => forLeaving.hasMatch(line))) {
      _names.add('received');
    }
  }

  bool matches({
    required HeaderBag headers,
    required String leavingEmail,
    required String arrivingEmail,
  }) {
    if (_names.isNotEmpty &&
        _learnedMatch(
          headers: headers,
          leavingEmail: leavingEmail,
          arrivingEmail: arrivingEmail,
        )) {
      return true;
    }
    final forwarded = isForwardedOriginallyToLeaving(
      headers: headers,
      leavingEmail: leavingEmail,
      arrivingEmail: arrivingEmail,
    );
    if (forwarded) {
      observe(headers: headers, leavingEmail: leavingEmail);
    }
    return forwarded;
  }

  bool _learnedMatch({
    required HeaderBag headers,
    required String leavingEmail,
    required String arrivingEmail,
  }) {
    final leaving = leavingEmail.trim().toLowerCase();
    final arriving = arrivingEmail.trim().toLowerCase();
    if (leaving.isEmpty || arriving.isEmpty || leaving == arriving) {
      return false;
    }
    final from = headers.addresses('from').toSet();
    if (from.contains(leaving) || from.contains(arriving)) return false;
    for (final name in _names) {
      if (name == 'received') {
        final forLeaving = RegExp(
          'for\\s+<?${RegExp.escape(leaving)}>?',
          caseSensitive: false,
        );
        if (headers.values('received').any((line) => forLeaving.hasMatch(line))) {
          return true;
        }
      } else if (headers.addresses(name).contains(leaving)) {
        return true;
      }
    }
    return false;
  }
}

HeaderBag headerBagFromPairs(Iterable<(String name, String value)> pairs) {
  final bag = HeaderBag();
  for (final pair in pairs) {
    bag.add(pair.$1, pair.$2);
  }
  return bag;
}

HeaderBag headerBagFromMap(Map<String, String> headers) {
  final bag = HeaderBag();
  headers.forEach(bag.add);
  return bag;
}
