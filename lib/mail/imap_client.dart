import 'package:enough_mail/enough_mail.dart';
import 'package:ive_moved/mail/inventory.dart';
import 'package:ive_moved/mail/oauth_flow.dart';
import 'package:ive_moved/mail/providers.dart';

/// Resolves the IMAP host for a provider session.
String resolveImapHost({
  required MailProvider provider,
  String? imapHost,
}) {
  final override = imapHost?.trim();
  if (override != null && override.isNotEmpty) return override;
  final defaults = defaultImapHost(provider);
  if (defaults != null && defaults.isNotEmpty) return defaults;
  throw ArgumentError('IMAP host required for ${provider.name}');
}

bool usesImap(MailProvider provider) => provider.usesImap;

String imapHostFor(MailProvider provider) =>
    resolveImapHost(provider: provider);

/// Connects with an app password and inventories recent From: addresses.
/// Passwords are never logged (enough_mail scrambles LOGIN; we disable app log).
class ImapMailboxClient {
  ImapMailboxClient({
    this.messageCount = 120,
  });

  final int messageCount;

  Future<void> verifyLogin({
    required MailProvider provider,
    required String email,
    required String appPassword,
    String? imapHost,
  }) async {
    await _withClient(
      provider: provider,
      email: email,
      appPassword: appPassword,
      imapHost: imapHost,
      run: (_) async {},
    );
  }

  Future<List<MailCorrespondent>> listRecentCorrespondents({
    required MailProvider provider,
    required String email,
    required String appPassword,
    String? imapHost,
  }) async {
    return _withClient(
      provider: provider,
      email: email,
      appPassword: appPassword,
      imapHost: imapHost,
      run: (client) async {
        await client.selectInbox();
        final fetched = await client.fetchRecentMessages(
          messageCount: messageCount,
          criteria: '(ENVELOPE)',
        );
        final counts = <String, _Agg>{};
        for (final message in fetched.messages) {
          final from = message.from;
          if (from == null || from.isEmpty) continue;
          final when = message.decodeDate();
          for (final mailbox in from) {
            final address = mailbox.email.trim().toLowerCase();
            if (address.isEmpty || !address.contains('@')) continue;
            if (address.contains('noreply') || address.contains('no-reply')) {
              continue;
            }
            final name = (mailbox.personalName ?? '').trim();
            final existing = counts[address];
            if (existing == null) {
              counts[address] = _Agg(name: name, count: 1, lastSeen: when);
            } else {
              existing.count += 1;
              if (existing.name.isEmpty && name.isNotEmpty) {
                existing.name = name;
              }
              if (when != null &&
                  (existing.lastSeen == null ||
                      when.isAfter(existing.lastSeen!))) {
                existing.lastSeen = when;
              }
            }
          }
        }
        final list = [
          for (final entry in counts.entries)
            MailCorrespondent(
              email: entry.key,
              displayName: entry.value.name,
              messageCount: entry.value.count,
              lastSeen: entry.value.lastSeen,
            ),
        ]..sort((a, b) => b.messageCount.compareTo(a.messageCount));
        return list;
      },
    );
  }

  Future<T> _withClient<T>({
    required MailProvider provider,
    required String email,
    required String appPassword,
    String? imapHost,
    required Future<T> Function(ImapClient client) run,
  }) async {
    final host = resolveImapHost(provider: provider, imapHost: imapHost);
    final client = ImapClient(isLogEnabled: false);
    try {
      await client.connectToServer(host, 993, isSecure: true);
      await client.login(email.trim(), appPassword);
      return await run(client);
    } on ImapException catch (error) {
      throw OAuthException('imap_auth', error.message ?? '$error');
    } catch (error) {
      if (error is OAuthException) rethrow;
      throw OAuthException('imap_failed', '$error');
    } finally {
      try {
        await client.logout();
      } catch (_) {}
      await client.disconnect();
    }
  }
}

class _Agg {
  _Agg({required this.name, required this.count, this.lastSeen});

  String name;
  int count;
  DateTime? lastSeen;
}
