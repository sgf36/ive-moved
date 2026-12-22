import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:ive_moved/platform/host.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/mail/human_senders.dart';
import 'package:ive_moved/mail/verification_mail.dart';
import 'package:ive_moved/login/change_channel.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/priority.dart';
import 'package:ive_moved/theme.dart';
import 'package:ive_moved/vault/connector.dart';
import 'package:ive_moved/vault/setup.dart';
import 'package:ive_moved/vault_update.dart';
import 'package:ive_moved/walkthrough.dart';
import 'package:ive_moved/widgets.dart';
import 'package:ive_moved/widgets/vault_connection_panel.dart';
import 'package:ive_moved/work_progress.dart';

class RunPage extends StatefulWidget {
  const RunPage({
    super.key,
    required this.run,
    required this.today,
    required this.note,
    required this.error,
    required this.onImport,
    required this.onOpen,
    required this.onRemove,
    this.onRemoveAccount,
    this.onRemovePerson,
    this.onMarkAlreadyChanged,
    this.onRestartSetup,
    this.onPickFile,
    this.mailboxConnected = false,
    this.connectedMailboxEmails = const [],
    this.rankingBusy = false,
    this.rankingNote,
    this.onRankFromMailbox,
    this.onRankFromOutlookDesktop,
    this.onOpenMailbox,
    this.vaultKeepers = const [],
    this.selectedVaultKeeper,
    this.onSelectVaultKeeper,
    this.onUpdateInVault,
    this.vaultUpdateBusy = false,
    this.vaultSetupBusy = false,
    this.onRecheckVaultLink,
    this.onInstallVaultCli,
    this.onUnlockVaultHelp,
    @Deprecated('Use onUpdateInVault') this.onUpdateIn1Password,
    @Deprecated('Use vaultUpdateBusy') this.onePasswordBusy = false,
    this.onCreateVaultImport,
    this.onExportVaultUpdates,
    this.vaultExportNote,
    this.onPullFromVault,
    this.vaultPullBusy = false,
    this.onOpenSettings,
    this.onNotifyPerson,
    this.peopleBusy = false,
    this.notifyBusy = false,
    this.peopleNote,
    this.canSendNotices = false,
    this.onFindProviderEmails,
    this.onDraftProviderEmails,
    this.onSendProviderEmails,
    this.providerAskBusy = false,
    this.providerAskNote,
    this.aiConfigured = false,
    this.onSetAlreadyForwards,
    this.onSetMailboxAlias,
    this.resumeOnSetup = false,
    this.onLeftSetup,
    this.workProgress,
    this.screenshotSurface,
  });

  final MigrationRun run;
  final DateTime today;
  final String? note;
  final String? error;
  final Future<void> Function(String csv) onImport;
  final ValueChanged<AccountItem> onOpen;
  final VoidCallback onRemove;
  final ValueChanged<AccountItem>? onRemoveAccount;
  final ValueChanged<HumanSender>? onRemovePerson;
  final void Function(AccountItem account, bool value)? onMarkAlreadyChanged;
  final VoidCallback? onRestartSetup;
  final Future<void> Function()? onPickFile;
  final bool mailboxConnected;
  final List<String> connectedMailboxEmails;
  final bool rankingBusy;
  final String? rankingNote;
  final Future<void> Function()? onRankFromMailbox;
  final Future<void> Function()? onRankFromOutlookDesktop;
  final VoidCallback? onOpenMailbox;
  final List<VaultKeeperChoice> vaultKeepers;
  final VaultConnectorId? selectedVaultKeeper;
  final ValueChanged<VaultConnectorId>? onSelectVaultKeeper;
  final Future<void> Function()? onUpdateInVault;
  final bool vaultUpdateBusy;
  final bool vaultSetupBusy;
  final Future<void> Function()? onRecheckVaultLink;
  final Future<void> Function()? onInstallVaultCli;
  final Future<void> Function()? onUnlockVaultHelp;
  final Future<void> Function()? onUpdateIn1Password;
  final bool onePasswordBusy;
  final Future<void> Function()? onCreateVaultImport;
  final Future<void> Function()? onExportVaultUpdates;
  final String? vaultExportNote;
  final Future<void> Function()? onPullFromVault;
  final bool vaultPullBusy;
  final VoidCallback? onOpenSettings;
  final Future<void> Function(HumanSender person)? onNotifyPerson;
  final bool peopleBusy;
  final bool notifyBusy;
  final String? peopleNote;
  final bool canSendNotices;
  final Future<void> Function()? onFindProviderEmails;
  final Future<void> Function(List<AccountItem> selected)? onDraftProviderEmails;
  final Future<void> Function(List<AccountItem> selected)? onSendProviderEmails;
  final bool providerAskBusy;
  final String? providerAskNote;
  final bool aiConfigured;
  final ValueChanged<bool>? onSetAlreadyForwards;
  final void Function(String connectedEmail, String role)? onSetMailboxAlias;
  final bool resumeOnSetup;
  final VoidCallback? onLeftSetup;
  final WorkTick? workProgress;

  /// Store-screenshot override: `setup`, `logins`, or `people`.
  final String? screenshotSurface;

  Future<void> Function()? get _updateVault =>
      onUpdateInVault ?? onUpdateIn1Password;
  bool get _vaultBusy => vaultUpdateBusy || onePasswordBusy || vaultSetupBusy;

  @override
  State<RunPage> createState() => _RunPageState();
}

enum _RunSurface { setup, logins, people }

class _RunPageState extends State<RunPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  late _RunSurface _surface;
  final _loginSearch = TextEditingController();
  var _loginQuery = '';

  @override
  void initState() {
    super.initState();
    _surface =
        _surfaceFromScreenshot(widget.screenshotSurface) ??
        _initialSurface(
          widget.run,
          widget.connectedMailboxEmails,
          resumeOnSetup: widget.resumeOnSetup,
        );
    _tabs = TabController(length: priorityBandsInOrder.length, vsync: this);
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _selectBestTab());
  }

  static _RunSurface? _surfaceFromScreenshot(String? raw) {
    return switch (raw?.trim()) {
      'setup' => _RunSurface.setup,
      'logins' => _RunSurface.logins,
      'people' => _RunSurface.people,
      _ => null,
    };
  }

  static _RunSurface _initialSurface(
    MigrationRun run,
    List<String> connected, {
    bool resumeOnSetup = false,
  }) {
    if (resumeOnSetup) return _RunSurface.setup;
    if (run.accounts.isEmpty || !run.mailRead) return _RunSurface.setup;
    final connectedList = connected.toList();
    if (connectedList.isEmpty) return _RunSurface.logins;
    final oldOn = mailboxCoversTarget(
      connectedList,
      run.oldEmail,
      oldEmail: run.oldEmail,
      newEmail: run.newEmail,
      aliases: run.mailboxAliases,
    );
    final newOn = mailboxCoversTarget(
      connectedList,
      run.newEmail,
      oldEmail: run.oldEmail,
      newEmail: run.newEmail,
      aliases: run.mailboxAliases,
    );
    if (!oldOn || !newOn) return _RunSurface.setup;
    return _RunSurface.logins;
  }

  @override
  void didUpdateWidget(RunPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.resumeOnSetup &&
        (!oldWidget.resumeOnSetup || _surface != _RunSurface.setup)) {
      _surface = _RunSurface.setup;
    }
    final shot = _surfaceFromScreenshot(widget.screenshotSurface);
    if (shot != null && shot != _surface) {
      _surface = shot;
    }
    if (oldWidget.run.id != widget.run.id ||
        oldWidget.run.accounts.length != widget.run.accounts.length ||
        oldWidget.rankingNote != widget.rankingNote) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _selectBestTab());
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    _loginSearch.dispose();
    super.dispose();
  }

  void _selectBestTab() {
    if (!mounted) return;
    final groups = groupByPriority(widget.run.accounts, widget.run.oldEmail);
    for (var i = 0; i < priorityBandsInOrder.length; i++) {
      final list = groups[priorityBandsInOrder[i]]!;
      if (list.any((account) => account.outcome == Outcome.unset)) {
        if (_tabs.index != i) _tabs.animateTo(i);
        return;
      }
    }
    for (var i = 0; i < priorityBandsInOrder.length; i++) {
      if (groups[priorityBandsInOrder[i]]!.isNotEmpty) {
        if (_tabs.index != i) _tabs.animateTo(i);
        return;
      }
    }
  }

  AccountItem? get _nextAccount {
    final run = widget.run;
    final groups = groupByPriority(run.accounts, run.oldEmail);
    for (final band in [
      PriorityBand.essential,
      PriorityBand.important,
      PriorityBand.judgment,
      PriorityBand.optional,
    ]) {
      for (final account in groups[band]!) {
        if (pendingProviderRequest(account)) return account;
      }
    }
    for (final band in [
      PriorityBand.essential,
      PriorityBand.important,
      PriorityBand.judgment,
      PriorityBand.optional,
    ]) {
      for (final account in groups[band]!) {
        if (account.outcome == Outcome.unset) return account;
      }
    }
    return null;
  }

  AccountItem? get _nextWebsiteAccount {
    final run = widget.run;
    final groups = groupByPriority(run.accounts, run.oldEmail);
    for (final band in [
      PriorityBand.essential,
      PriorityBand.important,
      PriorityBand.judgment,
      PriorityBand.optional,
    ]) {
      for (final account in groups[band]!) {
        if (account.outcome != Outcome.unset) continue;
        if (account.changeChannel == ChangeChannel.email) continue;
        return account;
      }
    }
    return null;
  }

  bool _loginMatches(AccountItem account, String query) {
    return account.name.toLowerCase().contains(query) ||
        account.host.toLowerCase().contains(query) ||
        account.username.toLowerCase().contains(query);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final run = widget.run;
    final open = run.isOpenOn(widget.today);
    final next = _nextAccount;
    final groups = groupByPriority(run.accounts, run.oldEmail);
    final activeBand = priorityBandsInOrder[_tabs.index];
    final loginQuery = _loginQuery.trim().toLowerCase();
    final activeAccounts = loginQuery.isEmpty
        ? groups[activeBand]!
        : [
            for (final account in run.accounts)
              if (_loginMatches(account, loginQuery)) account,
          ];

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.leavingDomain(domainOf(run.oldEmail)),
          style: Imoved.title,
        ),
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            style: Imoved.body,
            children: [
              TextSpan(text: run.oldEmail),
              TextSpan(text: '  →  ', style: Imoved.quiet),
              TextSpan(text: run.newEmail),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          open
              ? l10n.openThrough(formatDay(run.lastDay, locale))
              : l10n.runEndedOn(formatDay(run.lastDay, locale)),
          style: Imoved.quiet,
        ),
        if (run.visibleAccounts.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            l10n.progressSummary(
              run.recordedCount,
              run.visibleAccounts.length,
            ),
            style: Imoved.quiet,
          ),
        ],
        if (!open)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 16),
            child: Text(l10n.runEndedNote, style: Imoved.quiet),
          ),
      ],
    );

    final unrecorded = accountsHaveUnrecorded(run.accounts);
    final vaultPending = accountsNeedingVaultUpdate(run.accounts);
    final mailSignals = accountsHaveMailSignals(run.accounts);
    final showVaultCoach = widget.vaultKeepers.isNotEmpty &&
        (widget.onRecheckVaultLink != null ||
            widget.onInstallVaultCli != null ||
            widget._updateVault != null ||
            widget.onCreateVaultImport != null);
    final vaultCoach = _VaultExportCoach(
      key: const Key('run-vault-coach'),
      count: vaultPending.length,
      note: widget.vaultExportNote,
      busy: widget._vaultBusy,
      keepers: widget.vaultKeepers,
      selectedKeeper: widget.selectedVaultKeeper,
      onSelectKeeper: widget.onSelectVaultKeeper,
      onUpdateInVault: widget._updateVault,
      onRecheckVaultLink: widget.onRecheckVaultLink,
      onInstallVaultCli: widget.onInstallVaultCli,
      onUnlockVaultHelp: widget.onUnlockVaultHelp,
      onCreateImport: widget.onCreateVaultImport,
      onExportChecklist: widget.onExportVaultUpdates,
      workProgress: widget.workProgress,
      lastCompleted: widget.run.jobCompletedAt['vaultUpdate'],
    );

    final work = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header,
        const SizedBox(height: 24),
        _RunSurfaceSwitch(
          surface: _surface,
          loginCount: run.visibleAccounts.length,
          peopleCount: run.visiblePeople.length,
          onSelect: (next) {
            setState(() => _surface = next);
            if (next != _RunSurface.setup) widget.onLeftSetup?.call();
          },
        ),
        const SizedBox(height: 20),
        if (_surface == _RunSurface.setup)
          _SetupPanel(
            run: run,
            mailboxConnected: widget.mailboxConnected,
            connectedMailboxEmails: widget.connectedMailboxEmails,
            rankingBusy: widget.rankingBusy,
            peopleBusy: widget.peopleBusy,
            rankingNote: widget.rankingNote,
            peopleNote: widget.peopleNote,
            error: widget.error,
            note: widget.note,
            onImport: widget.onImport,
            onPickFile: widget.onPickFile,
            vaultKeepers: widget.vaultKeepers,
            selectedVaultKeeper: widget.selectedVaultKeeper,
            onSelectVaultKeeper: widget.onSelectVaultKeeper,
            onRecheckVaultLink: widget.onRecheckVaultLink,
            onInstallVaultCli: widget.onInstallVaultCli,
            onUnlockVaultHelp: widget.onUnlockVaultHelp,
            vaultBusy: widget._vaultBusy || widget.vaultPullBusy,
            onPullFromVault: widget.onPullFromVault,
            onOpenSettings: widget.onOpenSettings,
            alreadyForwards: run.alreadyForwards,
            onSetAlreadyForwards: widget.onSetAlreadyForwards,
            onSetMailboxAlias: widget.onSetMailboxAlias,
            onReadMail: widget.onRankFromMailbox,
            onReadOutlook: widget.onRankFromOutlookDesktop,
            onOpenMailbox: widget.onOpenMailbox,
            onGoLogins: () {
              setState(() => _surface = _RunSurface.logins);
              widget.onLeftSetup?.call();
            },
            onGoPeople: () {
              setState(() => _surface = _RunSurface.people);
              widget.onLeftSetup?.call();
            },
            onRestartSetup: widget.onRestartSetup,
            workProgress: widget.workProgress,
          )
        else if (_surface == _RunSurface.people)
          _PeoplePanel(
            people: run.visiblePeople,
            mailRead: run.mailRead,
            sourceEmails: run.peopleSourceEmails,
            notifyBusy: widget.notifyBusy,
            note: widget.peopleNote,
            canSend: widget.canSendNotices,
            onNotify: widget.onNotifyPerson,
            onRemovePerson: widget.onRemovePerson,
            onGoSetup: () => setState(() => _surface = _RunSurface.setup),
            workProgress: widget.workProgress,
            lastNotify: run.jobCompletedAt['notify'],
          )
        else if (run.accounts.isEmpty)
          _NeedSetupNote(
            message: l10n.loginsNeedSetup,
            onGoSetup: () => setState(() => _surface = _RunSurface.setup),
          )
        else ...[
          if (run.mailRead &&
              run.accounts.isNotEmpty &&
              run.mailActivity.isEmpty &&
              !accountsHaveMailSignals(run.accounts)) ...[
            Text(l10n.rankAgainAfterLogins, style: Imoved.label),
            const SizedBox(height: 12),
            OutlinedButton(
              key: const Key('run-logins-need-rank'),
              onPressed: () => setState(() => _surface = _RunSurface.setup),
              child: Text(l10n.setupSurfaceTitle),
            ),
            const SizedBox(height: 16),
          ],
          if (open) ...[
            _ProviderAskPanel(
              accounts: run.accounts,
              oldEmail: run.oldEmail,
              newEmail: run.newEmail,
              busy: widget.providerAskBusy,
              note: widget.providerAskNote,
              canSend: widget.canSendNotices,
              aiConfigured: widget.aiConfigured,
              onFind: widget.onFindProviderEmails,
              onDraft: widget.onDraftProviderEmails,
              onSend: widget.onSendProviderEmails,
              onOpen: widget.onOpen,
              workProgress: widget.workProgress,
              lastFind: run.jobCompletedAt['providerFind'],
              lastSend: run.jobCompletedAt['providerSend'],
            ),
            const SizedBox(height: 16),
            _NextStepPanel(
              next: next,
              websiteNext: _nextWebsiteAccount,
              pendingProviders: pendingProviderAccounts(run.accounts).length,
              onContinue: next == null ? null : () => widget.onOpen(next),
              onContinueSites: _nextWebsiteAccount == null
                  ? null
                  : () => widget.onOpen(_nextWebsiteAccount!),
            ),
            if (!unrecorded && showVaultCoach) ...[
              const SizedBox(height: 16),
              vaultCoach,
            ],
            const SizedBox(height: 20),
          ],
          if (widget.note != null) ...[
            Text(widget.note!, style: Imoved.label),
            const SizedBox(height: 16),
          ],
          if (widget.error != null) ...[
            Text(
              widget.error!,
              style: Imoved.quiet.copyWith(color: Imoved.warn),
            ),
            const SizedBox(height: 16),
          ],
          _PriorityTabs(
            controller: _tabs,
            groups: groups,
          ),
          const SizedBox(height: 16),
          SearchField(
            key: const Key('run-logins-search'),
            controller: _loginSearch,
            hint: l10n.searchLogins,
            onChanged: (value) => setState(() => _loginQuery = value),
          ),
          const SizedBox(height: 16),
          Text(
            loginQuery.isEmpty
                ? l10n.bandBody(activeBand)
                : l10n.searchLogins,
            style: Imoved.quiet.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 12),
          if (activeAccounts.isEmpty)
            Text(
              loginQuery.isEmpty ? l10n.bandEmpty : l10n.searchNoMatches,
              style: Imoved.label,
            )
          else
            SurfacePanel(
              key: const Key('run-logins-list'),
              padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 8, 8),
              child: CardScroll(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (loginQuery.isEmpty)
                      for (final account in activeAccounts)
                        _AccountRow(
                          account: account,
                          showUsername: activeBand == PriorityBand.disregard ||
                              activeBand == PriorityBand.optional,
                          onTap: () => widget.onOpen(account),
                          onRemove: widget.onRemoveAccount == null
                              ? null
                              : () => widget.onRemoveAccount!(account),
                          alreadyChanged: account.vaultAlreadyUpdated,
                          onAlreadyChanged: widget.onMarkAlreadyChanged == null
                              ? null
                              : (value) => widget.onMarkAlreadyChanged!(
                                    account,
                                    value,
                                  ),
                        )
                    else
                      for (final band in priorityBandsInOrder) ...[
                        if (activeAccounts.any(
                          (account) =>
                              priorityBand(account, run.oldEmail) == band,
                        )) ...[
                          Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              10,
                              10,
                              10,
                              4,
                            ),
                            child: Text(
                              '${l10n.bandTitle(band)}  ${activeAccounts.where((account) => priorityBand(account, run.oldEmail) == band).length}',
                              style: Imoved.label,
                            ),
                          ),
                          for (final account in activeAccounts)
                            if (priorityBand(account, run.oldEmail) == band)
                              _AccountRow(
                                account: account,
                                showUsername: true,
                                showBand: true,
                                oldEmail: run.oldEmail,
                                onTap: () => widget.onOpen(account),
                                onRemove: widget.onRemoveAccount == null
                                    ? null
                                    : () => widget.onRemoveAccount!(account),
                                alreadyChanged: account.vaultAlreadyUpdated,
                                onAlreadyChanged:
                                    widget.onMarkAlreadyChanged == null
                                        ? null
                                        : (value) =>
                                            widget.onMarkAlreadyChanged!(
                                              account,
                                              value,
                                            ),
                              ),
                        ],
                      ],
                  ],
                ),
              ),
            ),
          if (open && unrecorded && showVaultCoach) ...[
            const SizedBox(height: 28),
            vaultCoach,
          ],
        ],
        const SizedBox(height: 36),
        QuietButton(label: l10n.removeThisMove, onPressed: widget.onRemove),
      ],
    );

    final setupGuide = _surface == _RunSurface.setup;
    final peopleGuide = _surface == _RunSurface.people;
    final showGuide = open || run.accounts.isEmpty || setupGuide || peopleGuide;
    if (!showGuide) return work;

    return WorkspaceWithGuide(
      workspace: work,
      guide: WalkthroughPanel(
        title: setupGuide
            ? l10n.howSetupWorks
            : peopleGuide
                ? l10n.howTellPeopleWorks
                : l10n.howAMoveWorks,
        compact: peopleGuide || run.accounts.isNotEmpty,
        steps: setupGuide
            ? buildSetupWalkthrough(
                l10n: l10n,
                hasAccounts: run.accounts.isNotEmpty,
                bothInboxesConnected: mailboxCoversTarget(
                      widget.connectedMailboxEmails,
                      run.oldEmail,
                      oldEmail: run.oldEmail,
                      newEmail: run.newEmail,
                      aliases: run.mailboxAliases,
                    ) &&
                    mailboxCoversTarget(
                      widget.connectedMailboxEmails,
                      run.newEmail,
                      oldEmail: run.oldEmail,
                      newEmail: run.newEmail,
                      aliases: run.mailboxAliases,
                    ),
                mailRead: run.mailRead,
              )
            : peopleGuide
                ? buildPeopleWalkthrough(
                    l10n: l10n,
                    hasPeople: run.people.isNotEmpty,
                    hasNotified: run.people.any((person) => person.notified),
                  )
                : buildMoveWalkthrough(
                    l10n: l10n,
                    phase: moveGuidePhase(
                      hasAccounts: run.accounts.isNotEmpty,
                      hasUnrecorded: unrecorded,
                      hasMailSignals: mailSignals || run.mailRead,
                      hasVaultPending: vaultPending.isNotEmpty,
                    ),
                    hasAccounts: run.accounts.isNotEmpty,
                    hasMailSignals: mailSignals || run.mailRead,
                    hasUnrecorded: unrecorded,
                  ),
      ),
    );
  }
}

class _RunSurfaceSwitch extends StatelessWidget {
  const _RunSurfaceSwitch({
    required this.surface,
    required this.loginCount,
    required this.peopleCount,
    required this.onSelect,
  });

  final _RunSurface surface;
  final int loginCount;
  final int peopleCount;
  final ValueChanged<_RunSurface> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Flexible(
          child: _surfaceChip(
            key: const Key('run-surface-setup'),
            label: l10n.setupSurfaceTitle,
            selected: surface == _RunSurface.setup,
            onTap: () => onSelect(_RunSurface.setup),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: _surfaceChip(
            key: const Key('run-surface-logins'),
            label: '${l10n.peopleWorkTitle}  $loginCount',
            selected: surface == _RunSurface.logins,
            onTap: () => onSelect(_RunSurface.logins),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: _surfaceChip(
            key: const Key('run-surface-people'),
            label: '${l10n.peopleSurfaceTitle}  $peopleCount',
            selected: surface == _RunSurface.people,
            onTap: () => onSelect(_RunSurface.people),
          ),
        ),
      ],
    );
  }

  Widget _surfaceChip({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: Imoved.minTap,
      child: OutlinedButton(
        key: key,
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: selected ? Imoved.ink : Imoved.muted,
          side: BorderSide(color: selected ? Imoved.recorded : Imoved.line),
          backgroundColor: selected ? Imoved.hover : Colors.transparent,
        ),
        child: Text(label),
      ),
    );
  }
}

class _InboxConnectRow extends StatelessWidget {
  const _InboxConnectRow({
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

class _NeedSetupNote extends StatelessWidget {
  const _NeedSetupNote({
    required this.message,
    required this.onGoSetup,
  });

  final String message;
  final VoidCallback onGoSetup;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(message, style: Imoved.label),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: onGoSetup,
          child: Text(l10n.setupSurfaceTitle),
        ),
      ],
    );
  }
}

class _SetupPanel extends StatelessWidget {
  const _SetupPanel({
    required this.run,
    required this.mailboxConnected,
    required this.connectedMailboxEmails,
    required this.rankingBusy,
    required this.peopleBusy,
    required this.rankingNote,
    required this.peopleNote,
    required this.error,
    required this.note,
    required this.onImport,
    required this.onPickFile,
    required this.vaultKeepers,
    required this.selectedVaultKeeper,
    required this.onSelectVaultKeeper,
    required this.onRecheckVaultLink,
    required this.onInstallVaultCli,
    required this.onUnlockVaultHelp,
    required this.vaultBusy,
    required this.onPullFromVault,
    required this.onOpenSettings,
    required this.alreadyForwards,
    required this.onSetAlreadyForwards,
    required this.onSetMailboxAlias,
    required this.onReadMail,
    required this.onReadOutlook,
    required this.onOpenMailbox,
    required this.onGoLogins,
    required this.onGoPeople,
    this.onRestartSetup,
    this.workProgress,
  });

  final MigrationRun run;
  final bool mailboxConnected;
  final List<String> connectedMailboxEmails;
  final bool rankingBusy;
  final bool peopleBusy;
  final String? rankingNote;
  final String? peopleNote;
  final String? error;
  final String? note;
  final Future<void> Function(String csv) onImport;
  final Future<void> Function()? onPickFile;
  final List<VaultKeeperChoice> vaultKeepers;
  final VaultConnectorId? selectedVaultKeeper;
  final ValueChanged<VaultConnectorId>? onSelectVaultKeeper;
  final Future<void> Function()? onRecheckVaultLink;
  final Future<void> Function()? onInstallVaultCli;
  final Future<void> Function()? onUnlockVaultHelp;
  final bool vaultBusy;
  final Future<void> Function()? onPullFromVault;
  final VoidCallback? onOpenSettings;
  final bool? alreadyForwards;
  final ValueChanged<bool>? onSetAlreadyForwards;
  final void Function(String connectedEmail, String role)? onSetMailboxAlias;
  final Future<void> Function()? onReadMail;
  final Future<void> Function()? onReadOutlook;
  final VoidCallback? onOpenMailbox;
  final VoidCallback onGoLogins;
  final VoidCallback onGoPeople;
  final VoidCallback? onRestartSetup;
  final WorkTick? workProgress;

  bool get _busy => rankingBusy || peopleBusy;

  bool get _aliasPending => mailboxAliasPending(
        connected: connectedMailboxEmails,
        oldEmail: run.oldEmail,
        newEmail: run.newEmail,
        aliases: run.mailboxAliases,
      );

  bool get _canReadMail {
    if (onReadMail == null || _aliasPending) return false;
    final inMove = connectedMailboxEmails.any(
      (email) => mailboxParticipatesInMove(
        mailboxEmail: email,
        oldEmail: run.oldEmail,
        newEmail: run.newEmail,
        aliases: run.mailboxAliases,
      ),
    );
    return inMove || onReadOutlook != null;
  }

  bool _covers(String email) => mailboxCoversTarget(
        connectedMailboxEmails,
        email,
        oldEmail: run.oldEmail,
        newEmail: run.newEmail,
        aliases: run.mailboxAliases,
      );

  bool get _bothCovered => _covers(run.oldEmail) && _covers(run.newEmail);

  bool get _needsRankAgain =>
      run.mailRead &&
      run.accounts.isNotEmpty &&
      run.mailActivity.isEmpty &&
      !accountsHaveMailSignals(run.accounts);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      key: const Key('run-setup-surface'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.setupSurfaceBody, style: Imoved.quiet.copyWith(fontSize: 14)),
        const SizedBox(height: 16),
        Text(l10n.guideSetupStep1Title, style: Imoved.title.copyWith(fontSize: 20)),
        const SizedBox(height: 6),
        Text(l10n.guideSetupStep1Body, style: Imoved.quiet.copyWith(fontSize: 13)),
        if (run.accounts.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            l10n.setupStepLoginsDone(run.visibleAccounts.length),
            style: Imoved.label.copyWith(color: Imoved.recorded),
          ),
        ],
        const SizedBox(height: 12),
        ImportPanel(
          key: const Key('run-setup-import'),
          onImport: onImport,
          error: error,
          note: note,
          compact: false,
          onPickFile: onPickFile,
          vaultKeepers: vaultKeepers,
          selectedVaultKeeper: selectedVaultKeeper,
          onSelectVaultKeeper: onSelectVaultKeeper,
          onRecheckVaultLink: onRecheckVaultLink,
          onInstallVaultCli: onInstallVaultCli,
          onUnlockVaultHelp: onUnlockVaultHelp,
          vaultBusy: vaultBusy,
          onPullFromVault: onPullFromVault,
          onOpenSettings: onOpenSettings,
          workProgress: workProgress,
          lastImported: run.jobCompletedAt['importing'],
          lastVaultPull: run.jobCompletedAt['vaultPull'],
        ),
        const SizedBox(height: 16),
        SurfacePanel(
          key: const Key('run-priority-coach'),
          padding: const EdgeInsetsDirectional.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.guideSetupStep2Title,
                style: Imoved.title.copyWith(fontSize: 20),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.setupConnectBothBody,
                style: Imoved.quiet.copyWith(fontSize: 13),
              ),
              const SizedBox(height: 12),
              _InboxConnectRow(
                label: l10n.setupOldInbox(run.oldEmail),
                connected: _covers(run.oldEmail),
              ),
              const SizedBox(height: 6),
              _InboxConnectRow(
                label: l10n.setupNewInbox(run.newEmail),
                connected: _covers(run.newEmail),
              ),
              if (run.outlookEmails.isNotEmpty) ...[
                const SizedBox(height: 10),
                for (final email in run.outlookEmails)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(bottom: 4),
                    child: Text(
                      l10n.outlookDesktopConnected(email),
                      key: Key('setup-outlook-connected-$email'),
                      style: Imoved.label.copyWith(color: Imoved.recorded),
                    ),
                  ),
              ],
              if (!_bothCovered) ...[
                const SizedBox(height: 8),
                Text(l10n.setupNeedBothInboxes, style: Imoved.label),
              ],
              if (onSetMailboxAlias != null)
                for (final box in unmatchedConnectedMailboxes(
                  connected: connectedMailboxEmails,
                  oldEmail: run.oldEmail,
                  newEmail: run.newEmail,
                )) ...[
                  const SizedBox(height: 14),
                  MailboxAliasAsk(
                    connectedEmail: box,
                    oldEmail: run.oldEmail,
                    newEmail: run.newEmail,
                    value: run.mailboxAliases[box.trim().toLowerCase()],
                    onChanged: (role) => onSetMailboxAlias!(box, role),
                  ),
                ],
              if (onOpenMailbox != null && !_bothCovered) ...[
                const SizedBox(height: 14),
                OutlinedButton(
                  key: const Key('run-setup-connect-mailboxes'),
                  onPressed: onOpenMailbox,
                  child: Text(l10n.setupConnectBoth),
                ),
              ],
              if (_aliasPending) ...[
                const SizedBox(height: 8),
                Text(l10n.mailboxAliasNeedAnswer, style: Imoved.label),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        SurfacePanel(
          key: const Key('run-setup-read-card'),
          padding: const EdgeInsetsDirectional.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.guideSetupStep3Title,
                style: Imoved.title.copyWith(fontSize: 20),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.guideSetupStep3Body,
                style: Imoved.quiet.copyWith(fontSize: 13),
              ),
              if (onSetAlreadyForwards != null) ...[
                const SizedBox(height: 14),
                AlreadyForwardsAsk(
                  value: alreadyForwards,
                  onChanged: onSetAlreadyForwards!,
                  compact: true,
                  hideWhenAnswered: true,
                ),
              ],
              if (alreadyForwards == true || alreadyForwards == false) ...[
                const SizedBox(height: 10),
                Text(
                  alreadyForwards == true
                      ? l10n.forwardedMailWorking
                      : l10n.forwardedMailOff,
                  style: Imoved.quiet.copyWith(fontSize: 13),
                ),
              ],
              if (run.accounts.isEmpty) ...[
                const SizedBox(height: 10),
                Text(l10n.setupReadMailNeedLogins, style: Imoved.label),
              ],
              const SizedBox(height: 14),
              if (_busy) ...[
                CardWorkProgress(
                  progress: workProgress ??
                      WorkTick(
                        phase: alreadyForwards == true
                            ? WorkPhase.readingHeaders
                            : WorkPhase.readingMail,
                      ),
                  phases: const {
                    WorkPhase.readingMail,
                    WorkPhase.readingHeaders,
                    WorkPhase.readingOutlook,
                  },
                ),
                if (run.mailRead) ...[
                  const SizedBox(height: 10),
                  Text(l10n.setupMailRereading, style: Imoved.label),
                ],
              ] else ...[
                if (_canReadMail)
                  FilledButton(
                    key: const Key('run-setup-read-mail'),
                    onPressed: () => onReadMail!(),
                    child: Text(l10n.setupReadMail),
                  ),
                if (!mailboxConnected && onReadOutlook == null) ...[
                  const SizedBox(height: 8),
                  Text(l10n.setupNeedMailbox, style: Imoved.label),
                ],
              ],
              if (run.mailRead && !_busy) ...[
                const SizedBox(height: 10),
                Text(l10n.setupMailDone, style: Imoved.label),
                const SizedBox(height: 4),
                Text(
                  l10n.setupMailDoneHint,
                  style: Imoved.quiet.copyWith(fontSize: 13),
                ),
                LastCompletedLine(when: run.jobCompletedAt['mailRead']),
              ],
              if (run.mailRead && run.accounts.isEmpty) ...[
                const SizedBox(height: 10),
                Text(l10n.rankNeedLogins, style: Imoved.label),
              ],
              if (_needsRankAgain) ...[
                const SizedBox(height: 10),
                Text(l10n.rankAgainAfterLogins, style: Imoved.label),
              ],
              if (rankingNote != null) ...[
                const SizedBox(height: 10),
                Text(
                  rankingNote!,
                  style: Imoved.label.copyWith(
                    color: rankingNote == l10n.rankFailed
                        ? Imoved.warn
                        : Imoved.muted,
                  ),
                ),
              ],
              if (peopleNote != null) ...[
                const SizedBox(height: 10),
                Text(peopleNote!, style: Imoved.label),
              ],
            ],
          ),
        ),
        if (run.mailRead && !_busy) ...[
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (run.accounts.isNotEmpty && run.mailRead)
                FilledButton(
                  key: const Key('run-setup-go-logins'),
                  onPressed: onGoLogins,
                  child: Text(l10n.setupGoLogins),
                ),
              if (run.mailRead)
                OutlinedButton(
                  key: const Key('run-setup-go-people'),
                  onPressed: onGoPeople,
                  child: Text(l10n.setupGoPeople),
                ),
            ],
          ),
        ],
        if (onRestartSetup != null) ...[
          const SizedBox(height: 16),
          QuietButton(
            key: const Key('run-setup-restart'),
            label: l10n.restartSetup,
            onPressed: onRestartSetup!,
          ),
        ],
      ],
    );
  }
}

class _PeoplePanel extends StatefulWidget {
  const _PeoplePanel({
    required this.people,
    required this.mailRead,
    required this.sourceEmails,
    required this.notifyBusy,
    required this.note,
    required this.canSend,
    required     this.onNotify,
    this.onRemovePerson,
    required     this.onGoSetup,
    this.workProgress,
    this.lastNotify,
  });

  final List<HumanSender> people;
  final bool mailRead;
  final List<String> sourceEmails;
  final bool notifyBusy;
  final String? note;
  final bool canSend;
  final Future<void> Function(HumanSender person)? onNotify;
  final ValueChanged<HumanSender>? onRemovePerson;
  final VoidCallback onGoSetup;
  final WorkTick? workProgress;
  final DateTime? lastNotify;

  @override
  State<_PeoplePanel> createState() => _PeoplePanelState();
}

class _PeoplePanelState extends State<_PeoplePanel> {
  final _search = TextEditingController();
  var _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final people = widget.people;
    final mailRead = widget.mailRead;
    final sourceEmails = widget.sourceEmails;
    final notifyBusy = widget.notifyBusy;
    final note = widget.note;
    final canSend = widget.canSend;
    final onNotify = widget.onNotify;
    final onGoSetup = widget.onGoSetup;
    final query = _query.trim().toLowerCase();
    final visible = [
      for (final person in people)
        if (query.isEmpty ||
            person.displayName.toLowerCase().contains(query) ||
            person.email.toLowerCase().contains(query))
          person,
    ];
    return Column(
      key: const Key('run-people-surface'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SurfacePanel(
          padding: const EdgeInsetsDirectional.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.peopleSurfaceBody, style: Imoved.quiet.copyWith(fontSize: 14)),
              if (sourceEmails.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  sourceEmails.length == 1
                      ? l10n.peopleSourceFrom(sourceEmails.single)
                      : l10n.peopleSourceFromMany(sourceEmails.join(', ')),
                  style: Imoved.label,
                ),
              ],
              if (!mailRead) ...[
                const SizedBox(height: 12),
                Text(l10n.peopleNeedSetup, style: Imoved.label),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: onGoSetup,
                  child: Text(l10n.setupSurfaceTitle),
                ),
              ],
              if (!canSend) ...[
                const SizedBox(height: 10),
                Text(l10n.peopleNeedMailbox, style: Imoved.label),
              ],
              if (note != null) ...[
                const SizedBox(height: 10),
                Text(note, style: Imoved.label),
              ],
              CardWorkProgress(
                progress: widget.workProgress,
                phases: const {WorkPhase.notify},
              ),
              LastCompletedLine(
                when: widget.lastNotify,
                busy: widget.notifyBusy,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (people.isNotEmpty) ...[
          SearchField(
            key: const Key('run-people-search'),
            controller: _search,
            hint: l10n.searchPeople,
            onChanged: (value) => setState(() => _query = value),
          ),
          const SizedBox(height: 16),
        ],
        if (people.isEmpty)
          Text(
            mailRead ? l10n.peopleNone : l10n.peopleNeedSetup,
            style: Imoved.label,
          )
        else if (visible.isEmpty)
          Text(l10n.searchNoMatches, style: Imoved.label)
        else
          SurfacePanel(
            key: const Key('run-people-list'),
            padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CardScroll(
                  child: Column(
                    children: [
                      for (final person in visible)
                        _PersonRow(
                          person: person,
                          high: humanImportance(person, now) ==
                              HumanImportance.high,
                          notifyBusy: notifyBusy,
                          onNotify: person.notified || onNotify == null
                              ? null
                              : () => onNotify(person),
                          onRemove: widget.onRemovePerson == null
                              ? null
                              : () => widget.onRemovePerson!(person),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.person,
    required this.high,
    required this.notifyBusy,
    required this.onNotify,
    this.onRemove,
  });

  final HumanSender person;
  final bool high;
  final bool notifyBusy;
  final Future<void> Function()? onNotify;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 8),
      child: Material(
        color: Imoved.elevated,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Imoved.minTap),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        person.displayName,
                        style: Imoved.body.copyWith(fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${person.email}  ·  ${person.messageCount}',
                        style: Imoved.quiet.copyWith(fontSize: 13),
                      ),
                    ],
                  ),
                ),
                if (high)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 10),
                    child: Text(l10n.peopleHigh, style: Imoved.label),
                  ),
                if (person.notified)
                  Text(
                    l10n.peopleNotified,
                    style: Imoved.label.copyWith(color: Imoved.recorded),
                  )
                else
                  SelectionContainer.disabled(
                    child: TextButton(
                      key: Key('run-people-notify-${person.email}'),
                      onPressed: onNotify == null || notifyBusy
                          ? null
                          : () => onNotify!(),
                      child: Text(l10n.peopleNotify),
                    ),
                  ),
                if (onRemove != null)
                  RemoveCircleButton(
                    buttonKey: Key('remove-person-${person.email}'),
                    tooltip: l10n.removeThisPerson,
                    onPressed: onRemove!,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PriorityTabs extends StatelessWidget {
  const _PriorityTabs({
    required this.controller,
    required this.groups,
  });

  final TabController controller;
  final Map<PriorityBand, List<AccountItem>> groups;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Imoved.line)),
      ),
      child: TabBar(
        controller: controller,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        labelColor: Imoved.ink,
        unselectedLabelColor: Imoved.muted,
        indicatorColor: Imoved.recorded,
        indicatorWeight: 2.5,
        labelStyle: Imoved.body.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: Imoved.body.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        labelPadding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
        tabs: [
          for (final band in priorityBandsInOrder)
            Tab(
              height: Imoved.minTap,
              text: '${l10n.bandTitle(band)}  ${groups[band]!.length}',
            ),
        ],
      ),
    );
  }
}

class _VaultExportCoach extends StatelessWidget {
  const _VaultExportCoach({
    super.key,
    required this.count,
    this.busy = false,
    this.keepers = const [],
    this.selectedKeeper,
    this.onSelectKeeper,
    this.onUpdateInVault,
    this.onRecheckVaultLink,
    this.onInstallVaultCli,
    this.onUnlockVaultHelp,
    this.onCreateImport,
    this.onExportChecklist,
    this.note,
    this.workProgress,
    this.lastCompleted,
  });

  final int count;
  final bool busy;
  final List<VaultKeeperChoice> keepers;
  final VaultConnectorId? selectedKeeper;
  final ValueChanged<VaultConnectorId>? onSelectKeeper;
  final Future<void> Function()? onUpdateInVault;
  final Future<void> Function()? onRecheckVaultLink;
  final Future<void> Function()? onInstallVaultCli;
  final Future<void> Function()? onUnlockVaultHelp;
  final Future<void> Function()? onCreateImport;
  final Future<void> Function()? onExportChecklist;
  final String? note;
  final WorkTick? workProgress;
  final DateTime? lastCompleted;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
    final pendingUpdates = count > 0;
    final canDirect = selected != null &&
        selected.writeKind == VaultWriteKind.direct &&
        linkState == VaultLinkState.ready &&
        onUpdateInVault != null &&
        pendingUpdates;

    return VaultConnectionPanel(
      keepers: keepers,
      selectedKeeper: selectedKeeper,
      onSelectKeeper: onSelectKeeper,
      onRecheckVaultLink: onRecheckVaultLink,
      onInstallVaultCli: onInstallVaultCli,
      onUnlockVaultHelp: onUnlockVaultHelp,
      busy: busy,
      workProgress: workProgress,
      lastCompleted: lastCompleted,
      title: pendingUpdates ? l10n.vaultUpdateTitle : l10n.vaultConnectTitle,
      body: pendingUpdates ? l10n.vaultUpdateBody : l10n.vaultConnectBody,
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (canDirect) ...[
            Text(l10n.vaultUpdateRecommended, style: Imoved.label),
            const SizedBox(height: 8),
            if (busy)
              Text(
                l10n.vaultUpdateDirectBusy(keeperTitle),
                style: Imoved.body,
              )
            else
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton(
                  onPressed: () => onUpdateInVault!(),
                  child: Text(
                    '${l10n.vaultUpdateDirect(keeperTitle)} ($count)',
                  ),
                ),
              ),
          ],
          if (pendingUpdates && onCreateImport != null) ...[
            const SizedBox(height: 12),
            Text(
              canDirect
                  ? l10n.vaultUpdateIfUnavailable
                  : l10n.vaultUpdateRecommended,
              style: Imoved.label,
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: busy ? null : () => onCreateImport!(),
              child: Text(l10n.vaultImportReady),
            ),
          ],
          if (pendingUpdates && onExportChecklist != null) ...[
            const SizedBox(height: 12),
            Text(l10n.vaultUpdateLastResortLabel, style: Imoved.label),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => onExportChecklist!(),
              child: Text(l10n.vaultChecklistFallback),
            ),
          ],
          if (note != null) ...[
            const SizedBox(height: 10),
            Text(note!, style: Imoved.label),
          ],
        ],
      ),
    );
  }
}

class _NextStepPanel extends StatelessWidget {
  const _NextStepPanel({
    required this.next,
    required this.websiteNext,
    required this.pendingProviders,
    required this.onContinue,
    required this.onContinueSites,
  });

  final AccountItem? next;
  final AccountItem? websiteNext;
  final int pendingProviders;
  final VoidCallback? onContinue;
  final VoidCallback? onContinueSites;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final preferProvider = pendingProviders > 0 &&
        next != null &&
        next!.changeChannel == ChangeChannel.email;
    return SurfacePanel(
      key: const Key('run-next-step'),
      accent: const Color(0xFF3A3226),
      padding: const EdgeInsetsDirectional.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Imoved.recorded,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.whatNextTitle,
                  style: Imoved.title.copyWith(fontSize: 20),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            next == null
                ? l10n.allCaughtUp
                : preferProvider
                    ? l10n.whatNextProviderBody
                    : l10n.whatNextBody,
            style: Imoved.quiet.copyWith(fontSize: 14),
          ),
          if (next != null && onContinue != null) ...[
            const SizedBox(height: 18),
            FilledButton(
              key: const Key('continue-next-account'),
              onPressed: onContinue,
              child: Text(l10n.continueWithAccount(next!.name)),
            ),
          ],
          if (preferProvider &&
              websiteNext != null &&
              onContinueSites != null) ...[
            const SizedBox(height: 10),
            OutlinedButton(
              key: const Key('continue-website-account'),
              onPressed: onContinueSites,
              child: Text(l10n.continueWithSites),
            ),
          ],
          if (next != null) ...[
            const SizedBox(height: 12),
            Text(l10n.tapRowToOpen, style: Imoved.label),
          ],
        ],
      ),
    );
  }
}

class _ProviderAskPanel extends StatefulWidget {
  const _ProviderAskPanel({
    required this.accounts,
    required this.oldEmail,
    required this.newEmail,
    required this.busy,
    required this.note,
    required this.canSend,
    required this.aiConfigured,
    required this.onFind,
    required this.onDraft,
    required this.onSend,
    required     this.onOpen,
    this.workProgress,
    this.lastFind,
    this.lastSend,
  });

  final List<AccountItem> accounts;
  final String oldEmail;
  final String newEmail;
  final bool busy;
  final String? note;
  final bool canSend;
  final bool aiConfigured;
  final Future<void> Function()? onFind;
  final Future<void> Function(List<AccountItem> selected)? onDraft;
  final Future<void> Function(List<AccountItem> selected)? onSend;
  final ValueChanged<AccountItem> onOpen;
  final WorkTick? workProgress;
  final DateTime? lastFind;
  final DateTime? lastSend;

  @override
  State<_ProviderAskPanel> createState() => _ProviderAskPanelState();
}

class _ProviderAskPanelState extends State<_ProviderAskPanel> {
  final _selected = <String>{};
  final _search = TextEditingController();
  var _query = '';

  List<AccountItem> get _pending => pendingProviderAccounts(widget.accounts);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _selected.addAll(_pending.map((account) => account.id));
  }

  @override
  void didUpdateWidget(covariant _ProviderAskPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final live = {for (final account in _pending) account.id};
    _selected.removeWhere((id) => !live.contains(id));
    if (_selected.isEmpty && live.isNotEmpty) {
      _selected.addAll(live);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pending = _pending;
    final query = _query.trim().toLowerCase();
    final visible = [
      for (final account in pending)
        if (query.isEmpty ||
            account.name.toLowerCase().contains(query) ||
            account.host.toLowerCase().contains(query) ||
            resolvedSupportEmail(
              account,
              oldEmail: widget.oldEmail,
              newEmail: widget.newEmail,
            ).toLowerCase().contains(query))
          account,
    ];
    final chosen = [
      for (final account in pending)
        if (_selected.contains(account.id)) account,
    ];
    return SurfacePanel(
      key: const Key('run-provider-ask'),
      padding: const EdgeInsetsDirectional.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.providerAskTitle, style: Imoved.title.copyWith(fontSize: 20)),
          const SizedBox(height: 8),
          Text(l10n.providerAskBody, style: Imoved.quiet.copyWith(fontSize: 13)),
          const SizedBox(height: 12),
          CardWorkProgress(
            progress: widget.workProgress,
            phases: const {
              WorkPhase.playbookLookup,
              WorkPhase.researchingProviders,
              WorkPhase.sending,
            },
          ),
          LastCompletedLine(
            when: widget.lastFind,
            busy: widget.busy,
            label: l10n.providerAskFind,
          ),
          LastCompletedLine(
            when: widget.lastSend,
            busy: widget.busy,
            label: l10n.providerAskSend,
          ),
          if (widget.busy && widget.workProgress == null)
            Text(l10n.providerAskFinding, style: Imoved.label)
          else if (!widget.busy && widget.onFind != null)
            OutlinedButton(
              key: const Key('provider-ask-find'),
              onPressed: widget.onFind,
              child: Text(l10n.providerAskFind),
            ),
          if (!widget.aiConfigured) ...[
            const SizedBox(height: 8),
            Text(l10n.providerAskNeedAi, style: Imoved.label),
          ],
          if (pending.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(l10n.providerAskFound(pending.length), style: Imoved.label),
            const SizedBox(height: 6),
            Text(
              l10n.providerAskChecked(chosen.length, pending.length),
              key: const Key('provider-ask-checked'),
              style: Imoved.label,
            ),
            const SizedBox(height: 8),
            SearchField(
              key: const Key('provider-ask-search'),
              controller: _search,
              hint: l10n.searchProviders,
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                key: const Key('provider-ask-toggle-all'),
                onPressed: visible.isEmpty
                    ? null
                    : () {
                        final allSelected = visible.every(
                          (account) => _selected.contains(account.id),
                        );
                        setState(() {
                          if (allSelected) {
                            for (final account in visible) {
                              _selected.remove(account.id);
                            }
                          } else {
                            for (final account in visible) {
                              _selected.add(account.id);
                            }
                          }
                        });
                      },
                child: Text(
                  visible.isNotEmpty &&
                          visible.every(
                            (account) => _selected.contains(account.id),
                          )
                      ? l10n.providerAskDeselectAll
                      : l10n.providerAskAll,
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (visible.isEmpty)
              Text(l10n.searchNoMatches, style: Imoved.label)
            else
              CardScroll(
                key: const Key('provider-ask-list'),
                child: Column(
                  children: [
                    for (final account in visible)
                      Padding(
                        key: Key('provider-ask-${account.id}'),
                        padding: const EdgeInsetsDirectional.only(bottom: 4),
                        child: Row(
                          children: [
                            Checkbox(
                              value: _selected.contains(account.id),
                              onChanged: (on) {
                                setState(() {
                                  if (on == true) {
                                    _selected.add(account.id);
                                  } else {
                                    _selected.remove(account.id);
                                  }
                                });
                              },
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: InkWell(
                                onTap: () => widget.onOpen(account),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      account.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Imoved.body,
                                    ),
                                    Text(
                                      resolvedSupportEmail(
                                        account,
                                        oldEmail: widget.oldEmail,
                                        newEmail: widget.newEmail,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Imoved.label,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  key: const Key('provider-ask-draft'),
                  onPressed: widget.onDraft == null || chosen.isEmpty
                      ? null
                      : () => widget.onDraft!(chosen),
                  child: Text(l10n.providerAskDraft),
                ),
                FilledButton(
                  key: const Key('provider-ask-send'),
                  onPressed: widget.onSend == null ||
                          chosen.isEmpty ||
                          !widget.canSend
                      ? null
                      : () => widget.onSend!(chosen),
                  child: Text(l10n.providerAskSend),
                ),
              ],
            ),
            if (!widget.canSend) ...[
              const SizedBox(height: 8),
              Text(l10n.providerAskNeedMailbox, style: Imoved.label),
            ],
          ] else if (widget.accounts.any(
            (account) => account.changeChannel != ChangeChannel.unknown,
          )) ...[
            const SizedBox(height: 8),
            Text(l10n.providerAskNone, style: Imoved.label),
          ],
          if (widget.note != null) ...[
            const SizedBox(height: 8),
            Text(widget.note!, style: Imoved.label),
          ],
        ],
      ),
    );
  }
}

class _AccountRow extends StatefulWidget {
  const _AccountRow({
    required this.account,
    required this.showUsername,
    required this.onTap,
    this.showBand = false,
    this.oldEmail = '',
    this.onRemove,
    this.alreadyChanged = false,
    this.onAlreadyChanged,
  });

  final AccountItem account;
  final bool showUsername;
  final bool showBand;
  final String oldEmail;
  final VoidCallback onTap;
  final VoidCallback? onRemove;
  final bool alreadyChanged;
  final ValueChanged<bool>? onAlreadyChanged;

  @override
  State<_AccountRow> createState() => _AccountRowState();
}

class _AccountRowState extends State<_AccountRow> {
  var _hover = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final recorded = widget.account.outcome != Outcome.unset;
    final second = widget.showUsername && widget.account.username.isNotEmpty
        ? '${widget.account.host}  ·  ${widget.account.username}'
        : widget.account.host;
    final hints = <String>[];
    if (widget.account.changeChannel == ChangeChannel.email) {
      hints.add(l10n.providerAskBadge);
    }
    if (widget.account.mailHits > 0) hints.add(l10n.mailHitLabel);
    if (widget.account.lastUsed != null) {
      hints.add(l10n.lastUsedLabel(formatDay(widget.account.lastUsed!, locale)));
    }
    if (widget.showBand && widget.oldEmail.isNotEmpty) {
      hints.add(l10n.bandTitle(priorityBand(widget.account, widget.oldEmail)));
    }
    final chevron = Directionality.of(context) == TextDirection.rtl
        ? Icons.chevron_left_rounded
        : Icons.chevron_right_rounded;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: Material(
        color: _hover ? Imoved.hover : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 10,
            vertical: 14,
          ),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  key: Key('account-${widget.account.id}'),
                  onTap: widget.onTap,
                  borderRadius: BorderRadius.circular(10),
                  hoverColor: Colors.transparent,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.account.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Imoved.body.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Imoved.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        second,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Imoved.label,
                      ),
                      if (hints.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          hints.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Imoved.label.copyWith(color: Imoved.recorded),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              if (widget.onAlreadyChanged != null)
                Tooltip(
                  message: l10n.alreadyChanged,
                  child: Checkbox(
                    key: Key('already-changed-${widget.account.id}'),
                    value: widget.alreadyChanged,
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onChanged: (value) {
                      if (value == null) return;
                      widget.onAlreadyChanged!(value);
                    },
                  ),
                ),
              Text(
                widget.account.outcome.listLabel(l10n),
                style: Imoved.body.copyWith(
                  fontSize: 13,
                  color: recorded ? Imoved.recorded : Imoved.muted,
                  fontWeight: recorded ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
              if (widget.onRemove != null) ...[
                const SizedBox(width: 4),
                RemoveCircleButton(
                  buttonKey: Key('remove-login-${widget.account.id}'),
                  tooltip: l10n.removeThisLogin,
                  onPressed: widget.onRemove!,
                ),
              ],
              const SizedBox(width: 6),
              Icon(
                chevron,
                size: 20,
                color: _hover ? Imoved.ink : Imoved.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ImportPanel extends StatefulWidget {
  const ImportPanel({
    super.key,
    required this.onImport,
    required this.error,
    required this.note,
    this.compact = false,
    this.onPickFile,
    this.vaultKeepers = const [],
    this.selectedVaultKeeper,
    this.onSelectVaultKeeper,
    this.onRecheckVaultLink,
    this.onInstallVaultCli,
    this.onUnlockVaultHelp,
    this.vaultBusy = false,
    this.onPullFromVault,
    this.onOpenSettings,
    this.workProgress,
    this.lastImported,
    this.lastVaultPull,
  });

  final Future<void> Function(String csv) onImport;
  final String? error;
  final String? note;
  final bool compact;
  final Future<void> Function()? onPickFile;
  final List<VaultKeeperChoice> vaultKeepers;
  final VaultConnectorId? selectedVaultKeeper;
  final ValueChanged<VaultConnectorId>? onSelectVaultKeeper;
  final Future<void> Function()? onRecheckVaultLink;
  final Future<void> Function()? onInstallVaultCli;
  final Future<void> Function()? onUnlockVaultHelp;
  final bool vaultBusy;
  final Future<void> Function()? onPullFromVault;
  final VoidCallback? onOpenSettings;
  final WorkTick? workProgress;
  final DateTime? lastImported;
  final DateTime? lastVaultPull;

  @override
  State<ImportPanel> createState() => _ImportPanelState();
}

class _ImportPanelState extends State<ImportPanel> {
  final _csv = TextEditingController();
  var _busy = false;
  var _dragging = false;
  var _csvOpen = false;

  @override
  void initState() {
    super.initState();
    _csv.addListener(() => setState(() {}));
    _csvOpen = widget.compact;
  }

  @override
  void dispose() {
    _csv.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    setState(() => _busy = true);
    try {
      await widget.onImport(_csv.text);
      _csv.clear();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _onDrop(DropDoneDetails detail) async {
    if (_busy || detail.files.isEmpty) return;
    DropItem? match;
    for (final file in detail.files) {
      if (file.name.toLowerCase().endsWith('.csv')) {
        match = file;
        break;
      }
    }
    match ??= detail.files.first;
    setState(() => _busy = true);
    try {
      final contents = await match.readAsString();
      await widget.onImport(contents);
    } catch (_) {
      // Parent maps parse failures; unreadable drops surface as CSV errors.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    VaultKeeperChoice? selected;
    for (final keeper in widget.vaultKeepers) {
      if (keeper.id == widget.selectedVaultKeeper) {
        selected = keeper;
        break;
      }
    }
    selected ??=
        widget.vaultKeepers.isEmpty ? null : widget.vaultKeepers.first;
    final canPull = !widget.compact &&
        selected != null &&
        selected.canPullInventory &&
        widget.onPullFromVault != null;
    final keeperTitle = selected == null
        ? l10n.vaultKeeperTitle('vaultKeeperOnePassword')
        : l10n.vaultKeeperTitle(selected.titleKey);
    final showCsv = widget.compact || _csvOpen || !canPull;
    final csvBlock = <Widget>[
      Text(l10n.dropCsvHint, style: Imoved.label),
      const SizedBox(height: 16),
      TextField(
        key: const Key('csv-paste'),
        controller: _csv,
        minLines: 4,
        maxLines: 8,
        scrollPadding: const EdgeInsets.all(80),
        style: Imoved.body.copyWith(fontSize: 13, height: 1.4, color: Imoved.ink),
        decoration: InputDecoration(hintText: l10n.csvHint),
      ),
      const SizedBox(height: 14),
      FilledButton(
        key: const Key('choose-csv'),
        onPressed: _busy || _csv.text.trim().isEmpty ? null : _import,
        child: Text(_busy ? l10n.reading : l10n.importTheseLogins),
      ),
      if (widget.onPickFile != null) ...[
        const SizedBox(height: 10),
        OutlinedButton(
          key: const Key('pick-csv-file'),
          onPressed: _busy
              ? null
              : () async {
                  setState(() => _busy = true);
                  try {
                    await widget.onPickFile!();
                  } finally {
                    if (mounted) setState(() => _busy = false);
                  }
                },
          child: Text(l10n.chooseCsvFile),
        ),
      ],
    ];
    Widget panel = AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      width: double.infinity,
      padding: EdgeInsetsDirectional.all(widget.compact ? 16 : 22),
      decoration: BoxDecoration(
        color: _dragging ? Imoved.hover : Imoved.elevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _dragging ? Imoved.ink : Imoved.line,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x44000000),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.compact ? l10n.addAnotherExport : l10n.bringInLogins,
            style: widget.compact
                ? Imoved.body.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Imoved.ink,
                  )
                : Imoved.title.copyWith(fontSize: 22),
          ),
          if (!widget.compact) ...[
            const SizedBox(height: 10),
            Text(l10n.bringInLoginsBody, style: Imoved.quiet),
          ],
          if (_busy) ...[
            const SizedBox(height: 12),
            CardWorkProgress(
              progress: widget.workProgress ??
                  const WorkTick(phase: WorkPhase.importing),
              phases: const {WorkPhase.importing},
            ),
          ] else
            LastCompletedLine(
              when: widget.lastImported,
              busy: _busy || widget.vaultBusy,
            ),
          if (!widget.compact && widget.vaultKeepers.isNotEmpty) ...[
            const SizedBox(height: 16),
            VaultConnectionPanel(
              keepers: widget.vaultKeepers,
              selectedKeeper: widget.selectedVaultKeeper,
              onSelectKeeper: widget.onSelectVaultKeeper,
              onRecheckVaultLink: widget.onRecheckVaultLink,
              onInstallVaultCli: widget.onInstallVaultCli,
              onUnlockVaultHelp: widget.onUnlockVaultHelp,
              busy: widget.vaultBusy || _busy,
              workProgress: widget.workProgress,
              lastCompleted: widget.lastVaultPull,
              footer: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.vaultBusy && widget.workProgress == null) ...[
                    Text(
                      l10n.vaultBringInFromBusy(keeperTitle),
                      style: Imoved.label,
                    ),
                    const SizedBox(height: 8),
                  ] else if (canPull && !widget.vaultBusy)
                    FilledButton(
                      key: const Key('pull-from-vault'),
                      onPressed: widget.vaultBusy || _busy
                          ? null
                          : () => widget.onPullFromVault!(),
                      child: Text(l10n.vaultBringInFrom(keeperTitle)),
                    ),
                  if (widget.onOpenSettings != null) ...[
                    const SizedBox(height: 8),
                    QuietButton(
                      label: l10n.settings,
                      onPressed: widget.onOpenSettings!,
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (!widget.compact && canPull && !showCsv) ...[
            const SizedBox(height: 16),
            QuietButton(
              label: l10n.vaultCsvFallback,
              onPressed: () => setState(() => _csvOpen = true),
            ),
          ],
          if (showCsv) ...[
            const SizedBox(height: 16),
            if (!widget.compact)
              Text(l10n.vaultCsvFallback, style: Imoved.label),
            if (!widget.compact) const SizedBox(height: 8),
            ...csvBlock,
          ],
          if (widget.note != null) ...[
            const SizedBox(height: 12),
            Text(widget.note!, style: Imoved.quiet),
          ],
          if (widget.error != null) ...[
            const SizedBox(height: 12),
            Text(
              widget.error!,
              style: Imoved.quiet.copyWith(color: Imoved.warn),
            ),
          ],
        ],
      ),
    );
    if (!isMobileHost) {
      panel = DropTarget(
        onDragEntered: (_) => setState(() => _dragging = true),
        onDragExited: (_) => setState(() => _dragging = false),
        onDragDone: (detail) async {
          setState(() => _dragging = false);
          await _onDrop(detail);
        },
        child: panel,
      );
    }
    return panel;
  }
}
