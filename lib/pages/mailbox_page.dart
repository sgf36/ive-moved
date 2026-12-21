import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/mail/outlook_desktop.dart';
import 'package:ive_moved/mail/providers.dart';
import 'package:ive_moved/mail/verification_mail.dart';
import 'package:ive_moved/platform/open_url.dart';
import 'package:ive_moved/theme.dart';
import 'package:ive_moved/walkthrough.dart';
import 'package:ive_moved/widgets.dart';
import 'package:ive_moved/work_progress.dart';

class MailboxPage extends StatelessWidget {
  const MailboxPage({
    super.key,
    required this.oauthConfigured,
    required this.connectedAccounts,
    required this.onConnectOauth,
    required this.onConnectImap,
    required this.onDisconnect,
    required this.onBack,
    this.onImportOutlookDesktop,
    this.onSetAutoReply,
    this.onSetForwardRule,
    this.leavingEmail,
    this.newAddress,
    this.suggestedProvider,
    this.busy = false,
    this.workProgress,
    this.errorCode,
    this.actionNote,
    this.alreadyForwards,
    this.onAlreadyForwardsChanged,
    this.mailboxAliases = const {},
    this.onSetMailboxAlias,
    this.extraCoveredEmails = const [],
    this.hasAccounts = false,
    this.mailRead = false,
    this.appJobTimes = const {},
    this.mailReadAt,
  });

  final bool Function(MailProvider provider) oauthConfigured;
  final List<({MailProvider provider, String email})> connectedAccounts;
  final Future<void> Function(MailProvider provider) onConnectOauth;
  final Future<void> Function({
    required MailProvider provider,
    required String email,
    required String appPassword,
    String? imapHost,
  }) onConnectImap;
  final Future<void> Function({
    required MailProvider provider,
    required String email,
  }) onDisconnect;
  final VoidCallback onBack;
  final Future<void> Function()? onImportOutlookDesktop;
  final Future<void> Function({
    required MailProvider provider,
    required String email,
    required bool enabled,
  })? onSetAutoReply;
  final Future<void> Function({
    required MailProvider provider,
    required String email,
  })? onSetForwardRule;
  final String? leavingEmail;
  final String? newAddress;
  final MailProvider? suggestedProvider;
  final bool busy;
  final WorkTick? workProgress;
  final String? errorCode;
  final String? actionNote;
  final bool? alreadyForwards;
  final ValueChanged<bool>? onAlreadyForwardsChanged;
  final Map<String, String> mailboxAliases;
  final void Function(String connectedEmail, String role)? onSetMailboxAlias;
  final List<String> extraCoveredEmails;
  final bool hasAccounts;
  final bool mailRead;
  final Map<String, DateTime> appJobTimes;
  final DateTime? mailReadAt;

  List<String> _emailsFor(MailProvider provider) => [
        for (final account in connectedAccounts)
          if (account.provider == provider) account.email,
      ];

  List<String> get _connectedEmails => mergeMailboxEmails(
        [for (final account in connectedAccounts) account.email],
        extraCoveredEmails,
      );

  bool _covers(String email) => mailboxCoversTarget(
        _connectedEmails,
        email,
        oldEmail: leavingEmail ?? '',
        newEmail: newAddress ?? '',
        aliases: mailboxAliases,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return WorkspaceWithGuide(
      guide: WalkthroughPanel(
        title: l10n.howSetupWorks,
        compact: true,
        steps: buildSetupWalkthrough(
          l10n: l10n,
          hasAccounts: hasAccounts,
          bothInboxesConnected: leavingEmail != null &&
              newAddress != null &&
              _covers(leavingEmail!) &&
              _covers(newAddress!),
          mailRead: mailRead,
        ),
      ),
      workspace: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          QuietButton(label: l10n.backToSetup, onPressed: onBack),
          const SizedBox(height: 18),
          Text(l10n.connectMailbox, style: Imoved.title),
          const SizedBox(height: 12),
          Text(l10n.connectMailboxBody, style: Imoved.quiet),
          const SizedBox(height: 16),
          Text(l10n.setupConnectBothBody, style: Imoved.label),
          if (leavingEmail != null && leavingEmail!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            _MailboxTargetRow(
              label: l10n.setupOldInbox(leavingEmail!.trim()),
              connected: _covers(leavingEmail!),
            ),
          ],
          if (newAddress != null && newAddress!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            _MailboxTargetRow(
              label: l10n.setupNewInbox(newAddress!.trim()),
              connected: _covers(newAddress!),
            ),
          ],
          const SizedBox(height: 16),
          Text(l10n.oauthPreferredNote, style: Imoved.label),
          const SizedBox(height: 8),
          Text(l10n.multipleMailboxesNote, style: Imoved.label),
          if (onSetMailboxAlias != null &&
              leavingEmail != null &&
              newAddress != null)
            for (final box in unmatchedConnectedMailboxes(
              connected: _connectedEmails,
              oldEmail: leavingEmail!,
              newEmail: newAddress!,
            )) ...[
              const SizedBox(height: 16),
              MailboxAliasAsk(
                connectedEmail: box,
                oldEmail: leavingEmail!,
                newEmail: newAddress!,
                value: mailboxAliases[box.trim().toLowerCase()],
                onChanged: (role) => onSetMailboxAlias!(box, role),
              ),
            ],
          if (onAlreadyForwardsChanged != null) ...[
            const SizedBox(height: 16),
            AlreadyForwardsAsk(
              value: alreadyForwards,
              onChanged: onAlreadyForwardsChanged!,
              hideWhenAnswered: true,
            ),
          ],
          if (alreadyForwards == true) ...[
            const SizedBox(height: 8),
            Text(l10n.forwardedMailWorking, style: Imoved.quiet),
          ] else if (alreadyForwards == false) ...[
            const SizedBox(height: 8),
            Text(l10n.forwardedMailOff, style: Imoved.quiet),
          ],
          const SizedBox(height: 8),
          Text(l10n.enterpriseOauthNote, style: Imoved.quiet),
          if (suggestedProvider != null) ...[
            const SizedBox(height: 12),
            Text(
              l10n.suggestedProvider(
                l10n.providerTitle(suggestedProvider!),
              ),
              style: Imoved.quiet,
            ),
          ],
          if (errorCode == 'admin_consent') ...[
            const SizedBox(height: 20),
            _AdminConsentCard(
              title: l10n.adminConsentTitle,
              body: l10n.adminConsentBody,
              justification: l10n.adminConsentJustification,
              copyLabel: l10n.copyJustification,
              copiedLabel: l10n.justificationCopied,
              csvLabel: l10n.useCsvInstead,
              onUseCsv: onBack,
            ),
          ],
          const SizedBox(height: 28),
          Text(
            l10n.signInWithOauth,
            key: const Key('mailbox-oauth'),
            style: Imoved.label,
          ),
          const SizedBox(height: 12),
          for (final spec in oauthProviders) ...[
            _OauthCard(
              title: l10n.providerTitle(spec.id),
              configured: oauthConfigured(spec.id),
              emails: _emailsFor(spec.id),
              busy: busy,
              workProgress: workProgress,
              lastCompleted: appJobTimes['connectingMailbox:${spec.id.name}'],
              providerName: spec.id.name,
              notConfigured: l10n.oauthNotConfigured,
              connectLabel: l10n.connect,
              addAnotherLabel: l10n.addAnotherMailbox,
              disconnectLabel: l10n.disconnect,
              highlighted: suggestedProvider == spec.id ||
                  (errorCode == 'admin_consent' &&
                      spec.id == MailProvider.microsoft),
              onConnect: () => onConnectOauth(spec.id),
              onDisconnect: (email) => onDisconnect(
                provider: spec.id,
                email: email,
              ),
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 16),
          Text(
            l10n.imapProvidersTitle,
            key: const Key('mailbox-imap'),
            style: Imoved.label,
          ),
          const SizedBox(height: 8),
          Text(l10n.imapAppPasswordHelp, style: Imoved.quiet),
          const SizedBox(height: 12),
          for (final spec in imapProviders) ...[
            _ImapCard(
              title: l10n.providerTitle(spec.id),
              helpUrl: spec.helpUrl,
              emails: _emailsFor(spec.id),
              busy: busy,
              workProgress: workProgress,
              lastCompleted: appJobTimes['connectingMailbox:${spec.id.name}'],
              providerName: spec.id.name,
              requireHost: spec.id == MailProvider.other,
              defaultHost: spec.imapHost,
              connectLabel: l10n.connect,
              addAnotherLabel: l10n.addAnotherMailbox,
              disconnectLabel: l10n.disconnect,
              emailLabel: l10n.oldAddress,
              passwordLabel: l10n.appPassword,
              hostLabel: l10n.imapHost,
              openHelpLabel: l10n.openAppPasswordHelp,
              highlighted: suggestedProvider == spec.id,
              onConnect: (email, password, host) => onConnectImap(
                provider: spec.id,
                email: email,
                appPassword: password,
                imapHost: host,
              ),
              onDisconnect: (email) => onDisconnect(
                provider: spec.id,
                email: email,
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (outlookDesktopSupported() && onImportOutlookDesktop != null) ...[
            const SizedBox(height: 28),
            Text(
              l10n.importFromOutlookDesktop,
              key: const Key('mailbox-outlook'),
              style: Imoved.label,
            ),
            const SizedBox(height: 8),
            Text(l10n.outlookDesktopHelp, style: Imoved.quiet),
            const SizedBox(height: 12),
            SurfacePanel(
              padding: const EdgeInsetsDirectional.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CardWorkProgress(
                    progress: workProgress,
                    phases: const {WorkPhase.readingOutlook},
                  ),
                  LastCompletedLine(when: mailReadAt, busy: busy),
                  OutlinedButton(
                    key: const Key('import-outlook-desktop'),
                    onPressed: busy ? null : () => onImportOutlookDesktop!(),
                    child: Text(l10n.importFromOutlookDesktop),
                  ),
                ],
              ),
            ),
            if (extraCoveredEmails.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (final email in extraCoveredEmails)
                Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: 4),
                  child: Text(
                    l10n.outlookDesktopConnected(email),
                    key: Key('outlook-desktop-connected-$email'),
                    style: Imoved.label.copyWith(color: Imoved.recorded),
                  ),
                ),
            ],
          ],
          if (connectedAccounts.any((account) => !account.provider.usesImap) &&
              (onSetAutoReply != null || onSetForwardRule != null)) ...[
            const SizedBox(height: 28),
            Text(l10n.mailboxActionsTitle, style: Imoved.label),
            if (onSetAutoReply != null) ...[
              const SizedBox(height: 8),
              Text(l10n.autoReplyBody, style: Imoved.quiet),
              const SizedBox(height: 12),
              for (final account in connectedAccounts)
                if (!account.provider.usesImap) ...[
                  _AutoReplyCard(
                    email: account.email,
                    busy: busy,
                    workProgress: workProgress,
                    lastCompleted:
                        appJobTimes['mailboxAction:${account.email.trim().toLowerCase()}'],
                    enableLabel: l10n.autoReplyEnable,
                    disableLabel: l10n.autoReplyDisable,
                    confirmTitle: l10n.autoReplyConfirmTitle,
                    confirmEnable: l10n.autoReplyConfirmEnable(
                      account.email,
                      newAddress ?? '',
                    ),
                    confirmDisable: l10n.autoReplyConfirmDisable(account.email),
                    confirmLabel: l10n.autoReplyConfirm,
                    cancelLabel: l10n.autoReplyCancel,
                    onEnable: () => onSetAutoReply!(
                      provider: account.provider,
                      email: account.email,
                      enabled: true,
                    ),
                    onDisable: () => onSetAutoReply!(
                      provider: account.provider,
                      email: account.email,
                      enabled: false,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
            ],
            if (onSetForwardRule != null &&
                connectedAccounts.any(
                  (account) => account.provider == MailProvider.microsoft,
                )) ...[
              const SizedBox(height: 16),
              Text(l10n.forwardMailTitle, style: Imoved.label),
              const SizedBox(height: 8),
              Text(l10n.forwardMailBody, style: Imoved.quiet),
              const SizedBox(height: 12),
              for (final account in connectedAccounts)
                if (account.provider == MailProvider.microsoft) ...[
                  _ForwardCard(
                    email: account.email,
                    busy: busy,
                    workProgress: workProgress,
                    lastCompleted:
                        appJobTimes['mailboxAction:${account.email.trim().toLowerCase()}'],
                    enableLabel: l10n.forwardMailEnable,
                    confirmTitle: l10n.forwardMailConfirmTitle,
                    confirmBody: l10n.forwardMailConfirm(
                      account.email,
                      newAddress ?? '',
                    ),
                    confirmLabel: l10n.autoReplyConfirm,
                    cancelLabel: l10n.autoReplyCancel,
                    onEnable: () => onSetForwardRule!(
                      provider: account.provider,
                      email: account.email,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
            ],
            if (actionNote != null) ...[
              const SizedBox(height: 8),
              Text(actionNote!, style: Imoved.label),
            ],
          ],
          if (errorCode != null && errorCode != 'admin_consent') ...[
            const SizedBox(height: 8),
            Text(
              errorCode!.startsWith('outlook_') || errorCode == 'not_windows'
                  ? l10n.outlookDesktopError(errorCode!)
                  : l10n.mailboxError(errorCode!),
              style: Imoved.quiet.copyWith(color: Imoved.warn),
            ),
          ],
        ],
      ),
    );
  }
}

class _AutoReplyCard extends StatelessWidget {
  const _AutoReplyCard({
    required this.email,
    required this.busy,
    this.workProgress,
    this.lastCompleted,
    required this.enableLabel,
    required this.disableLabel,
    required this.confirmTitle,
    required this.confirmEnable,
    required this.confirmDisable,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.onEnable,
    required this.onDisable,
  });

  final String email;
  final bool busy;
  final WorkTick? workProgress;
  final DateTime? lastCompleted;
  final String enableLabel;
  final String disableLabel;
  final String confirmTitle;
  final String confirmEnable;
  final String confirmDisable;
  final String confirmLabel;
  final String cancelLabel;
  final Future<void> Function() onEnable;
  final Future<void> Function() onDisable;

  Future<void> _confirm(
    BuildContext context, {
    required String body,
    required Future<void> Function() action,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(confirmTitle),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(cancelLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    if (ok == true) await action();
  }

  @override
  Widget build(BuildContext context) {
    return SurfacePanel(
      padding: const EdgeInsetsDirectional.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(email, style: Imoved.body),
          const SizedBox(height: 10),
          CardWorkProgress(
            progress: workProgress,
            phases: const {WorkPhase.mailboxAction},
            mailbox: email,
          ),
          LastCompletedLine(when: lastCompleted, busy: busy),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: busy
                      ? null
                      : () => _confirm(
                            context,
                            body: confirmEnable,
                            action: onEnable,
                          ),
                  child: Text(enableLabel),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => _confirm(
                            context,
                            body: confirmDisable,
                            action: onDisable,
                          ),
                  child: Text(disableLabel),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ForwardCard extends StatelessWidget {
  const _ForwardCard({
    required this.email,
    required this.busy,
    this.workProgress,
    this.lastCompleted,
    required this.enableLabel,
    required this.confirmTitle,
    required this.confirmBody,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.onEnable,
  });

  final String email;
  final bool busy;
  final WorkTick? workProgress;
  final DateTime? lastCompleted;
  final String enableLabel;
  final String confirmTitle;
  final String confirmBody;
  final String confirmLabel;
  final String cancelLabel;
  final Future<void> Function() onEnable;

  @override
  Widget build(BuildContext context) {
    return SurfacePanel(
      padding: const EdgeInsetsDirectional.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(email, style: Imoved.body),
          const SizedBox(height: 10),
          CardWorkProgress(
            progress: workProgress,
            phases: const {WorkPhase.mailboxAction},
            mailbox: email,
          ),
          LastCompletedLine(when: lastCompleted, busy: busy),
          FilledButton(
            onPressed: busy
                ? null
                : () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: Text(confirmTitle),
                        content: Text(confirmBody),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(false),
                            child: Text(cancelLabel),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.of(context).pop(true),
                            child: Text(confirmLabel),
                          ),
                        ],
                      ),
                    );
                    if (ok == true) await onEnable();
                  },
            child: Text(enableLabel),
          ),
        ],
      ),
    );
  }
}

class _AdminConsentCard extends StatefulWidget {
  const _AdminConsentCard({
    required this.title,
    required this.body,
    required this.justification,
    required this.copyLabel,
    required this.copiedLabel,
    required this.csvLabel,
    required this.onUseCsv,
  });

  final String title;
  final String body;
  final String justification;
  final String copyLabel;
  final String copiedLabel;
  final String csvLabel;
  final VoidCallback onUseCsv;

  @override
  State<_AdminConsentCard> createState() => _AdminConsentCardState();
}

class _AdminConsentCardState extends State<_AdminConsentCard> {
  var _copied = false;

  @override
  Widget build(BuildContext context) {
    return SurfacePanel(
      padding: const EdgeInsetsDirectional.all(20),
      accent: Imoved.warn.withValues(alpha: 0.55),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.title,
            style: Imoved.body.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Imoved.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(widget.body, style: Imoved.quiet),
          const SizedBox(height: 12),
          SelectableText(widget.justification, style: Imoved.body),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: widget.justification),
              );
              if (!mounted) return;
              setState(() => _copied = true);
            },
            child: Text(_copied ? widget.copiedLabel : widget.copyLabel),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: widget.onUseCsv,
            child: Text(widget.csvLabel),
          ),
        ],
      ),
    );
  }
}

class _OauthCard extends StatelessWidget {
  const _OauthCard({
    required this.title,
    required this.configured,
    required this.emails,
    required this.busy,
    required this.providerName,
    this.workProgress,
    this.lastCompleted,
    required this.notConfigured,
    required this.connectLabel,
    required this.addAnotherLabel,
    required this.disconnectLabel,
    required this.onConnect,
    required this.onDisconnect,
    this.highlighted = false,
  });

  final String title;
  final bool configured;
  final List<String> emails;
  final bool busy;
  final String providerName;
  final WorkTick? workProgress;
  final DateTime? lastCompleted;
  final String notConfigured;
  final String connectLabel;
  final String addAnotherLabel;
  final String disconnectLabel;
  final VoidCallback onConnect;
  final ValueChanged<String> onDisconnect;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return SurfacePanel(
      padding: const EdgeInsetsDirectional.all(20),
      accent: highlighted ? Imoved.ink : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Imoved.body.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Imoved.ink,
            ),
          ),
          const SizedBox(height: 8),
          CardWorkProgress(
            progress: workProgress,
            phases: const {WorkPhase.connectingMailbox},
            detail: providerName,
          ),
          LastCompletedLine(when: lastCompleted, busy: busy),
          if (!configured)
            Text(notConfigured, style: Imoved.quiet)
          else ...[
            if (emails.isNotEmpty)
              CardScroll(
                maxHeight: 160,
                child: Column(
                  children: [
                    for (final email in emails) ...[
                      Row(
                        children: [
                          Expanded(child: Text(email, style: Imoved.body)),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: busy ? null : () => onDisconnect(email),
                            child: Text(disconnectLabel),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: busy ? null : onConnect,
              child: Text(emails.isEmpty ? connectLabel : addAnotherLabel),
            ),
          ],
        ],
      ),
    );
  }
}

class _ImapCard extends StatefulWidget {
  const _ImapCard({
    required this.title,
    required this.emails,
    required this.busy,
    required this.providerName,
    this.workProgress,
    this.lastCompleted,
    required this.requireHost,
    required this.connectLabel,
    required this.addAnotherLabel,
    required this.disconnectLabel,
    required this.emailLabel,
    required this.passwordLabel,
    required this.hostLabel,
    required this.openHelpLabel,
    required this.onConnect,
    required this.onDisconnect,
    this.helpUrl,
    this.defaultHost,
    this.highlighted = false,
  });

  final String title;
  final String? helpUrl;
  final List<String> emails;
  final bool busy;
  final String providerName;
  final WorkTick? workProgress;
  final DateTime? lastCompleted;
  final bool requireHost;
  final String? defaultHost;
  final String connectLabel;
  final String addAnotherLabel;
  final String disconnectLabel;
  final String emailLabel;
  final String passwordLabel;
  final String hostLabel;
  final String openHelpLabel;
  final Future<void> Function(String email, String password, String? host)
      onConnect;
  final ValueChanged<String> onDisconnect;
  final bool highlighted;

  @override
  State<_ImapCard> createState() => _ImapCardState();
}

class _ImapCardState extends State<_ImapCard> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _host = TextEditingController();
  var _showForm = false;

  @override
  void initState() {
    super.initState();
    if (widget.defaultHost != null) _host.text = widget.defaultHost!;
    _showForm = widget.emails.isEmpty;
  }

  @override
  void didUpdateWidget(_ImapCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.emails.isEmpty && widget.emails.isNotEmpty) {
      _showForm = false;
      _email.clear();
      _password.clear();
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _host.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SurfacePanel(
      padding: const EdgeInsetsDirectional.all(20),
      accent: widget.highlighted ? Imoved.ink : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.title,
            style: Imoved.body.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Imoved.ink,
            ),
          ),
          const SizedBox(height: 8),
          CardWorkProgress(
            progress: widget.workProgress,
            phases: const {WorkPhase.connectingMailbox},
            detail: widget.providerName,
          ),
          LastCompletedLine(when: widget.lastCompleted, busy: widget.busy),
          if (widget.emails.isNotEmpty)
            CardScroll(
              maxHeight: 160,
              child: Column(
                children: [
                  for (final email in widget.emails) ...[
                    Row(
                      children: [
                        Expanded(child: Text(email, style: Imoved.body)),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: widget.busy
                              ? null
                              : () => widget.onDisconnect(email),
                          child: Text(widget.disconnectLabel),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                ],
              ),
            ),
          if (!_showForm) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: widget.busy
                  ? null
                  : () => setState(() => _showForm = true),
              child: Text(
                widget.emails.isEmpty
                    ? widget.connectLabel
                    : widget.addAnotherLabel,
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            LabeledField(
              label: widget.emailLabel,
              controller: _email,
              email: true,
            ),
            const SizedBox(height: 12),
            LabeledField(
              label: widget.passwordLabel,
              controller: _password,
              obscure: true,
            ),
            if (widget.requireHost) ...[
              const SizedBox(height: 12),
              LabeledField(
                label: widget.hostLabel,
                controller: _host,
              ),
            ],
            if (widget.helpUrl != null) ...[
              const SizedBox(height: 8),
              QuietButton(
                label: widget.openHelpLabel,
                onPressed: () => openExternalUrl(Uri.parse(widget.helpUrl!)),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton(
              onPressed: widget.busy
                  ? null
                  : () => widget.onConnect(
                        _email.text,
                        _password.text,
                        widget.requireHost ? _host.text : widget.defaultHost,
                      ),
              child: Text(
                widget.emails.isEmpty
                    ? widget.connectLabel
                    : widget.addAnotherLabel,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MailboxTargetRow extends StatelessWidget {
  const _MailboxTargetRow({
    required this.label,
    required this.connected,
  });

  final String label;
  final bool connected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(child: Text(label, style: Imoved.body.copyWith(fontSize: 14))),
        Text(
          connected ? l10n.setupInboxConnected : l10n.setupInboxMissing,
          style: Imoved.label.copyWith(
            color: connected ? Imoved.recorded : Imoved.muted,
          ),
        ),
      ],
    );
  }
}
