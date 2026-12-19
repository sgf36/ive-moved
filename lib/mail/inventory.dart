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
