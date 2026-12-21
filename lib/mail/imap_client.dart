import 'package:enough_mail/enough_mail.dart';
import 'package:ive_moved/mail/forward_headers.dart';
import 'package:ive_moved/mail/inventory.dart';
import 'package:ive_moved/mail/oauth_flow.dart';
import 'package:ive_moved/mail/providers.dart';
import 'package:ive_moved/mail/verification_mail.dart';
import 'package:ive_moved/work_progress.dart';

const _imapForwardHeaderFields =
    '(ENVELOPE BODY.PEEK[HEADER.FIELDS (FROM TO CC BCC DELIVERED-TO '
    'X-FORWARDED-TO X-FORWARDED-FOR X-ORIGINAL-TO RESENT-TO RESENT-FROM '
    'ENVELOPE-TO X-ENVELOPE-TO APPARENTLY-TO X-APPARENTLY-TO '
    'X-GMAIL-ORIGINAL-TO RECEIVED)])';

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

/// Skip trash, junk, and drafts. Every other selectable folder is in scope.
bool imapFolderShouldScan(Mailbox box) {
  if (box.isNotSelectable || box.isVirtual) return false;
  if (box.isTrash || box.isJunk || box.isDrafts) return false;
  final label = '${box.name} ${box.path}'.toLowerCase();
  const skip = [
    'trash',
    'deleted',
    'junk',
    'spam',
    'drafts',
    '[gmail]/trash',
    '[gmail]/spam',
    '[gmail]/drafts',
  ];
  for (final token in skip) {
    if (label.contains(token)) return false;
  }
  return true;
}

/// Connects with an app password and inventories recent From: addresses
/// across every selectable folder except trash, junk, and drafts.
/// Passwords are never logged (enough_mail scrambles LOGIN; we disable app log).
class ImapMailboxClient {
  ImapMailboxClient({
    this.messageCount = 300,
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
    String? originallyTo,
    String? deliveredTo,
    WorkProgressCallback? onProgress,
  }) async {
    final leaving = originallyTo?.trim() ?? '';
    final arriving = deliveredTo?.trim() ?? '';
    final filterForwarded = leaving.isNotEmpty && arriving.isNotEmpty;
    return _withClient(
      provider: provider,
      email: email,
      appPassword: appPassword,
      imapHost: imapHost,
      run: (client) async {
        final tally = CorrespondentAccumulator();
        final pattern = ForwardHeaderPattern();
        final folders = await _scanFolders(client);
        final perFolder = filterForwarded ? 800 : messageCount;
        final cap = folders.length * perFolder;
        var seen = 0;
        for (final folder in folders) {
          await client.selectMailbox(folder);
          final fetched = await client.fetchRecentMessages(
            messageCount: perFolder,
            criteria:
                filterForwarded ? _imapForwardHeaderFields : '(ENVELOPE)',
          );
          for (final message in fetched.messages) {
            seen += 1;
            onProgress?.call(
              WorkTick(
                phase: filterForwarded
                    ? WorkPhase.readingHeaders
                    : WorkPhase.readingMail,
                mailbox: email,
                done: seen,
                total: cap,
              ),
            );
            final from = message.from;
            if (from == null || from.isEmpty) continue;
            if (filterForwarded) {
              final bag = _bagFromMime(message);
              if (!pattern.matches(
                headers: bag,
                leavingEmail: leaving,
                arrivingEmail: arriving,
              )) {
                continue;
              }
            }
            final when = message.decodeDate();
            for (final mailbox in from) {
              tally.add(
                email: mailbox.email,
                displayName: mailbox.personalName ?? '',
                lastSeen: when,
              );
            }
          }
        }
        return tally.ranked();
      },
    );
  }

  Future<List<RecentMail>> listRecentMail({
    required MailProvider provider,
    required String email,
    required String appPassword,
    String? imapHost,
    int messageCount = 40,
  }) {
    return _withClient(
      provider: provider,
      email: email,
      appPassword: appPassword,
      imapHost: imapHost,
      run: (client) async {
        final rows = <RecentMail>[];
        final folders = await _scanFolders(client);
        for (final folder in folders) {
          await client.selectMailbox(folder);
          final fetched = await client.fetchRecentMessages(
            messageCount: messageCount,
            criteria: '(ENVELOPE)',
          );
          for (final message in fetched.messages) {
            final from = message.from;
            if (from == null || from.isEmpty) continue;
            final mailbox = from.first;
            rows.add(
              RecentMail(
                mailboxEmail: email,
                from: mailbox.email,
                subject: message.decodeSubject() ?? '',
                received: message.decodeDate(),
              ),
            );
          }
        }
        rows.sort((a, b) {
          final left = a.received;
          final right = b.received;
          if (left == null && right == null) return 0;
          if (left == null) return 1;
          if (right == null) return -1;
          return right.compareTo(left);
        });
        if (rows.length <= messageCount) return rows;
        return rows.take(messageCount).toList();
      },
    );
  }

  Future<List<Mailbox>> _scanFolders(ImapClient client) async {
    final listed = await client.listMailboxes(recursive: true);
    final folders = [
      for (final box in listed)
        if (imapFolderShouldScan(box)) box,
    ];
    if (folders.isNotEmpty) return folders;
    return [await client.selectInbox()];
  }

  HeaderBag _bagFromMime(MimeMessage message) {
    final bag = HeaderBag();
    final headers = message.headers;
    if (headers != null) {
      for (final header in headers) {
        bag.add(header.lowerCaseName, header.value);
      }
    }
    void addMailboxes(String name, List<MailAddress>? mailboxes) {
      if (mailboxes == null || bag.values(name).isNotEmpty) return;
      for (final mailbox in mailboxes) {
        final addr = mailbox.email;
        final person = (mailbox.personalName ?? '').trim();
        bag.add(name, person.isEmpty ? addr : '$person <$addr>');
      }
    }

    addMailboxes('from', message.from);
    addMailboxes('to', message.to);
    addMailboxes('cc', message.cc);
    return bag;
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

