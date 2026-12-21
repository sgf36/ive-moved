class MailCorrespondent {
  const MailCorrespondent({
    required this.email,
    required this.displayName,
    required this.messageCount,
    this.lastSeen,
  });

  final String email;
  final String displayName;
  final int messageCount;
  final DateTime? lastSeen;
}

/// Counts From: addresses. Never stores header text.
class CorrespondentAccumulator {
  final _counts = <String, int>{};
  final _names = <String, String>{};
  final _lastSeen = <String, DateTime>{};

  void add({
    required String email,
    String displayName = '',
    DateTime? lastSeen,
    int count = 1,
  }) {
    final address = email.trim().toLowerCase();
    if (address.isEmpty || !address.contains('@')) return;
    if (address.contains('noreply') || address.contains('no-reply')) return;
    if (count <= 0) return;
    _counts[address] = (_counts[address] ?? 0) + count;
    final name = displayName.trim();
    if (name.isNotEmpty) {
      _names[address] = name;
    } else {
      _names.putIfAbsent(address, () => address);
    }
    if (lastSeen != null) {
      final existing = _lastSeen[address];
      if (existing == null || lastSeen.isAfter(existing)) {
        _lastSeen[address] = lastSeen;
      }
    }
  }

  List<MailCorrespondent> ranked() {
    final addresses = _counts.keys.toList()
      ..sort((a, b) => _counts[b]!.compareTo(_counts[a]!));
    return [
      for (final address in addresses)
        MailCorrespondent(
          email: address,
          displayName: _names[address] ?? address,
          messageCount: _counts[address] ?? 0,
          lastSeen: _lastSeen[address],
        ),
    ];
  }
}

List<MailCorrespondent> mergeCorrespondents(
  Iterable<MailCorrespondent> rows,
) {
  final tally = CorrespondentAccumulator();
  for (final row in rows) {
    tally.add(
      email: row.email,
      displayName: row.displayName,
      lastSeen: row.lastSeen,
      count: row.messageCount,
    );
  }
  return tally.ranked();
}
