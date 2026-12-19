import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ive_moved/ai/suggestion.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/widgets/vault_connection_panel.dart';
import 'package:ive_moved/price.dart';
import 'package:ive_moved/theme.dart';
import 'package:ive_moved/vault/connector.dart';
import 'package:ive_moved/vault/credentials.dart';
import 'package:ive_moved/vault/setup.dart';
import 'package:ive_moved/vault_update.dart';
import 'package:ive_moved/walkthrough.dart';
import 'package:ive_moved/widgets.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({
    super.key,
    required this.account,
    required this.editable,
    required this.onBack,
    required this.onChanged,
    required this.newEmail,
    required this.oldEmail,
    this.pendingSuggestion,
    this.onSuggest,
    this.onApproveSuggestion,
    this.onDiscardSuggestion,
    this.aiConfigured = false,
    this.onOpenChangePage,
    this.onSendNotice,
    this.canSendNotice = false,
    this.playbookShared = false,
    this.vaultKeepers = const [],
    this.selectedVaultKeeper,
    this.onSelectVaultKeeper,
    this.onUpdateInVault,
    this.vaultUpdateBusy = false,
    this.vaultSetupBusy = false,
    this.onRecheckVaultLink,
    this.onInstallVaultCli,
    this.onUnlockVaultHelp,
    this.onOpenVaultCredentials,
    this.onRevealVaultCredentials,
    @Deprecated('Use onUpdateInVault') this.onUpdateIn1Password,
    @Deprecated('Use vaultUpdateBusy') this.onePasswordBusy = false,
    this.onCreateVaultImport,
    this.onExportVaultUpdates,
  });

  final AccountItem account;
  final bool editable;
  final VoidCallback onBack;
  final ValueChanged<AccountItem> onChanged;
  final String newEmail;
  final String oldEmail;
  final AiSuggestion? pendingSuggestion;
  final VoidCallback? onSuggest;
  final VoidCallback? onApproveSuggestion;
  final VoidCallback? onDiscardSuggestion;
  final bool aiConfigured;
  final VoidCallback? onOpenChangePage;
  final Future<void> Function(String to, String subject, String body)?
      onSendNotice;
  final bool canSendNotice;
  final bool playbookShared;
  final List<VaultKeeperChoice> vaultKeepers;
  final VaultConnectorId? selectedVaultKeeper;
  final ValueChanged<VaultConnectorId>? onSelectVaultKeeper;
  final Future<void> Function()? onUpdateInVault;
  final bool vaultUpdateBusy;
  final bool vaultSetupBusy;
  final Future<void> Function()? onRecheckVaultLink;
  final Future<void> Function()? onInstallVaultCli;
  final Future<void> Function()? onUnlockVaultHelp;
  final Future<bool> Function()? onOpenVaultCredentials;
  final Future<EphemeralCredentials?> Function()? onRevealVaultCredentials;
  final Future<void> Function()? onUpdateIn1Password;
  final bool onePasswordBusy;
  final Future<void> Function()? onCreateVaultImport;
  final Future<void> Function()? onExportVaultUpdates;

  Future<void> Function()? get _updateVault =>
      onUpdateInVault ?? onUpdateIn1Password;
  bool get _vaultBusy =>
      vaultUpdateBusy || onePasswordBusy || vaultSetupBusy;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  late final TextEditingController _path;
  late final TextEditingController _step;
  var _copiedKind = '';

  @override
  void initState() {
    super.initState();
    _path = TextEditingController(text: widget.account.path);
    _step = TextEditingController();
    _path.addListener(() {
      if (!widget.editable) return;
      final value = _path.text.trim();
      if (value == widget.account.path.trim()) return;
      widget.onChanged(widget.account.copyWith(path: value, clearSaved: true));
    });
  }

  @override
  void didUpdateWidget(AccountPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.account.id != widget.account.id) {
      _path.text = widget.account.path;
      _step.clear();
    } else if (oldWidget.account.path != widget.account.path &&
        _path.text.trim() != widget.account.path.trim()) {
      _path.text = widget.account.path;
    }
  }

  @override
  void dispose() {
    _path.dispose();
    _step.dispose();
    super.dispose();
  }

  void _addStep() {
    final label = _step.text.trim();
    if (label.isEmpty || widget.account.steps.length >= 12) return;
    _step.clear();
    widget.onChanged(
      widget.account.copyWith(
        steps: [...widget.account.steps, label],
        clearSaved: true,
      ),
    );
  }

  Future<void> _showCredentialsDialog(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    await showDialog<void>(
      context: context,
      builder: (context) => _CredentialsDialog(
        account: widget.account,
        onOpen: widget.onOpenVaultCredentials,
        onReveal: widget.onRevealVaultCredentials,
        l10n: l10n,
      ),
    );
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      widget.onBack();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final account = widget.account;
    final problem = pathProblem(_path.text, l10n);
    final choices = const [
      Outcome.changed,
      Outcome.bothInboxes,
      Outcome.support,
      Outcome.impossible,
    ];
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: WorkspaceWithGuide(
        guide: WalkthroughPanel(
          title: l10n.howThisLoginWorks,
          compact: true,
          steps: buildLoginWalkthrough(l10n: l10n, account: account),
        ),
        workspace: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BackToAccounts(onBack: widget.onBack),
            const SizedBox(height: 18),
            Text(account.name, style: Imoved.title),
            if (accountPageMetaLine(account).isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(accountPageMetaLine(account), style: Imoved.quiet),
            ],
            const SizedBox(height: 24),
            if (widget.editable &&
                (widget.onOpenChangePage != null ||
                    widget.onOpenVaultCredentials != null ||
                    widget.onRevealVaultCredentials != null)) ...[
              _AccountSectionTitle(l10n.guideLoginStep1Title),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (widget.onOpenChangePage != null)
                    FilledButton(
                      key: const Key('open-change-page'),
                      onPressed: widget.onOpenChangePage,
                      child: Text(l10n.openChangePage),
                    ),
                  if (widget.onOpenVaultCredentials != null ||
                      widget.onRevealVaultCredentials != null)
                    OutlinedButton(
                      key: const Key('login-credentials'),
                      onPressed: () => _showCredentialsDialog(context),
                      child: Text(l10n.vaultCredentials),
                    ),
                ],
              ),
              const SizedBox(height: 28),
            ],
            if (account.steps.isNotEmpty) ...[
              _AccountSectionTitle(l10n.guideLoginStep2Title),
              const SizedBox(height: 8),
              Text(l10n.guideLoginStep2Body, style: Imoved.quiet),
              const SizedBox(height: 12),
              for (var index = 0; index < account.steps.length; index++)
                _StepRow(
                  index: index,
                  label: account.steps[index],
                  editable: widget.editable,
                  onRemove: () {
                    final steps = [...account.steps]..removeAt(index);
                    widget.onChanged(
                      account.copyWith(steps: steps, clearSaved: true),
                    );
                  },
                ),
              const SizedBox(height: 28),
            ],
            _AccountSectionTitle(l10n.whatHappened),
            const SizedBox(height: 10),
            for (final outcome in choices) ...[
              _OutcomeChoice(
                outcome: outcome,
                selected: account.outcome == outcome,
                enabled: widget.editable,
                onTap: () => widget.onChanged(
                  account.copyWith(outcome: outcome, clearSaved: true),
                ),
              ),
              const SizedBox(height: 4),
            ],
            if (outcomeNeedsVaultUpdate(account.outcome)) ...[
              const SizedBox(height: 20),
              _VaultUpdateCard(
                account: account,
                newEmail: widget.newEmail,
                copiedKind: _copiedKind,
                onCopyNew: () async {
                  await Clipboard.setData(
                    ClipboardData(text: widget.newEmail.trim()),
                  );
                  if (!mounted) return;
                  setState(() => _copiedKind = 'new');
                },
                onCopyPair: () async {
                  await Clipboard.setData(
                    ClipboardData(
                      text: vaultUpdateClipboardLine(
                        account: account,
                        newEmail: widget.newEmail,
                      ),
                    ),
                  );
                  if (!mounted) return;
                  setState(() => _copiedKind = 'pair');
                },
                keepers: widget.vaultKeepers,
                selectedKeeper: widget.selectedVaultKeeper,
                onSelectKeeper: widget.onSelectVaultKeeper,
                onUpdateInVault: widget._updateVault,
                vaultBusy: widget._vaultBusy,
                onRecheckVaultLink: widget.onRecheckVaultLink,
                onInstallVaultCli: widget.onInstallVaultCli,
                onUnlockVaultHelp: widget.onUnlockVaultHelp,
                onCreateImport: widget.onCreateVaultImport,
                onExportChecklist: widget.onExportVaultUpdates,
              ),
            ],
            if (widget.editable &&
                outcomeNeedsVaultUpdate(account.outcome)) ...[
              const SizedBox(height: 20),
              _DraftNoticeCard(
                oldEmail: widget.oldEmail,
                newEmail: widget.newEmail,
                defaultTo: account.username.contains('@')
                    ? account.username
                    : widget.oldEmail,
                canSend: widget.canSendNotice,
                onSend: widget.onSendNotice,
              ),
            ],
            const SizedBox(height: 28),
            _AccountSectionTitle(l10n.theWayThrough),
            const SizedBox(height: 8),
            Text(l10n.theWayThroughBody, style: Imoved.quiet),
            if (widget.editable && account.steps.length < 12) ...[
              const SizedBox(height: 12),
              LabeledField(
                label: l10n.addAStep,
                hint: l10n.addStepHint,
                controller: _step,
                action: TextInputAction.done,
                onSubmitted: (_) => _addStep(),
              ),
              QuietButton(label: l10n.addStep, onPressed: _addStep),
            ],
            if (widget.editable) ...[
              const SizedBox(height: 16),
              if (widget.pendingSuggestion != null) ...[
                Text(l10n.suggestionPending, style: Imoved.quiet),
                const SizedBox(height: 8),
                Text(
                  widget.pendingSuggestion!.path.isEmpty
                      ? l10n.none
                      : widget.pendingSuggestion!.path,
                  style: Imoved.body,
                ),
                for (final step in widget.pendingSuggestion!.steps)
                  Text('· $step', style: Imoved.quiet),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: widget.onApproveSuggestion,
                        child: Text(l10n.approveSuggestion),
                      ),
                    ),
                    const SizedBox(width: 12),
                    QuietButton(
                      label: l10n.discardSuggestion,
                      onPressed: widget.onDiscardSuggestion ?? () {},
                    ),
                  ],
                ),
              ] else if (widget.aiConfigured)
                QuietButton(
                  label: l10n.suggestWithAi,
                  onPressed: widget.onSuggest ?? () {},
                )
              else
                Text(l10n.aiNotConfigured, style: Imoved.label),
            ],
            const SizedBox(height: 22),
            LabeledField(
              label: l10n.pagePath,
              hint: '/settings/email',
              controller: _path,
              error: problem,
              readOnly: !widget.editable,
              action: TextInputAction.done,
            ),
            const SizedBox(height: 8),
            _PlaybookCard(
              account: account,
              editable: widget.editable,
              pathOk: problem == null,
              playbookShared: widget.playbookShared,
            ),
          ],
        ),
      ),
    );
  }
}

/// Host / username under the title, omitting anything already in [account.name].
String accountPageMetaLine(AccountItem account) {
  final name = account.name.trim().toLowerCase();
  final host = account.host.trim();
  final user = account.username.trim();
  final parts = <String>[];
  if (host.isNotEmpty && !name.contains(host.toLowerCase())) {
    parts.add(host);
  }
  if (user.isNotEmpty && !name.contains(user.toLowerCase())) {
    parts.add(user);
  }
  return parts.join('  ·  ');
}

class _AccountSectionTitle extends StatelessWidget {
  const _AccountSectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: Imoved.ink,
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.index,
    required this.label,
    required this.editable,
    required this.onRemove,
  });

  final int index;
  final String label;
  final bool editable;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            child: Text('${index + 1}', style: Imoved.label),
          ),
          Expanded(child: Text(label, style: Imoved.body)),
          if (editable)
            QuietButton(label: l10n.remove, onPressed: onRemove),
        ],
      ),
    );
  }
}

class _VaultUpdateCard extends StatelessWidget {
  const _VaultUpdateCard({
    required this.account,
    required this.newEmail,
    required this.copiedKind,
    required this.onCopyNew,
    required this.onCopyPair,
    this.keepers = const [],
    this.selectedKeeper,
    this.onSelectKeeper,
    this.onUpdateInVault,
    this.vaultBusy = false,
    this.onRecheckVaultLink,
    this.onInstallVaultCli,
    this.onUnlockVaultHelp,
    this.onCreateImport,
    this.onExportChecklist,
  });

  final AccountItem account;
  final String newEmail;
  final String copiedKind;
  final VoidCallback onCopyNew;
  final VoidCallback onCopyPair;
  final List<VaultKeeperChoice> keepers;
  final VaultConnectorId? selectedKeeper;
  final ValueChanged<VaultConnectorId>? onSelectKeeper;
  final Future<void> Function()? onUpdateInVault;
  final bool vaultBusy;
  final Future<void> Function()? onRecheckVaultLink;
  final Future<void> Function()? onInstallVaultCli;
  final Future<void> Function()? onUnlockVaultHelp;
  final Future<void> Function()? onCreateImport;
  final Future<void> Function()? onExportChecklist;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final find = vaultFindUsername(account);
    final target = vaultTargetUsername(account, newEmail);
    VaultKeeperChoice? selected;
    for (final keeper in keepers) {
      if (keeper.id == selectedKeeper) {
        selected = keeper;
        break;
      }
    }
    selected ??= keepers.isEmpty ? null : keepers.first;
    final keeperTitle = selected == null
        ? l10n.vaultKeeperTitle('vaultKeeperOnePassword')
        : l10n.vaultKeeperTitle(selected.titleKey);
    final linkState = selected?.linkState ?? VaultLinkState.csvOnly;
    final canDirect = selected != null &&
        selected.writeKind == VaultWriteKind.direct &&
        linkState == VaultLinkState.ready &&
        onUpdateInVault != null;

    return SurfacePanel(
      accent: Imoved.recorded.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.vaultUpdateTitle, style: Imoved.label.copyWith(fontSize: 15)),
          const SizedBox(height: 8),
          Text(l10n.vaultUpdateBody, style: Imoved.quiet),
          const SizedBox(height: 10),
          Text(
            '$find  →  $target',
            style: Imoved.body.copyWith(fontWeight: FontWeight.w600),
          ),
          if (account.previousUsername != null) ...[
            const SizedBox(height: 8),
            Text(l10n.vaultUsernameUpdated, style: Imoved.label),
          ],
          if (keepers.isNotEmpty && onSelectKeeper != null) ...[
            const SizedBox(height: 12),
            Text(l10n.vaultKeeperLabel, style: Imoved.label),
            const SizedBox(height: 6),
            DropdownButtonFormField<VaultConnectorId>(
              key: Key('vault-keeper-account-${selected?.id.name ?? 'none'}'),
              initialValue: selected?.id,
              decoration: const InputDecoration(isDense: true),
              items: [
                for (final keeper in keepers)
                  DropdownMenuItem(
                    value: keeper.id,
                    child: Text(
                      '${l10n.vaultKeeperTitle(keeper.titleKey)}'
                      '${_accountKeeperStatusSuffix(l10n, keeper)}',
                    ),
                  ),
              ],
              onChanged: vaultBusy
                  ? null
                  : (value) {
                      if (value != null) onSelectKeeper!(value);
                    },
            ),
          ],
          if (selected != null &&
              selected.writeKind == VaultWriteKind.direct) ...[
            const SizedBox(height: 10),
            Text(
              l10n.vaultLinkStatus(linkState, selected.linkDetail, keeperTitle),
              style: Imoved.label,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (linkState == VaultLinkState.missingCli &&
                    onInstallVaultCli != null)
                  FilledButton(
                    onPressed: vaultBusy ? null : () => onInstallVaultCli!(),
                    child: Text(l10n.vaultLinkInstallCli),
                  ),
                if (linkState == VaultLinkState.needsUnlock &&
                    onUnlockVaultHelp != null)
                  FilledButton(
                    onPressed: vaultBusy ? null : () => onUnlockVaultHelp!(),
                    child: Text(l10n.vaultLinkUnlock),
                  ),
                if (onRecheckVaultLink != null)
                  OutlinedButton(
                    onPressed: vaultBusy ? null : () => onRecheckVaultLink!(),
                    child: Text(
                      vaultBusy
                          ? l10n.vaultLinkRecheckBusy
                          : l10n.vaultLinkRecheck,
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (canDirect)
                FilledButton(
                  onPressed: vaultBusy ? null : () => onUpdateInVault!(),
                  child: Text(
                    vaultBusy
                        ? l10n.vaultUpdateDirectBusy(keeperTitle)
                        : l10n.vaultUpdateDirect(keeperTitle),
                  ),
                ),
              if (onCreateImport != null)
                OutlinedButton(
                  onPressed: vaultBusy ? null : () => onCreateImport!(),
                  child: Text(l10n.vaultImportReady),
                ),
              OutlinedButton(
                onPressed: onCopyNew,
                child: Text(
                  copiedKind == 'new' ? l10n.newEmailCopied : l10n.copyNewEmail,
                ),
              ),
              OutlinedButton(
                onPressed: onCopyPair,
                child: Text(
                  copiedKind == 'pair' ? l10n.oldToNewCopied : l10n.copyOldToNew,
                ),
              ),
              if (onExportChecklist != null)
                TextButton(
                  onPressed: () => onExportChecklist!(),
                  child: Text(l10n.vaultChecklistFallback),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OutcomeChoice extends StatefulWidget {
  const _OutcomeChoice({
    required this.outcome,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final Outcome outcome;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_OutcomeChoice> createState() => _OutcomeChoiceState();
}

class _OutcomeChoiceState extends State<_OutcomeChoice> {
  var _hover = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Material(
        color: widget.selected
            ? Imoved.elevated
            : _hover && widget.enabled
                ? Imoved.hover
                : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: widget.enabled ? widget.onTap : null,
          borderRadius: BorderRadius.circular(14),
          hoverColor: Colors.transparent,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: double.infinity,
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: widget.selected
                    ? Imoved.ink
                    : (_hover && widget.enabled ? Imoved.line : Colors.transparent),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.outcome.title(l10n),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Imoved.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(widget.outcome.detail(l10n), style: Imoved.quiet),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlaybookCard extends StatelessWidget {
  const _PlaybookCard({
    required this.account,
    required this.editable,
    required this.pathOk,
    this.playbookShared = false,
  });

  final AccountItem account;
  final bool editable;
  final bool pathOk;
  final bool playbookShared;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (account.outcome == Outcome.unset) {
      return Text(l10n.playbookIntro, style: Imoved.quiet);
    }
    return SurfacePanel(
      padding: const EdgeInsetsDirectional.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.sharedPlaybook, style: Imoved.title.copyWith(fontSize: 22)),
          const SizedBox(height: 6),
          Text(l10n.wholeNote, style: Imoved.quiet),
          const SizedBox(height: 16),
          _Line(label: l10n.host, value: account.host),
          _Line(
            label: l10n.path,
            value: account.path.trim().isEmpty ? l10n.none : account.path.trim(),
          ),
          _Line(
            label: l10n.steps,
            value: account.steps.isEmpty
                ? l10n.none
                : account.steps.join('  →  '),
          ),
          _Line(
            label: l10n.result,
            value: account.outcome.wireName,
          ),
          const SizedBox(height: 16),
          if (account.noteContainsAddress)
            Text(
              l10n.noteHasAddress,
              style: const TextStyle(
                fontSize: 14,
                height: 1.4,
                color: Imoved.warn,
              ),
            )
          else if (!pathOk)
            Text(
              l10n.fixPathBeforeSave,
              style: const TextStyle(
                fontSize: 14,
                height: 1.4,
                color: Imoved.warn,
              ),
            )
          else if (!editable)
            Text(l10n.runClosedPlaybook, style: Imoved.quiet)
          else if (account.playbookCurrent) ...[
            Text(l10n.savedOnComputer, style: Imoved.quiet),
            const SizedBox(height: 10),
            Text(
              playbookShared ? l10n.playbookSyncOk : l10n.playbookSyncLocal,
              style: Imoved.label,
            ),
          ],
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 64, child: Text(label, style: Imoved.label)),
          Expanded(child: Text(value, style: Imoved.body)),
        ],
      ),
    );
  }
}

class PurchasePage extends StatelessWidget {
  const PurchasePage({
    super.key,
    required this.run,
    required this.onBack,
    required this.priceSource,
    this.onPurchase,
    this.purchasing = false,
    this.purchaseError = false,
    this.storeAvailable = false,
    this.storeDisplayPrice,
    this.hideUnavailableStoreCopy = false,
  });

  final MigrationRun run;
  final VoidCallback onBack;
  final PriceSource priceSource;
  final Future<void> Function()? onPurchase;
  final bool purchasing;
  final bool purchaseError;
  final bool storeAvailable;
  final String? storeDisplayPrice;
  /// Store listing shots: keep the price and buy button, drop the
  /// "not connected yet / added before release" development lines.
  final bool hideUnavailableStoreCopy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final priceLabel =
        (storeDisplayPrice != null && storeDisplayPrice!.trim().isNotEmpty)
            ? storeDisplayPrice!.trim()
            : priceSource.formatted;
    return WorkspaceWithGuide(
      guide: WalkthroughPanel(
        title: l10n.howAMoveWorks,
        compact: true,
        steps: buildMoveWalkthrough(
          l10n: l10n,
          phase: GuidePhase.workList,
          hasAccounts: run.accounts.isNotEmpty,
        ),
      ),
      workspace: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: Imoved.readableColumn),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BackToAccounts(onBack: onBack),
              const SizedBox(height: 18),
              Text(l10n.guidedChanges, style: Imoved.title),
              const SizedBox(height: 12),
              Text(
                l10n.guidedChangesBody(domainOf(run.oldEmail)),
                style: Imoved.body,
              ),
              const SizedBox(height: 28),
              Text(
                priceLabel,
                style: Imoved.title.copyWith(
                  fontSize: Imoved.ipadShell ? 48 : 40,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                l10n.guidedOpenThrough(formatDay(run.lastDay, locale)),
                style: Imoved.quiet,
              ),
              if (!(hideUnavailableStoreCopy && !storeAvailable)) ...[
                const SizedBox(height: 18),
                Text(
                  storeAvailable
                      ? l10n.purchaseViaStore
                      : l10n.purchaseNotConnected,
                  style: Imoved.quiet,
                ),
                if (!storeAvailable) ...[
                  const SizedBox(height: 10),
                  Text(l10n.storePurchaseLater, style: Imoved.label),
                ],
              ],
              if (onPurchase != null) ...[
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const Key('buy-guided'),
                    onPressed: purchasing ? null : () => onPurchase!(),
                    child: Text(l10n.buyGuided),
                  ),
                ),
              ],
              if (purchaseError) ...[
                const SizedBox(height: 12),
                Text(
                  l10n.purchaseFailed,
                  style: Imoved.quiet.copyWith(color: Imoved.warn),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DraftNoticeCard extends StatefulWidget {
  const _DraftNoticeCard({
    required this.oldEmail,
    required this.newEmail,
    required this.defaultTo,
    required this.canSend,
    this.onSend,
  });

  final String oldEmail;
  final String newEmail;
  final String defaultTo;
  final bool canSend;
  final Future<void> Function(String to, String subject, String body)? onSend;

  @override
  State<_DraftNoticeCard> createState() => _DraftNoticeCardState();
}

class _DraftNoticeCardState extends State<_DraftNoticeCard> {
  late final TextEditingController _to;
  var _copied = false;
  var _busy = false;
  String? _note;

  @override
  void initState() {
    super.initState();
    _to = TextEditingController(text: widget.defaultTo);
  }

  @override
  void dispose() {
    _to.dispose();
    super.dispose();
  }

  String _subject(AppLocalizations l10n) => l10n.draftNoticeSubject;

  String _body(AppLocalizations l10n) =>
      l10n.draftNoticeTemplate(widget.oldEmail, widget.newEmail);

  Future<void> _copy(AppLocalizations l10n) async {
    final draft = [
      '${l10n.draftNoticeTo}: ${_to.text.trim()}',
      _subject(l10n),
      '',
      _body(l10n),
    ].join('\n');
    await Clipboard.setData(ClipboardData(text: draft));
    if (!mounted) return;
    setState(() {
      _copied = true;
      _note = l10n.draftNoticeCopied;
    });
  }

  Future<void> _send(AppLocalizations l10n) async {
    final send = widget.onSend;
    if (send == null || !widget.canSend) {
      setState(() => _note = l10n.draftNoticeNeedMailbox);
      return;
    }
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.draftNoticeSendConfirmTitle),
        content: Text(l10n.draftNoticeSendConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.draftNoticeCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.draftNoticeSendConfirm),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      await send(_to.text.trim(), _subject(l10n), _body(l10n));
      if (!mounted) return;
      setState(() => _note = l10n.draftNoticeSent);
    } catch (_) {
      if (!mounted) return;
      setState(() => _note = l10n.draftNoticeSendFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SurfacePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.draftNoticeTitle, style: Imoved.label),
          const SizedBox(height: 8),
          Text(l10n.draftNoticeBody, style: Imoved.quiet.copyWith(fontSize: 14)),
          const SizedBox(height: 14),
          LabeledField(
            label: l10n.draftNoticeTo,
            controller: _to,
            email: true,
          ),
          const SizedBox(height: 12),
          Text(l10n.draftNoticeSubject, style: Imoved.body),
          const SizedBox(height: 8),
          SelectableText(
            _body(l10n),
            style: Imoved.quiet.copyWith(fontSize: 14, height: 1.45),
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: _busy ? null : () => _copy(l10n),
            child: Text(_copied ? l10n.draftNoticeCopied : l10n.draftNoticeCopy),
          ),
          const SizedBox(height: 8),
          QuietButton(
            label: l10n.draftNoticeSend,
            onPressed: _busy ? () {} : () => _send(l10n),
          ),
          if (!widget.canSend) ...[
            const SizedBox(height: 8),
            Text(l10n.draftNoticeNeedMailbox, style: Imoved.label),
          ],
          if (_note != null) ...[
            const SizedBox(height: 8),
            Text(_note!, style: Imoved.label),
          ],
        ],
      ),
    );
  }
}

String _accountKeeperStatusSuffix(
  AppLocalizations l10n,
  VaultKeeperChoice keeper,
) {
  return switch (keeper.linkState) {
    VaultLinkState.ready => ' — ${l10n.vaultLinkReadyShort}',
    VaultLinkState.missingCli => ' — ${l10n.vaultLinkMissingShort}',
    VaultLinkState.needsUnlock => ' — ${l10n.vaultLinkUnlockShort}',
    VaultLinkState.csvOnly => ' — ${l10n.vaultLinkCsvShort}',
  };
}

class _CredentialsDialog extends StatefulWidget {
  const _CredentialsDialog({
    required this.account,
    required this.l10n,
    this.onOpen,
    this.onReveal,
  });

  final AccountItem account;
  final AppLocalizations l10n;
  final Future<bool> Function()? onOpen;
  final Future<EphemeralCredentials?> Function()? onReveal;

  @override
  State<_CredentialsDialog> createState() => _CredentialsDialogState();
}

class _CredentialsDialogState extends State<_CredentialsDialog> {
  EphemeralCredentials? _revealed;
  var _busy = false;
  String? _note;
  var _copied = '';

  @override
  void dispose() {
    // Drop any revealed secret from this widget's state on close.
    _revealed = null;
    super.dispose();
  }

  Future<void> _open() async {
    final open = widget.onOpen;
    if (open == null) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    final ok = await open();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _note = ok ? null : widget.l10n.vaultCredentialsOpenFailed;
    });
  }

  Future<void> _reveal() async {
    final reveal = widget.onReveal;
    if (reveal == null) return;
    setState(() {
      _busy = true;
      _note = null;
      _revealed = null;
    });
    try {
      final creds = await reveal();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _revealed = creds;
        _note = creds == null ? widget.l10n.vaultCredentialsRevealMissing : null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _note = widget.l10n.vaultCredentialsRevealFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final account = widget.account;
    final ref = account.vaultRef ?? account.vaultItemId;
    return AlertDialog(
      title: Text(
        l10n.vaultCredentialsTitle,
        style: Imoved.title.copyWith(fontSize: 24),
      ),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.vaultCredentialsBody, style: Imoved.body),
            if (ref != null && ref.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(l10n.vaultCredentialsRef(ref), style: Imoved.quiet),
            ],
            const SizedBox(height: 16),
            if (widget.onOpen != null)
              FilledButton(
                onPressed: _busy ? null : _open,
                child: Text(l10n.vaultCredentialsOpen),
              ),
            if (widget.onReveal != null) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _busy ? null : _reveal,
                child: Text(
                  _busy
                      ? l10n.vaultCredentialsRevealBusy
                      : l10n.vaultCredentialsReveal,
                ),
              ),
            ],
            if (_revealed != null) ...[
              const SizedBox(height: 16),
              Text(l10n.vaultCredentialsUsername, style: Imoved.label),
              SelectableText(_revealed!.username, style: Imoved.body),
              const SizedBox(height: 8),
              Text(l10n.vaultCredentialsPassword, style: Imoved.label),
              SelectableText(_revealed!.password, style: Imoved.body),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: _revealed!.username),
                      );
                      if (!mounted) return;
                      setState(() => _copied = 'user');
                    },
                    child: Text(
                      _copied == 'user'
                          ? l10n.newEmailCopied
                          : l10n.vaultCredentialsCopyUser,
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: _revealed!.password),
                      );
                      if (!mounted) return;
                      setState(() => _copied = 'pass');
                    },
                    child: Text(
                      _copied == 'pass'
                          ? l10n.newEmailCopied
                          : l10n.vaultCredentialsCopyPass,
                    ),
                  ),
                ],
              ),
            ],
            if (_note != null) ...[
              const SizedBox(height: 12),
              Text(_note!, style: Imoved.label),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.vaultCredentialsClose),
        ),
      ],
    );
  }
}
