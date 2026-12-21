import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:ive_moved/platform/host.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/mail/human_senders.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/priority.dart';
import 'package:ive_moved/theme.dart';
import 'package:ive_moved/vault/connector.dart';
import 'package:ive_moved/vault/setup.dart';
import 'package:ive_moved/vault_update.dart';
import 'package:ive_moved/walkthrough.dart';
import 'package:ive_moved/widgets.dart';
import 'package:ive_moved/widgets/vault_connection_panel.dart';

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
    this.onPickFile,
    this.mailboxConnected = false,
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
    this.onFindPeople,
    this.onFindPeopleFromOutlook,
    this.onNotifyPerson,
    this.peopleBusy = false,
    this.peopleNote,
    this.canSendNotices = false,
  });

  final MigrationRun run;
  final DateTime today;
  final String? note;
  final String? error;
  final Future<void> Function(String csv) onImport;
  final ValueChanged<AccountItem> onOpen;
  final VoidCallback onRemove;
  final Future<void> Function()? onPickFile;
  final bool mailboxConnected;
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
  final Future<void> Function()? onFindPeople;
  final Future<void> Function()? onFindPeopleFromOutlook;
  final Future<void> Function(HumanSender person)? onNotifyPerson;
  final bool peopleBusy;
  final String? peopleNote;
  final bool canSendNotices;

  Future<void> Function()? get _updateVault =>
      onUpdateInVault ?? onUpdateIn1Password;
  bool get _vaultBusy => vaultUpdateBusy || onePasswordBusy || vaultSetupBusy;

  @override
  State<RunPage> createState() => _RunPageState();
}

enum _RunSurface { logins, people }

class _RunPageState extends State<RunPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  var _surface = _RunSurface.logins;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: priorityBandsInOrder.length, vsync: this);
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _selectBestTab());
  }

  @override
  void didUpdateWidget(RunPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.run.id != widget.run.id ||
        oldWidget.run.accounts.length != widget.run.accounts.length ||
        oldWidget.rankingNote != widget.rankingNote) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _selectBestTab());
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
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
        if (account.outcome == Outcome.unset) return account;
      }
    }
    return null;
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
    final activeAccounts = groups[activeBand]!;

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
        if (run.accounts.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            l10n.progressSummary(run.recordedCount, run.accounts.length),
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
    );

    final work = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header,
        const SizedBox(height: 24),
        _RunSurfaceSwitch(
          surface: _surface,
          loginCount: run.accounts.length,
          peopleCount: run.people.length,
          onSelect: (next) => setState(() => _surface = next),
        ),
        const SizedBox(height: 20),
        if (_surface == _RunSurface.people)
          _PeoplePanel(
            people: run.people,
            mailboxConnected: widget.mailboxConnected,
            busy: widget.peopleBusy,
            note: widget.peopleNote,
            canSend: widget.canSendNotices,
            onFind: widget.onFindPeople,
            onFindFromOutlook: widget.onFindPeopleFromOutlook,
            onOpenMailbox: widget.onOpenMailbox,
            onNotify: widget.onNotifyPerson,
          )
        else if (run.accounts.isEmpty)
          ImportPanel(
            onImport: widget.onImport,
            error: widget.error,
            note: widget.note,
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
          )
        else ...[
          if (open) ...[
            if (unrecorded) ...[
              _PriorityCoach(
                mailboxConnected: widget.mailboxConnected,
                rankingBusy: widget.rankingBusy,
                rankingNote: widget.rankingNote,
                onRank: widget.onRankFromMailbox,
                onRankFromOutlook: widget.onRankFromOutlookDesktop,
                onOpenMailbox: widget.onOpenMailbox,
              ),
              const SizedBox(height: 16),
            ],
            _NextStepPanel(
              next: next,
              onContinue: next == null ? null : () => widget.onOpen(next),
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
          Text(
            l10n.bandBody(activeBand),
            style: Imoved.quiet.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 12),
          if (activeAccounts.isEmpty)
            Text(l10n.bandEmpty, style: Imoved.label)
          else
            for (final account in activeAccounts)
              _AccountRow(
                account: account,
                showUsername: activeBand == PriorityBand.disregard ||
                    activeBand == PriorityBand.optional,
                onTap: () => widget.onOpen(account),
              ),
          if (open && unrecorded && showVaultCoach) ...[
            const SizedBox(height: 28),
            vaultCoach,
          ],
          if (open && !unrecorded) ...[
            const SizedBox(height: 28),
            _PriorityCoach(
              mailboxConnected: widget.mailboxConnected,
              rankingBusy: widget.rankingBusy,
              rankingNote: widget.rankingNote,
              onRank: widget.onRankFromMailbox,
              onRankFromOutlook: widget.onRankFromOutlookDesktop,
              onOpenMailbox: widget.onOpenMailbox,
            ),
          ],
          const SizedBox(height: 28),
          _CollapsedImport(
            onImport: widget.onImport,
            onPickFile: widget.onPickFile,
            onPullFromVault: widget.onPullFromVault,
            vaultPullBusy: widget.vaultPullBusy,
            selectedKeeper: widget.selectedVaultKeeper,
            keepers: widget.vaultKeepers,
          ),
        ],
        const SizedBox(height: 36),
        QuietButton(label: l10n.removeThisMove, onPressed: widget.onRemove),
      ],
    );

    final showGuide = open || run.accounts.isEmpty;
    if (!showGuide) return work;

    return WorkspaceWithGuide(
      workspace: work,
      guide: WalkthroughPanel(
        title: l10n.howAMoveWorks,
        compact: run.accounts.isNotEmpty,
        steps: buildMoveWalkthrough(
          l10n: l10n,
          phase: moveGuidePhase(
            hasAccounts: run.accounts.isNotEmpty,
            hasUnrecorded: unrecorded,
            hasMailSignals: mailSignals,
            hasVaultPending: vaultPending.isNotEmpty,
          ),
          hasAccounts: run.accounts.isNotEmpty,
          hasMailSignals: mailSignals,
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

class _PeoplePanel extends StatelessWidget {
  const _PeoplePanel({
    required this.people,
    required this.mailboxConnected,
    required this.busy,
    required this.note,
    required this.canSend,
    required this.onFind,
    required this.onFindFromOutlook,
    required this.onOpenMailbox,
    required this.onNotify,
  });

  final List<HumanSender> people;
  final bool mailboxConnected;
  final bool busy;
  final String? note;
  final bool canSend;
  final Future<void> Function()? onFind;
  final Future<void> Function()? onFindFromOutlook;
  final VoidCallback? onOpenMailbox;
  final Future<void> Function(HumanSender person)? onNotify;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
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
              const SizedBox(height: 14),
              if (busy)
                Text(l10n.peopleFinding, style: Imoved.label)
              else ...[
                if (mailboxConnected && onFind != null)
                  OutlinedButton(
                    onPressed: () => onFind!(),
                    child: Text(l10n.peopleFind),
                  )
                else if (onOpenMailbox != null)
                  OutlinedButton(
                    onPressed: onOpenMailbox,
                    child: Text(l10n.connectMailboxToRank),
                  ),
                if (onFindFromOutlook != null) ...[
                  if (mailboxConnected || onOpenMailbox != null)
                    const SizedBox(height: 8),
                  OutlinedButton(
                    key: const Key('run-people-outlook'),
                    onPressed: () => onFindFromOutlook!(),
                    child: Text(l10n.peopleFromOutlook),
                  ),
                ],
              ],
              if (!canSend) ...[
                const SizedBox(height: 10),
                Text(l10n.peopleNeedMailbox, style: Imoved.label),
              ],
              if (note != null) ...[
                const SizedBox(height: 10),
                Text(note!, style: Imoved.label),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (people.isEmpty)
          Text(l10n.peopleNone, style: Imoved.label)
        else
          for (final person in people)
            _PersonRow(
              person: person,
              high: humanImportance(person, now) == HumanImportance.high,
              onNotify: person.notified || onNotify == null
                  ? null
                  : () => onNotify!(person),
            ),
      ],
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.person,
    required this.high,
    required this.onNotify,
  });

  final HumanSender person;
  final bool high;
  final Future<void> Function()? onNotify;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 8),
      child: Material(
        color: Imoved.elevated,
        child: InkWell(
          onTap: onNotify,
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
                  Text(
                    person.notified ? l10n.peopleNotified : l10n.peopleNotify,
                    style: Imoved.label.copyWith(
                      color: person.notified ? Imoved.recorded : Imoved.ink,
                    ),
                  ),
                ],
              ),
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
        labelStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: const TextStyle(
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

class _PriorityCoach extends StatelessWidget {
  const _PriorityCoach({
    required this.mailboxConnected,
    required this.rankingBusy,
    required this.rankingNote,
    required this.onRank,
    required this.onOpenMailbox,
    this.onRankFromOutlook,
  });

  final bool mailboxConnected;
  final bool rankingBusy;
  final String? rankingNote;
  final Future<void> Function()? onRank;
  final Future<void> Function()? onRankFromOutlook;
  final VoidCallback? onOpenMailbox;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SurfacePanel(
      key: const Key('run-priority-coach'),
      padding: const EdgeInsetsDirectional.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.priorityExplainer, style: Imoved.quiet.copyWith(fontSize: 14)),
          const SizedBox(height: 14),
          if (rankingBusy)
            Text(l10n.rankingFromMailbox, style: Imoved.label)
          else ...[
            if (mailboxConnected && onRank != null)
              OutlinedButton(
                onPressed: () => onRank!(),
                child: Text(l10n.rankWithMailbox),
              )
            else if (onOpenMailbox != null)
              OutlinedButton(
                onPressed: onOpenMailbox,
                child: Text(l10n.connectMailboxToRank),
              ),
            if (onRankFromOutlook != null) ...[
              if (mailboxConnected || onOpenMailbox != null)
                const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => onRankFromOutlook!(),
                child: Text(l10n.rankWithOutlookDesktop),
              ),
            ],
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
      title: pendingUpdates ? l10n.vaultUpdateTitle : l10n.vaultConnectTitle,
      body: pendingUpdates ? l10n.vaultUpdateBody : l10n.vaultConnectBody,
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (canDirect) ...[
            Text(l10n.vaultUpdateRecommended, style: Imoved.label),
            const SizedBox(height: 8),
            if (busy)
              Row(
                children: [
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Imoved.ink,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.vaultUpdateDirectBusy(keeperTitle),
                      style: Imoved.body,
                    ),
                  ),
                ],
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
    required this.onContinue,
  });

  final AccountItem? next;
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
            next == null ? l10n.allCaughtUp : l10n.whatNextBody,
            style: Imoved.quiet.copyWith(fontSize: 14),
          ),
          if (next != null && onContinue != null) ...[
            const SizedBox(height: 18),
            FilledButton(
              key: const Key('continue-next-account'),
              onPressed: onContinue,
              child: Text(l10n.continueWithAccount(next!.name)),
            ),
            const SizedBox(height: 12),
            Text(l10n.tapRowToOpen, style: Imoved.label),
          ],
        ],
      ),
    );
  }
}

class _CollapsedImport extends StatefulWidget {
  const _CollapsedImport({
    required this.onImport,
    this.onPickFile,
    this.onPullFromVault,
    this.vaultPullBusy = false,
    this.selectedKeeper,
    this.keepers = const [],
  });

  final Future<void> Function(String csv) onImport;
  final Future<void> Function()? onPickFile;
  final Future<void> Function()? onPullFromVault;
  final bool vaultPullBusy;
  final VaultConnectorId? selectedKeeper;
  final List<VaultKeeperChoice> keepers;

  @override
  State<_CollapsedImport> createState() => _CollapsedImportState();
}

class _CollapsedImportState extends State<_CollapsedImport> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_open) {
      return ImportPanel(
        onImport: widget.onImport,
        error: null,
        note: null,
        compact: true,
        onPickFile: widget.onPickFile,
      );
    }
    VaultKeeperChoice? selected;
    for (final keeper in widget.keepers) {
      if (keeper.id == widget.selectedKeeper) {
        selected = keeper;
        break;
      }
    }
    selected ??= widget.keepers.isEmpty ? null : widget.keepers.first;
    final canPull = selected != null &&
        selected.canPullInventory &&
        widget.onPullFromVault != null;
    final keeperTitle = selected == null
        ? ''
        : l10n.vaultKeeperTitle(selected.titleKey);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (canPull)
          FilledButton(
            key: const Key('refresh-from-vault'),
            onPressed: widget.vaultPullBusy ? null : widget.onPullFromVault,
            child: Text(
              widget.vaultPullBusy
                  ? l10n.vaultBringInFromBusy(keeperTitle)
                  : l10n.vaultBringInFrom(keeperTitle),
            ),
          ),
        if (canPull) const SizedBox(height: 8),
        QuietButton(
          label: l10n.addAnotherExport,
          onPressed: () => setState(() => _open = true),
        ),
      ],
    );
  }
}

class _AccountRow extends StatefulWidget {
  const _AccountRow({
    required this.account,
    required this.showUsername,
    required this.onTap,
  });

  final AccountItem account;
  final bool showUsername;
  final VoidCallback onTap;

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
    if (widget.account.mailHits > 0) hints.add(l10n.mailHitLabel);
    if (widget.account.lastUsed != null) {
      hints.add(l10n.lastUsedLabel(formatDay(widget.account.lastUsed!, locale)));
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
        child: InkWell(
          key: Key('account-${widget.account.id}'),
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(10),
          hoverColor: Colors.transparent,
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 10,
              vertical: 14,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.account.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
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
                const SizedBox(width: 12),
                Text(
                  widget.account.outcome.listLabel(l10n),
                  style: TextStyle(
                    fontSize: 13,
                    color: recorded ? Imoved.recorded : Imoved.muted,
                    fontWeight:
                        recorded ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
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
        style: const TextStyle(fontSize: 13, height: 1.4, color: Imoved.ink),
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
                ? const TextStyle(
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
              footer: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (canPull)
                    FilledButton(
                      key: const Key('pull-from-vault'),
                      onPressed: widget.vaultBusy || _busy
                          ? null
                          : () => widget.onPullFromVault!(),
                      child: Text(
                        widget.vaultBusy
                            ? l10n.vaultBringInFromBusy(keeperTitle)
                            : l10n.vaultBringInFrom(keeperTitle),
                      ),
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
