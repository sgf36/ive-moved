import 'package:ive_moved/mail/mailbox_service.dart';
import 'package:ive_moved/mail/token_store.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/platform/open_url.dart';

/// Closed tools for the in-app agent. Every mutating action needs consent.
enum AgentTool {
  readInventory,
  openChangeEmailPage,
  setAutoReply,
  setForwardRule,
  draftNotice,
  sendNotice,
}

class DraftNotice {
  const DraftNotice({
    required this.to,
    required this.subject,
    required this.body,
  });

  final String to;
  final String subject;
  final String body;
}

class ConsentAgent {
  ConsentAgent({
    required this.mailbox,
    this.openUrl = openExternalUrl,
  });

  final MailboxService mailbox;
  final Future<void> Function(Uri url) openUrl;

  /// Opens one known change-email page. Browser is the OS default — not form-fill.
  Future<void> openChangeEmailPage({
    required String host,
    required String path,
  }) async {
    final safePath = path.trim().isEmpty ? '/' : path.trim();
    if (!safePath.startsWith('/') ||
        safePath.contains('@') ||
        safePath.contains('?')) {
      throw const AgentException('bad_path');
    }
    final uri = Uri.https(host, safePath);
    await openUrl(uri);
  }

  /// Builds an individualized notice. Subject and body come from the UI
  /// (localized). Never include passwords or OTP.
  DraftNotice draftNotice({
    required String recipientEmail,
    required String subject,
    required String body,
  }) {
    return DraftNotice(
      to: recipientEmail.trim(),
      subject: subject.trim(),
      body: body.trim(),
    );
  }

  Future<void> sendNotice({
    required MailProvider provider,
    required String mailboxEmail,
    required DraftNotice draft,
    required bool userApproved,
  }) async {
    if (!userApproved) throw const AgentException('not_approved');
    await mailbox.sendApprovedNotice(
      provider: provider,
      email: mailboxEmail,
      to: draft.to,
      subject: draft.subject,
      bodyText: draft.body,
    );
  }

  Future<void> setAutoReply({
    required MailProvider provider,
    required String mailboxEmail,
    required String newAddress,
    required bool enabled,
    required bool userApproved,
  }) async {
    if (!userApproved) throw const AgentException('not_approved');
    await mailbox.setAutoReply(
      provider: provider,
      email: mailboxEmail,
      newAddress: newAddress,
      enabled: enabled,
    );
  }

  Future<void> setForwardRule({
    required MailProvider provider,
    required String mailboxEmail,
    required String newAddress,
    required bool userApproved,
  }) async {
    if (!userApproved) throw const AgentException('not_approved');
    await mailbox.setForwardRule(
      provider: provider,
      email: mailboxEmail,
      newAddress: newAddress,
    );
  }

  List<AccountItem> readInventory(MigrationRun run) => List.of(run.accounts);
}

class AgentException implements Exception {
  const AgentException(this.code);
  final String code;
  @override
  String toString() => code;
}
