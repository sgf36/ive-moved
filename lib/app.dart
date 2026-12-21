import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:ive_moved/agent/consent_tools.dart';
import 'package:ive_moved/ai/client.dart';
import 'package:ive_moved/ai/io_transport.dart';
import 'package:ive_moved/ai/key_store.dart';
import 'package:ive_moved/ai/suggestion.dart';
import 'package:ive_moved/ai/transport.dart';
import 'package:ive_moved/app_config.dart';
import 'package:ive_moved/import/file_pick.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/l10n/locale_resolve.dart';
import 'package:ive_moved/mail/human_senders.dart';
import 'package:ive_moved/mail/http_client.dart';
import 'package:ive_moved/mail/inventory.dart';
import 'package:ive_moved/mail/io_mail_http.dart';
import 'package:ive_moved/mail/mailbox_service.dart';
import 'package:ive_moved/mail/oauth_flow.dart';
import 'package:ive_moved/mail/outlook_desktop.dart';
import 'package:ive_moved/mail/providers.dart';
import 'package:ive_moved/mail/token_store.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/pages/account_page.dart';
import 'package:ive_moved/pages/mailbox_page.dart';
import 'package:ive_moved/pages/run_page.dart';
import 'package:ive_moved/pages/settings_page.dart';
import 'package:ive_moved/pages/start_page.dart';
import 'package:ive_moved/playbook/playbook_client.dart';
import 'package:ive_moved/price.dart';
import 'package:ive_moved/priority.dart';
import 'package:ive_moved/purchase/purchase_service.dart';
import 'package:ive_moved/store.dart';
import 'package:ive_moved/theme.dart';
import 'package:ive_moved/vault/connector.dart';
import 'package:ive_moved/vault/connectors.dart';
import 'package:ive_moved/vault/credentials.dart';
import 'package:ive_moved/vault/prefs.dart';
import 'package:ive_moved/vault/ref.dart';
import 'package:ive_moved/vault/setup.dart';
import 'package:ive_moved/widgets/vault_connection_panel.dart';
import 'package:ive_moved/vault_csv.dart';
import 'package:ive_moved/vault_update.dart';
import 'package:ive_moved/widgets.dart';
import 'package:ive_moved/widgets/startup_splash.dart';

class IveMovedApp extends StatefulWidget {
  const IveMovedApp({
    super.key,
    this.store,
    this.aiKeyStore,
    this.aiTransport,
    this.mailHttp,
    this.mailTokens,
    this.purchase,
    this.config = AppConfig.production,
    this.priceSource,
    this.clock,
    this.guidedStepsOpen,
    this.showDevelopmentNote,
    this.locale,
    this.showStartupAnimation = true,
    this.screenshotStage,
    this.vaultConnectors,
    this.vaultPrefs,
  });

  final RunStore? store;
  final AiKeyStore? aiKeyStore;
  final AiTransport? aiTransport;
  final MailHttp? mailHttp;
  final MailTokenStore? mailTokens;
  final PurchaseService? purchase;
  final AppConfig config;
  final PriceSource? priceSource;
  final DateTime Function()? clock;
  final bool? guidedStepsOpen;
  final bool? showDevelopmentNote;
  final Locale? locale;

  /// Production shows the logo intro. Tests set this false.
  final bool showStartupAnimation;

  /// Store-screenshot landing: `start`, `run`, `account`, `mailbox`, `purchase`.
  final String? screenshotStage;

  /// Tests inject fake keepers. Production uses [allVaultConnectors].
  final List<VaultConnector>? vaultConnectors;
  final VaultPrefsStore? vaultPrefs;

  @override
  State<IveMovedApp> createState() => _IveMovedAppState();
}

class _IveMovedAppState extends State<IveMovedApp> {
  late final RunStore _store = widget.store ?? FileRunStore();
  late final AiKeyStore _aiKeys = widget.aiKeyStore ?? FileAiKeyStore();
  late final PriceSource _price = widget.priceSource ?? PriceSource();
  late final AiTransport _transport = widget.aiTransport ?? IoAiTransport();
  late final AiClient _aiClient = AiClient(transport: _transport);
  late final PurchaseService _purchase = widget.purchase ??
      FilePurchaseService(
        appleProductId: widget.config.appleProductId,
        microsoftStoreProductId: widget.config.microsoftStoreProductId,
      );
  late final MailboxService _mailbox = MailboxService(
    config: widget.config.oauth,
    http: widget.mailHttp ?? IoMailHttp(),
    tokens: widget.mailTokens ?? FileMailTokenStore(),
  );
  late final OutlookDesktopReader _outlookDesktop = OutlookDesktopReader();
  late final List<VaultConnector> _vaultConnectors =
      widget.vaultConnectors ?? allVaultConnectors();
  late final VaultPrefsStore _vaultPrefs = widget.vaultPrefs ??
      (widget.store is MemoryStore ? MemoryVaultPrefs() : FileVaultPrefs());
  late final PlaybookClient _playbook = PlaybookClient(
    transport: _transport,
    baseUrl: widget.config.playbookBaseUrl,
  );
  late final ConsentAgent _agent = ConsentAgent(mailbox: _mailbox);
  final _scroll = ScrollController();
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  var _ready = false;
  var _loadError = false;
  List<MigrationRun> _runs = [];
  String? _selectedId;
  String? _accountId;
  var _showingStart = true;
  var _showingSettings = false;
  var _showingMailbox = false;
  String? _importErrorCode;
  String? _importNote;
  AiSettings _aiSettings = const AiSettings();
  AiSuggestion? _pendingSuggestion;
  String? _suggestionAccountId;
  /// Connected mailboxes (provider + email). Same provider/domain allowed twice.
  final List<({MailProvider provider, String email})> _mailAccounts = [];
  var _mailboxBusy = false;
  String? _mailboxError;
  var _purchasing = false;
  var _purchaseError = false;
  String? _mailboxActionNote;
  var _entitled = false;
  var _storeAvailable = false;
  String? _storeDisplayPrice;
  var _playbookShared = false;
  late bool _startupDone = !widget.showStartupAnimation;
  var _rankingBusy = false;
  String? _rankingNote;
  var _peopleBusy = false;
  String? _peopleNote;
  String? _vaultExportNote;
  var _vaultUpdateBusy = false;
  var _vaultSetupBusy = false;
  var _vaultPullBusy = false;
  VaultConnectorId? _selectedVaultKeeper;
  List<VaultKeeperChoice> _vaultKeeperChoices = const [];
  Timer? _playbookSaveDebounce;

  DateTime get _today => widget.clock?.call() ?? DateTime.now();
  bool get _guided =>
      widget.guidedStepsOpen ?? (_entitled || !kReleaseMode);
  bool get _devNote => widget.showDevelopmentNote ?? kDebugMode;

  MigrationRun? get _selected {
    for (final run in _runs) {
      if (run.id == _selectedId) return run;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _playbookSaveDebounce?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    List<MigrationRun> runs = const [];
    try {
      runs = await _store.load();
      final ai = await _aiKeys.load();
      final savedKeeper = await _vaultPrefs.loadSelected();
      final mailSessions = await _mailbox.tokens.loadAll();
      if (!mounted) return;
      setState(() {
        _runs = runs;
        _selectedId = runs.isEmpty ? null : runs.first.id;
        _showingStart = runs.isEmpty;
        _aiSettings = ai;
        if (savedKeeper != null) _selectedVaultKeeper = savedKeeper;
        _mailAccounts
          ..clear()
          ..addAll([
            for (final session in mailSessions)
              if (session.accountEmail.isNotEmpty)
                (provider: session.provider, email: session.accountEmail),
          ]);
        _playbookShared = _playbook.isConfigured;
        _ready = true;
        _applyScreenshotStage();
      });
    } on StoreException {
      if (!mounted) return;
      setState(() {
        _loadError = true;
        _ready = true;
      });
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError = true;
        _ready = true;
      });
      return;
    }
    try {
      await _refreshStore();
    } catch (_) {}
    final probeKeepers =
        widget.vaultConnectors != null || widget.store is! MemoryStore;
    if (probeKeepers) {
      try {
        await _refreshVaultKeepers();
      } catch (_) {}
    }
    try {
      await _flushPlaybookOutbox();
    } catch (_) {}
    if (runs.isNotEmpty) {
      try {
        await _refreshEntitlement(runs.first.oldEmail);
      } catch (_) {}
    }
  }

  void _applyScreenshotStage() {
    final stage = widget.screenshotStage?.trim();
    if (stage == null || stage.isEmpty) return;
    final run = _runs.isEmpty ? null : _runs.first;
    final firstAccountId =
        (run == null || run.accounts.isEmpty) ? null : run.accounts.first.id;
    _showingSettings = false;
    switch (stage) {
      case 'start':
        _showingStart = true;
        _showingMailbox = false;
        _accountId = null;
        _selectedId = null;
      case 'run':
        _showingStart = false;
        _showingMailbox = false;
        _accountId = null;
        _selectedId = run?.id;
      case 'account':
        _showingStart = false;
        _showingMailbox = false;
        _selectedId = run?.id;
        _accountId = firstAccountId;
      case 'mailbox':
        _showingStart = false;
        _showingMailbox = true;
        _accountId = null;
        _selectedId = run?.id;
      case 'purchase':
        _showingStart = false;
        _showingMailbox = false;
        _selectedId = run?.id;
        _accountId = firstAccountId;
      default:
        break;
    }
  }

  Future<void> _refreshEntitlement(String oldEmail) async {
    final active = await _purchase.hasActiveEntitlement(
      oldEmail: oldEmail,
      onDay: _today,
    );
    if (!mounted) return;
    setState(() => _entitled = active);
  }

  Future<void> _refreshStore() async {
    final available = await _purchase.storeAvailable();
    final price = await _purchase.storeDisplayPrice();
    if (!mounted) return;
    setState(() {
      _storeAvailable = available;
      _storeDisplayPrice = price;
    });
  }

  Future<void> _refreshVaultKeepers() async {
    final choices = <VaultKeeperChoice>[];
    for (final connector in _vaultConnectors) {
      final status = await probeVaultLink(connector);
      final direct = connector.writeKind == VaultWriteKind.direct &&
          status.state != VaultLinkState.missingCli &&
          status.state != VaultLinkState.csvOnly;
      choices.add(
        VaultKeeperChoice(
          id: connector.id,
          titleKey: connector.titleKey,
          writeKind: connector.writeKind,
          directAvailable: direct,
          supportsInventory: connector.supportsInventory,
          linkState: status.state,
          linkDetail: status.detail,
        ),
      );
    }
    // Prefer a ready direct keeper; otherwise first installed CLI; else CSV.
    VaultConnector? preferred;
    for (final choice in choices) {
      if (choice.linkState == VaultLinkState.ready) {
        preferred = connectorById(_vaultConnectors, choice.id);
        break;
      }
    }
    preferred ??= await preferVaultConnector(_vaultConnectors);
    if (!mounted) return;
    setState(() {
      _vaultKeeperChoices = choices;
      final selected = _selectedVaultKeeper;
      final stillValid =
          selected != null && choices.any((c) => c.id == selected);
      if (!stillValid) {
        _selectedVaultKeeper = preferred?.id ?? choices.first.id;
      }
    });
  }

  Future<void> _selectVaultKeeper(VaultConnectorId id) async {
    setState(() => _selectedVaultKeeper = id);
    await _vaultPrefs.saveSelected(id);
  }

  Future<void> _recheckVaultLink() async {
    setState(() {
      _vaultSetupBusy = true;
      _vaultExportNote = null;
    });
    try {
      await _refreshVaultKeepers();
    } finally {
      if (mounted) setState(() => _vaultSetupBusy = false);
    }
  }

  Future<void> _installVaultCli() async {
    final id = _selectedVaultKeeper ?? VaultConnectorId.onePassword;
    setState(() {
      _vaultSetupBusy = true;
      _vaultExportNote = null;
    });
    try {
      final result = await installOrOpenVaultCli(id);
      if (!mounted) return;
      if (result.ok && !result.openedHelp) {
        setState(() => _vaultExportNote = 'vault_setup:install_done');
        await _refreshVaultKeepers();
      } else if (result.ok && result.openedHelp) {
        setState(() => _vaultExportNote = 'vault_setup:install_help');
      } else {
        setState(() => _vaultExportNote = 'vault_setup:install_failed');
      }
    } finally {
      if (mounted) setState(() => _vaultSetupBusy = false);
    }
  }

  Future<void> _unlockVaultHelp() async {
    final id = _selectedVaultKeeper ?? VaultConnectorId.onePassword;
    setState(() {
      _vaultSetupBusy = true;
      _vaultExportNote = null;
    });
    try {
      final opened = await openVaultUnlockHelp(id);
      if (!mounted) return;
      setState(
        () => _vaultExportNote =
            opened ? 'vault_setup:unlock_opened' : 'vault_setup:install_failed',
      );
    } finally {
      if (mounted) setState(() => _vaultSetupBusy = false);
    }
  }

  VaultConnector get _activeVaultConnector {
    final id = _selectedVaultKeeper ?? VaultConnectorId.onePassword;
    return connectorById(_vaultConnectors, id) ?? _vaultConnectors.first;
  }

  Future<void> _persist() => _store.save(_runs);

  void _toTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _start(String oldEmail, String newEmail) {
    final run = MigrationRun(
      id: 'm${_today.microsecondsSinceEpoch}',
      oldEmail: oldEmail,
      newEmail: newEmail,
      startedOn: dateOnly(_today),
    );
    setState(() {
      _runs = [run, ..._runs];
      _selectedId = run.id;
      _accountId = null;
      _showingStart = false;
      _showingSettings = false;
      _showingMailbox = false;
      _importErrorCode = null;
      _importNote = null;
      _purchaseError = false;
      _clearSuggestion();
    });
    _toTop();
    _persist();
    _refreshEntitlement(oldEmail);
  }

  void _select(String id) {
    setState(() {
      _selectedId = id;
      _accountId = null;
      _showingStart = false;
      _showingSettings = false;
      _showingMailbox = false;
      _importErrorCode = null;
      _importNote = null;
      _purchaseError = false;
      _clearSuggestion();
    });
    _toTop();
    final run = _selected;
    if (run != null) _refreshEntitlement(run.oldEmail);
  }

  void _clearSuggestion() {
    _pendingSuggestion = null;
    _suggestionAccountId = null;
  }

  Future<void> _import(String csv) async {
    final run = _selected;
    if (run == null) return;
    final result = parseVaultCsv(csv);
    if (!result.ok) {
      setState(() {
        _importErrorCode = result.errorCode;
        _importNote = null;
      });
      return;
    }
    final merged = _merge(run, result.accounts);
    final added = merged.length - run.accounts.length;
    setState(() {
      _runs = [
        for (final current in _runs)
          if (current.id == run.id)
            run.copyWith(accounts: merged)
          else
            current,
      ];
      _importErrorCode = null;
      _importNote = result.skipped == 0
          ? 'added:$added'
          : 'added:$added:skipped:${result.skipped}';
    });
    await _persist();
  }

  Future<void> _importFromVault() async {
    final run = _selected;
    if (run == null) return;
    final connector = _activeVaultConnector;
    setState(() {
      _vaultPullBusy = true;
      _importErrorCode = null;
      _importNote = null;
    });
    try {
      final logins = await connector.listLogins();
      final result = draftsFromVaultLogins(logins);
      if (!result.ok) {
        if (!mounted) return;
        setState(() {
          _importErrorCode = result.errorCode;
          _importNote = null;
        });
        return;
      }
      final merged = _merge(run, result.accounts);
      final added = merged.length - run.accounts.length;
      if (!mounted) return;
      setState(() {
        _runs = [
          for (final current in _runs)
            if (current.id == run.id)
              run.copyWith(accounts: merged)
            else
              current,
        ];
        _importErrorCode = null;
        _importNote = result.skipped == 0
            ? 'added:$added'
            : 'added:$added:skipped:${result.skipped}';
      });
      await _persist();
    } on VaultConnectorException catch (error) {
      if (!mounted) return;
      if (error.code == 'use_csv') {
        setState(() => _importNote = 'vault:use_csv');
        return;
      }
      setState(() => _importErrorCode = error.code);
    } catch (_) {
      if (!mounted) return;
      setState(() => _importErrorCode = 'unreadable');
    } finally {
      if (mounted) setState(() => _vaultPullBusy = false);
    }
  }

  String? _localizedImportNote(AppLocalizations l10n) {
    final note = _importNote;
    if (note == null) return null;
    if (note.startsWith('added:') && note.contains(':skipped:')) {
      final parts = note.split(':');
      final added = int.tryParse(parts[1]) ?? 0;
      final skipped = int.tryParse(parts[3]) ?? 0;
      return l10n.loginsAddedWithSkipped(added, skipped);
    }
    if (note.startsWith('added:')) {
      final added = int.tryParse(note.substring(6)) ?? 0;
      return l10n.loginsAdded(added);
    }
    if (note == 'vault:use_csv') return l10n.vaultCsvFallback;
    return note;
  }

  String? _localizedRankingNote(AppLocalizations l10n) {
    final note = _rankingNote;
    if (note == null) return null;
    if (note == 'rank_failed') return l10n.rankFailed;
    if (note.startsWith('ranked:')) {
      final parts = note.split(':');
      final boosted = int.tryParse(parts[1]) ?? 0;
      final total = int.tryParse(parts[2]) ?? 0;
      return l10n.rankedBoosted(boosted, total);
    }
    return note;
  }

  String? _localizedPeopleNote(AppLocalizations l10n) {
    final note = _peopleNote;
    if (note == null) return null;
    if (note == 'people_failed') return l10n.rankFailed;
    if (note.startsWith('people:')) {
      final count = int.tryParse(note.split(':')[1]) ?? 0;
      return l10n.peopleFound(count);
    }
    if (note == 'people_sent') return l10n.draftNoticeSent;
    if (note == 'people_send_failed') return l10n.draftNoticeSendFailed;
    return note;
  }

  bool get _canSendNotices =>
      _mailAccounts.any((account) => !account.provider.usesImap) ||
      outlookDesktopSupported();

  List<AccountItem> _merge(MigrationRun run, List<AccountDraft> drafts) {
    final accounts = [...run.accounts];
    var next = 0;
    for (final account in accounts) {
      final match = RegExp(r'^a(\d+)$').firstMatch(account.id);
      if (match != null) {
        final value = int.parse(match.group(1)!);
        if (value >= next) next = value + 1;
      }
    }
    final seen = {
      for (final account in accounts)
        '${account.host}|${account.username.toLowerCase()}',
    };
    for (final draft in drafts) {
      final key = '${draft.host}|${draft.username.toLowerCase()}';
      if (!seen.add(key)) {
        final index = accounts.indexWhere(
          (account) =>
              account.host == draft.host &&
              account.username.toLowerCase() == draft.username.toLowerCase(),
        );
        if (index >= 0) {
          final current = accounts[index];
          var nextAccount = current;
          if (draft.lastUsed != null &&
              (current.lastUsed == null ||
                  draft.lastUsed!.isAfter(current.lastUsed!))) {
            nextAccount = nextAccount.copyWith(lastUsed: draft.lastUsed);
          }
          if ((current.vaultItemId == null || current.vaultItemId!.isEmpty) &&
              draft.vaultItemId != null &&
              draft.vaultItemId!.isNotEmpty) {
            nextAccount =
                nextAccount.copyWith(vaultItemId: draft.vaultItemId);
          }
          if ((current.vaultRef == null || current.vaultRef!.isEmpty) &&
              draft.vaultRef != null &&
              draft.vaultRef!.isNotEmpty) {
            nextAccount = nextAccount.copyWith(vaultRef: draft.vaultRef);
          }
          accounts[index] = nextAccount;
        }
        continue;
      }
      accounts.add(
        AccountItem(
          id: 'a$next',
          name: draft.name,
          host: draft.host,
          username: draft.username,
          lastUsed: draft.lastUsed,
          vaultItemId: draft.vaultItemId,
          vaultRef: draft.vaultRef ??
              computeVaultRef(host: draft.host, username: draft.username),
        ),
      );
      next++;
    }
    return sortByPriority(accounts, run.oldEmail);
  }

  bool get _mailboxConnected => _mailAccounts.isNotEmpty;

  Future<void> _rankFromMailbox() async {
    final run = _selected;
    if (run == null || _mailAccounts.isEmpty) return;
    setState(() {
      _rankingBusy = true;
      _rankingNote = null;
    });
    try {
      final activity = <String, HostActivity>{};
      for (final account in _mailAccounts) {
        final people = await _mailbox.inventory(
          provider: account.provider,
          email: account.email,
        );
        final piece = activityFromCorrespondents(people);
        for (final entry in piece.entries) {
          final existing = activity[entry.key];
          activity[entry.key] =
              existing == null ? entry.value : existing.merge(entry.value);
        }
      }
      await _applyMailActivity(run, activity);
    } catch (_) {
      if (!mounted) return;
      setState(() => _rankingNote = 'rank_failed');
    } finally {
      if (mounted) setState(() => _rankingBusy = false);
    }
  }

  Future<void> _rankFromOutlookDesktop() async {
    await _readOutlookDesktop(applyLogins: true, applyPeople: false);
  }

  Future<void> _importFromOutlookDesktop() async {
    await _readOutlookDesktop(applyLogins: true, applyPeople: true);
  }

  Future<void> _readOutlookDesktop({
    required bool applyLogins,
    required bool applyPeople,
  }) async {
    final run = _selected;
    if (run == null) return;
    setState(() {
      if (applyLogins) {
        _rankingBusy = true;
        _rankingNote = null;
      }
      if (applyPeople) {
        _peopleBusy = true;
        _peopleNote = null;
      }
      _mailboxBusy = true;
      _mailboxError = null;
    });
    try {
      final rows = await _outlookDesktop.listRecentCorrespondents(
        accountEmail: run.oldEmail,
      );
      if (!mounted) return;
      if (applyLogins) {
        await _applyMailActivity(run, activityFromCorrespondents(rows));
      }
      final latest = _selected ?? run;
      if (applyPeople) {
        await _applyHumanSenders(latest, rows);
      }
      if (_showingMailbox) {
        setState(() => _showingMailbox = false);
      }
    } catch (error) {
      if (!mounted) return;
      final code =
          error is OutlookDesktopException ? error.code : 'outlook_failed';
      setState(() {
        if (applyLogins) _rankingNote = 'rank_failed';
        if (applyPeople) _peopleNote = 'people_failed';
        _mailboxError = code;
      });
    } finally {
      if (mounted) {
        setState(() {
          _rankingBusy = false;
          _peopleBusy = false;
          _mailboxBusy = false;
        });
      }
    }
  }

  Future<void> _applyMailActivity(
    MigrationRun run,
    Map<String, HostActivity> activity,
  ) async {
    final stamped = applyMailActivity(run.accounts, activity);
    final ranked = sortByPriority(stamped, run.oldEmail, activity: activity);
    final boosted = ranked.where((account) => account.mailHits > 0).length;
    setState(() {
      _runs = [
        for (final current in _runs)
          if (current.id == run.id)
            run.copyWith(accounts: ranked)
          else
            current,
      ];
      _rankingNote = 'ranked:$boosted:${ranked.length}';
    });
    await _persist();
  }

  Future<void> _findPeopleFromMailbox() async {
    final run = _selected;
    if (run == null || _mailAccounts.isEmpty) return;
    setState(() {
      _peopleBusy = true;
      _peopleNote = null;
    });
    try {
      final rows = <MailCorrespondent>[];
      for (final account in _mailAccounts) {
        rows.addAll(
          await _mailbox.inventory(
            provider: account.provider,
            email: account.email,
          ),
        );
      }
      await _applyHumanSenders(run, rows);
    } catch (_) {
      if (!mounted) return;
      setState(() => _peopleNote = 'people_failed');
    } finally {
      if (mounted) setState(() => _peopleBusy = false);
    }
  }

  Future<void> _findPeopleFromOutlookDesktop() async {
    await _readOutlookDesktop(applyLogins: false, applyPeople: true);
  }

  Future<void> _applyHumanSenders(
    MigrationRun run,
    List<MailCorrespondent> rows,
  ) async {
    final people = humanSendersFromCorrespondents(
      rows,
      oldEmail: run.oldEmail,
      newEmail: run.newEmail,
      loginHosts: [for (final account in run.accounts) account.host],
      previouslyNotified: run.people,
    );
    setState(() {
      _runs = [
        for (final current in _runs)
          if (current.id == run.id)
            run.copyWith(people: people)
          else
            current,
      ];
      _peopleNote = 'people:${people.length}';
    });
    await _persist();
  }

  Future<void> _notifyHumanSender(HumanSender person) async {
    final run = _selected;
    if (run == null || person.notified) return;
    final l10n = AppLocalizations.of(context);
    final sendable = _mailAccounts
        .where((account) => !account.provider.usesImap)
        .toList();
    final useOutlook = sendable.isEmpty && outlookDesktopSupported();
    if (sendable.isEmpty && !useOutlook) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.draftNoticeTitle),
          content: Text(l10n.peopleCannotSend, style: Imoved.body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.draftNoticeCancel),
            ),
          ],
        ),
      );
      return;
    }
    final draft = _agent.draftNotice(
      recipientEmail: person.email,
      subject: l10n.draftNoticeSubject,
      body: l10n.draftNoticeTemplate(run.oldEmail, run.newEmail),
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.draftNoticeSendConfirmTitle),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.peoplePreviewTo(person.displayName, draft.to),
                style: Imoved.label,
              ),
              const SizedBox(height: 12),
              Text(draft.subject, style: Imoved.body),
              const SizedBox(height: 8),
              Text(draft.body, style: Imoved.quiet),
              const SizedBox(height: 12),
              Text(l10n.draftNoticeSendConfirmBody, style: Imoved.label),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.draftNoticeCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.draftNoticeSendConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      if (useOutlook) {
        await _outlookDesktop.sendMail(
          to: draft.to,
          subject: draft.subject,
          bodyText: draft.body,
          accountEmail: run.oldEmail,
        );
      } else {
        final mailbox = sendable.first;
        await _agent.sendNotice(
          provider: mailbox.provider,
          mailboxEmail: mailbox.email,
          draft: draft,
          userApproved: true,
        );
      }
      if (!mounted) return;
      final latest = _selected;
      if (latest == null) return;
      setState(() {
        _runs = [
          for (final current in _runs)
            if (current.id == latest.id)
              latest.copyWith(
                people: [
                  for (final row in latest.people)
                    if (sameAddress(row.email, person.email))
                      row.copyWith(notified: true)
                    else
                      row,
                ],
              )
            else
              current,
        ];
        _peopleNote = 'people_sent';
      });
      await _persist();
    } catch (_) {
      if (!mounted) return;
      setState(() => _peopleNote = 'people_send_failed');
    }
  }

  void _changeAccount(AccountItem account) {
    final run = _selected;
    if (run == null) return;
    final previous = _account;
    final migrated = applyVaultUsernameMigration(
      account: account,
      oldEmail: run.oldEmail,
      newEmail: run.newEmail,
    );
    setState(() {
      _vaultExportNote = null;
      _runs = [
        for (final current in _runs)
          if (current.id == run.id)
            current.replaceAccount(migrated)
          else
            current,
      ];
    });
    _persist();
    final becameVaultUpdate = outcomeNeedsVaultUpdate(migrated.outcome) &&
        (previous == null ||
            previous.id != migrated.id ||
            !outcomeNeedsVaultUpdate(previous.outcome));
    if (becameVaultUpdate) {
      Clipboard.setData(ClipboardData(text: run.newEmail.trim()));
      _writebackAccount(migrated);
    }
    _schedulePlaybookSave(migrated);
  }

  Future<void> _writebackAccount(AccountItem account) async {
    final run = _selected;
    if (run == null) return;
    final connector = _activeVaultConnector;
    if (connector.writeKind != VaultWriteKind.direct) return;
    setState(() {
      _vaultUpdateBusy = true;
      _vaultExportNote = null;
    });
    try {
      final available = await connector.isDirectAvailable();
      if (!available) {
        if (!mounted) return;
        setState(() => _vaultExportNote = 'vault:cli_missing');
        return;
      }
      final result = await connector.updateUsernames(
        VaultUsernameUpdate.fromAccounts(
          accounts: [account],
          newEmail: run.newEmail,
        ),
      );
      if (!mounted) return;
      setState(
        () => _vaultExportNote =
            'vault_done:${connector.titleKey}:${result.updated}:${result.skipped}',
      );
    } on VaultConnectorException catch (error) {
      if (!mounted) return;
      if (error.code == 'use_csv') {
        setState(() => _vaultExportNote = 'vault:use_csv');
        return;
      }
      setState(() => _vaultExportNote = 'vault:${error.code}');
    } catch (_) {
      if (!mounted) return;
      setState(() => _vaultExportNote = 'vault:failed');
    } finally {
      if (mounted) setState(() => _vaultUpdateBusy = false);
    }
  }

  Future<void> _updateInVault() async {
    final run = _selected;
    if (run == null) return;
    final pending = accountsNeedingVaultUpdate(run.accounts);
    if (pending.isEmpty) {
      setState(() => _vaultExportNote = 'empty');
      return;
    }
    final connector = _activeVaultConnector;
    if (connector.writeKind == VaultWriteKind.csvImportReady) {
      await _createVaultImportReady();
      return;
    }
    setState(() {
      _vaultUpdateBusy = true;
      _vaultExportNote = null;
    });
    try {
      final available = await connector.isDirectAvailable();
      if (!available) {
        if (!mounted) return;
        setState(() => _vaultExportNote = 'vault:cli_missing');
        return;
      }
      final result = await connector.updateUsernames(
        VaultUsernameUpdate.fromAccounts(
          accounts: pending,
          newEmail: run.newEmail,
        ),
      );
      if (!mounted) return;
      setState(
        () => _vaultExportNote =
            'vault_done:${connector.titleKey}:${result.updated}:${result.skipped}',
      );
    } on VaultConnectorException catch (error) {
      if (!mounted) return;
      if (error.code == 'use_csv') {
        await _createVaultImportReady();
        return;
      }
      setState(() => _vaultExportNote = 'vault:${error.code}');
    } catch (_) {
      if (!mounted) return;
      setState(() => _vaultExportNote = 'vault:failed');
    } finally {
      if (mounted) setState(() => _vaultUpdateBusy = false);
    }
  }

  Future<void> _createVaultImportReady() async {
    final run = _selected;
    if (run == null) return;
    final pending = accountsNeedingVaultUpdate(run.accounts);
    if (pending.isEmpty) {
      setState(() => _vaultExportNote = 'empty');
      return;
    }
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          l10n.vaultImportReadyTitle,
          style: Imoved.title.copyWith(fontSize: 24),
        ),
        content: Text(l10n.vaultImportReadyBody, style: Imoved.body),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.vaultImportReadyCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.vaultImportReadyConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final sourcePath = await pickCsvPath();
    if (sourcePath == null || !mounted) return;
    final source = await readCsvFile(sourcePath);
    if (source == null || !mounted) {
      setState(() => _vaultExportNote = 'rewrite:unreadable');
      return;
    }
    final result = rewriteVaultExportUsernames(
      source: source,
      updates: vaultRewriteTargets(
        accounts: pending,
        newEmail: run.newEmail,
      ),
    );
    if (!result.ok) {
      setState(
        () => _vaultExportNote = 'rewrite:${result.errorCode ?? 'failed'}',
      );
      return;
    }
    final domain =
        domainOf(run.oldEmail).replaceAll(RegExp(r'[^a-zA-Z0-9.-]'), '_');
    final path = await saveCsvFile(
      suggestedName: vaultImportReadySuggestedName(domain),
      contents: result.csv,
    );
    if (!mounted) return;
    setState(
      () => _vaultExportNote =
          path == null ? 'failed' : 'import_saved:${result.updated}',
    );
  }

  Future<void> _exportVaultUpdates() async {
    final run = _selected;
    if (run == null) return;
    final pending = accountsNeedingVaultUpdate(run.accounts);
    if (pending.isEmpty) {
      setState(() => _vaultExportNote = 'empty');
      return;
    }
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          l10n.vaultExportWarningTitle,
          style: Imoved.title.copyWith(fontSize: 24),
        ),
        content: Text(l10n.vaultExportWarningBody, style: Imoved.body),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.vaultExportCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.vaultExportConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final csv = buildVaultUpdateCsv(
      accounts: pending,
      newEmail: run.newEmail,
    );
    final domain =
        domainOf(run.oldEmail).replaceAll(RegExp(r'[^a-zA-Z0-9.-]'), '_');
    final path = await saveCsvFile(
      suggestedName: vaultChecklistSuggestedName(domain),
      contents: csv,
    );
    if (!mounted) return;
    setState(() => _vaultExportNote = path == null ? 'failed' : 'saved');
  }

  String? _localizedVaultExportNote(AppLocalizations l10n) {
    final note = _vaultExportNote;
    if (note == null) return null;
    if (note == 'saved') return l10n.vaultExportSaved;
    if (note == 'empty') return l10n.vaultExportEmpty;
    if (note == 'failed') return l10n.vaultExportFailed;
    if (note.startsWith('import_saved:')) {
      final updated = int.tryParse(note.split(':').last) ?? 0;
      return l10n.vaultImportSaved(updated);
    }
    if (note.startsWith('rewrite:')) {
      return l10n.vaultRewriteError(note.substring('rewrite:'.length));
    }
    if (note.startsWith('vault_done:')) {
      final parts = note.split(':');
      final titleKey = parts.length > 1 ? parts[1] : 'vaultKeeperOnePassword';
      final updated = int.tryParse(parts.length > 2 ? parts[2] : '') ?? 0;
      final skipped = int.tryParse(parts.length > 3 ? parts[3] : '') ?? 0;
      return l10n.vaultUpdateDirectDone(
        l10n.vaultKeeperTitle(titleKey),
        updated,
        skipped,
      );
    }
    if (note.startsWith('op_done:')) {
      final parts = note.split(':');
      final updated = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
      final skipped = int.tryParse(parts.length > 2 ? parts[2] : '') ?? 0;
      return l10n.vaultUpdateIn1PasswordDone(updated, skipped);
    }
    if (note.startsWith('vault_setup:')) {
      return switch (note.substring('vault_setup:'.length)) {
        'install_done' => l10n.vaultLinkInstallDone,
        'install_help' => l10n.vaultLinkInstallOpenedHelp,
        'unlock_opened' => l10n.vaultLinkUnlockOpened,
        _ => l10n.vaultLinkInstallFailed,
      };
    }
    if (note.startsWith('vault:')) {
      return l10n.vaultConnectorError(note.substring('vault:'.length));
    }
    if (note.startsWith('op:')) {
      return l10n.vaultConnectorError(note.substring(3));
    }
    return null;
  }

  Future<void> _savePlaybook() async {
    final run = _selected;
    final account = _account;
    if (run == null || account == null || account.outcome == Outcome.unset) {
      return;
    }
    if (account.noteContainsAddress || pathProblemCode(account.path) != null) {
      return;
    }
    final card = account.playbookCard();
    final saved = account.copyWith(savedFingerprint: account.fingerprint);
    setState(() {
      _runs = [
        for (final current in _runs)
          if (current.id == run.id)
            current.replaceAccount(saved)
          else
            current,
      ];
    });
    await _store.savePlaybookCard(card);
    final sync = await _playbook.pushCard(card);
    if (sync.ok) {
      final remaining = [
        for (final item in await _store.loadPlaybookOutbox())
          if (item['host'] != card['host'] || item['path'] != card['path'])
            item,
      ];
      await _store.replacePlaybookOutbox(remaining);
    }
    if (!mounted) return;
    setState(() => _playbookShared = sync.ok);
    await _persist();
  }

  void _schedulePlaybookSave(AccountItem account) {
    if (account.outcome == Outcome.unset) return;
    if (account.noteContainsAddress || pathProblemCode(account.path) != null) {
      return;
    }
    if (account.playbookCurrent) return;
    _playbookSaveDebounce?.cancel();
    _playbookSaveDebounce = Timer(const Duration(milliseconds: 700), () {
      _savePlaybook();
    });
  }

  /// Retries local outbox cards against the shared playbook when configured.
  Future<void> _flushPlaybookOutbox() async {
    if (!_playbook.isConfigured) return;
    final pending = await _store.loadPlaybookOutbox();
    if (pending.isEmpty) return;
    final remaining = <Map<String, Object>>[];
    var anyOk = false;
    for (final card in pending) {
      final sync = await _playbook.pushCard(card);
      if (sync.ok) {
        anyOk = true;
      } else {
        remaining.add(card);
      }
    }
    await _store.replacePlaybookOutbox(remaining);
    if (!mounted) return;
    if (anyOk || remaining.isEmpty) {
      setState(() => _playbookShared = remaining.isEmpty && _playbook.isConfigured);
    }
  }

  /// Offers shared playbook guidance (approve/discard) when the login has no path yet.
  Future<void> _offerPlaybookGuidance(AccountItem account) async {
    if (!_playbook.isConfigured) return;
    if (account.path.trim().isNotEmpty || account.steps.isNotEmpty) return;
    if (_pendingSuggestion != null && _suggestionAccountId == account.id) {
      return;
    }
    try {
      final guidance = await _playbook.lookup(
        host: account.host,
        path: account.path,
      );
      if (guidance == null || !mounted) return;
      if (_accountId != account.id) return;
      final path = guidance['path']?.toString() ?? '';
      final rawSteps = guidance['steps'];
      final steps = rawSteps is List
          ? rawSteps.map((step) => step.toString()).toList()
          : const <String>[];
      if (path.isEmpty && steps.isEmpty) return;
      setState(() {
        _pendingSuggestion = AiSuggestion(path: path, steps: steps);
        _suggestionAccountId = account.id;
      });
    } catch (_) {
      // Offline / not found — stay quiet.
    }
  }

  Future<void> _pickCsvFile() async {
    final path = await pickCsvPath();
    if (path == null) return;
    final contents = await readCsvFile(path);
    if (contents == null) {
      setState(() => _importErrorCode = 'unreadable');
      return;
    }
    await _import(contents);
  }

  Future<void> _connectMailbox(MailProvider provider) async {
    setState(() {
      _mailboxBusy = true;
      _mailboxError = null;
    });
    try {
      final tokens = await _mailbox.connect(provider);
      if (!mounted) return;
      setState(() => _upsertMailAccount(tokens.provider, tokens.accountEmail));
      await _rankFromMailbox();
    } catch (error) {
      if (!mounted) return;
      var code = error is OAuthException ? error.code : 'generic';
      // Casual cancel and admin-consent denial both return access_denied;
      // for Microsoft, surface the enterprise workaround either way.
      if (provider == MailProvider.microsoft && code == 'denied') {
        code = 'admin_consent';
      }
      setState(() => _mailboxError = code);
    } finally {
      if (mounted) setState(() => _mailboxBusy = false);
    }
  }

  Future<void> _connectImapMailbox({
    required MailProvider provider,
    required String email,
    required String appPassword,
    String? imapHost,
  }) async {
    setState(() {
      _mailboxBusy = true;
      _mailboxError = null;
    });
    try {
      final tokens = await _mailbox.connectImap(
        provider: provider,
        email: email,
        appPassword: appPassword,
        imapHost: imapHost,
      );
      if (!mounted) return;
      setState(() => _upsertMailAccount(tokens.provider, tokens.accountEmail));
      await _rankFromMailbox();
    } catch (error) {
      if (!mounted) return;
      final code = error is OAuthException ? error.code : 'generic';
      setState(() => _mailboxError = code);
    } finally {
      if (mounted) setState(() => _mailboxBusy = false);
    }
  }

  void _upsertMailAccount(MailProvider provider, String email) {
    final trimmed = email.trim();
    if (trimmed.isEmpty) return;
    final key = trimmed.toLowerCase();
    _mailAccounts.removeWhere(
      (account) =>
          account.provider == provider &&
          account.email.toLowerCase() == key,
    );
    _mailAccounts.add((provider: provider, email: trimmed));
  }

  Future<void> _disconnectMailbox({
    required MailProvider provider,
    required String email,
  }) async {
    await _mailbox.disconnect(provider: provider, email: email);
    if (!mounted) return;
    setState(() {
      _mailAccounts.removeWhere(
        (account) =>
            account.provider == provider &&
            account.email.toLowerCase() == email.trim().toLowerCase(),
      );
    });
  }

  Future<void> _buyGuided() async {
    final run = _selected;
    if (run == null) return;
    setState(() {
      _purchasing = true;
      _purchaseError = false;
    });
    try {
      final entitlement = await _purchase.purchaseRun(
        oldEmail: run.oldEmail,
        startedOn: run.startedOn,
      );
      if (!mounted) return;
      if (entitlement == null) {
        setState(() => _purchaseError = true);
        return;
      }
      setState(() {
        _entitled = true;
        _purchaseError = false;
      });
    } finally {
      if (mounted) setState(() => _purchasing = false);
    }
  }

  Future<void> _openChangePage() async {
    final account = _account;
    if (account == null) return;
    await _agent.openChangeEmailPage(
      host: account.host,
      path: account.path.isEmpty ? '/' : account.path,
    );
  }

  Future<void> _setAutoReply({
    required MailProvider provider,
    required String email,
    required bool enabled,
  }) async {
    final run = _selected;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _mailboxBusy = true;
      _mailboxActionNote = null;
      _mailboxError = null;
    });
    try {
      await _agent.setAutoReply(
        provider: provider,
        mailboxEmail: email,
        newAddress: run?.newEmail ?? '',
        enabled: enabled,
        userApproved: true,
      );
      if (!mounted) return;
      setState(() => _mailboxActionNote = l10n.autoReplyDone);
    } catch (_) {
      if (!mounted) return;
      setState(() => _mailboxActionNote = l10n.autoReplyFailed);
    } finally {
      if (mounted) setState(() => _mailboxBusy = false);
    }
  }

  Future<bool> _openVaultCredentials() async {
    final account = _account;
    if (account == null) return false;
    final keeper = _selectedVaultKeeper ?? VaultConnectorId.onePassword;
    return openVaultCredentials(account: account, keeper: keeper);
  }

  Future<EphemeralCredentials?> _revealVaultCredentials() async {
    final account = _account;
    if (account == null) return null;
    final keeper = _selectedVaultKeeper ?? VaultConnectorId.onePassword;
    return revealEphemeralCredentials(account: account, keeper: keeper);
  }

  AccountItem? get _account {
    final run = _selected;
    if (run == null || _accountId == null) return null;
    for (final account in run.accounts) {
      if (account.id == _accountId) return account;
    }
    return null;
  }

  Future<void> _suggest() async {
    final account = _account;
    if (account == null || !_aiSettings.hasKey) return;
    final run = _selected;
    final hosts = run == null
        ? const <String>[]
        : [
            for (final item in run.accounts)
              if (item.host != account.host) item.host,
          ];
    try {
      final suggestion = await _aiClient.suggestSteps(
        settings: _aiSettings,
        host: account.host,
        inventoryHosts: hosts,
      );
      if (!mounted) return;
      setState(() {
        _pendingSuggestion = suggestion;
        _suggestionAccountId = account.id;
      });
    } on AiClientException {
      // Stay quiet in UI for now; suggestion simply does not appear.
    }
  }

  void _approveSuggestion() {
    final account = _account;
    final suggestion = _pendingSuggestion;
    if (account == null ||
        suggestion == null ||
        _suggestionAccountId != account.id) {
      return;
    }
    _changeAccount(
      account.copyWith(
        path: suggestion.path,
        steps: suggestion.steps,
        clearSaved: true,
      ),
    );
    setState(_clearSuggestion);
  }

  Future<void> _remove() async {
    final run = _selected;
    if (run == null) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.removeMoveTitle, style: Imoved.title.copyWith(fontSize: 24)),
        content: Text(l10n.removeMoveBody, style: Imoved.body),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.keepIt),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.remove),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() {
      _runs = [for (final current in _runs) if (current.id != run.id) current];
      _selectedId = _runs.isEmpty ? null : _runs.first.id;
      _accountId = null;
      _showingStart = _runs.isEmpty;
      _importErrorCode = null;
      _importNote = null;
      _clearSuggestion();
    });
    await _persist();
  }

  Future<void> _startFresh() async {
    try {
      await _store.save(const []);
    } catch (_) {
      // Keep the error screen. A failed write used to look like a dead button.
      return;
    }
    if (!mounted) return;
    setState(() {
      _loadError = false;
      _runs = [];
      _showingStart = true;
      _showingSettings = false;
      _showingMailbox = false;
      _entitled = false;
    });
  }

  Future<void> _saveAi(AiSettings settings) async {
    await _aiKeys.save(settings);
    if (!mounted) return;
    setState(() {
      _aiSettings = settings;
      _showingSettings = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final locales = materialRenderableLocales();
    return MaterialApp(
      title: brandName,
      debugShowCheckedModeBanner: false,
      theme: Imoved.theme(),
      scrollBehavior: const ImovedScrollBehavior(),
      locale: widget.locale,
      supportedLocales: locales,
      localeListResolutionCallback: (localesRequested, supported) {
        final requested = localesRequested?.isNotEmpty == true
            ? localesRequested!.first
            : const Locale('en');
        return resolveAppLocale(requested, supported);
      },
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        if (!Imoved.ipadShell || child == null) return child ?? const SizedBox.shrink();
        // iPad HIG: body closer to 17pt than dense desktop 15pt.
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(Imoved.typeScale),
          ),
          child: child,
        );
      },
      home: _home(),
    );
  }

  Widget _home() {
    if (!_startupDone) {
      return StartupSplash(
        skip: !widget.showStartupAnimation,
        onFinished: () {
          if (mounted) setState(() => _startupDone = true);
        },
      );
    }
    // Blank hold if load is still finishing — never a second static logo.
    if (!_ready) {
      return const ColoredBox(color: Imoved.paper);
    }
    return _scaffold();
  }

  void _openMailbox() {
    setState(() {
      _showingMailbox = true;
      _showingSettings = false;
      _accountId = null;
      _clearSuggestion();
    });
    _toTop();
  }

  void _openSettings() {
    setState(() {
      _showingSettings = true;
      _showingMailbox = false;
      _accountId = null;
      _clearSuggestion();
    });
    _toTop();
  }

  Widget _scaffold() {
    return Builder(
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        if (_loadError) {
          return _LoadError(
            message: l10n.loadError,
            onStartFresh: _startFresh,
          );
        }
        final run = _selected;
        final account = _account;
        final open = run?.isOpenOn(_today) ?? false;
        final emptyHome = _runs.isEmpty &&
            !_showingSettings &&
            !_showingMailbox &&
            (_showingStart || run == null);

        Widget page;
        if (_showingMailbox) {
          page = MailboxPage(
            oauthConfigured: _mailbox.configuredFor,
            connectedAccounts: List.of(_mailAccounts),
            onConnectOauth: _connectMailbox,
            onConnectImap: _connectImapMailbox,
            onDisconnect: _disconnectMailbox,
            onBack: () => setState(() {
              _showingMailbox = false;
              _mailboxActionNote = null;
            }),
            onImportOutlookDesktop: outlookDesktopSupported()
                ? _importFromOutlookDesktop
                : null,
            onSetAutoReply: _mailAccounts.any((a) => !a.provider.usesImap)
                ? _setAutoReply
                : null,
            newAddress: _selected?.newEmail,
            suggestedProvider: _selected == null
                ? null
                : detectMailProvider(_selected!.oldEmail),
            busy: _mailboxBusy,
            errorCode: _mailboxError,
            actionNote: _mailboxActionNote,
          );
        } else if (_showingSettings) {
          page = SettingsPage(
            settings: _aiSettings,
            onSave: _saveAi,
            onBack: () => setState(() => _showingSettings = false),
            vaultKeepers: _vaultKeeperChoices,
            selectedVaultKeeper: _selectedVaultKeeper,
            onSelectVaultKeeper: _selectVaultKeeper,
            onRecheckVaultLink: _recheckVaultLink,
            onInstallVaultCli: _installVaultCli,
            onUnlockVaultHelp: _unlockVaultHelp,
            vaultBusy: _vaultSetupBusy,
            vaultNote: _localizedVaultExportNote(l10n),
          );
        } else if (_showingStart || run == null) {
          page = StartPage(
            onStart: _start,
            priceSource: _price,
            hero: emptyHome,
          );
        } else if (account != null && _guided && open) {
          page = AccountPage(
            key: ValueKey(account.id),
            account: account,
            editable: true,
            onBack: () => setState(() {
              _accountId = null;
              _clearSuggestion();
            }),
            newEmail: run.newEmail,
            onChanged: _changeAccount,
            pendingSuggestion:
                _suggestionAccountId == account.id ? _pendingSuggestion : null,
            onSuggest: _aiSettings.hasKey ? _suggest : null,
            onApproveSuggestion: _approveSuggestion,
            onDiscardSuggestion: () => setState(_clearSuggestion),
            aiConfigured: _aiSettings.hasKey,
            onOpenChangePage: _openChangePage,
            playbookShared: _playbookShared,
            vaultKeepers: _vaultKeeperChoices,
            selectedVaultKeeper: _selectedVaultKeeper,
            onSelectVaultKeeper: _selectVaultKeeper,
            onUpdateInVault: _updateInVault,
            vaultUpdateBusy: _vaultUpdateBusy,
            vaultSetupBusy: _vaultSetupBusy,
            onRecheckVaultLink: _recheckVaultLink,
            onInstallVaultCli: _installVaultCli,
            onUnlockVaultHelp: _unlockVaultHelp,
            onOpenVaultCredentials: _openVaultCredentials,
            onRevealVaultCredentials:
                (_selectedVaultKeeper == null ||
                        _selectedVaultKeeper == VaultConnectorId.onePassword)
                    ? _revealVaultCredentials
                    : null,
            onCreateVaultImport: _createVaultImportReady,
            onExportVaultUpdates: _exportVaultUpdates,
            vaultNote: _localizedVaultExportNote(l10n),
          );
        } else if (account != null && !open) {
          page = AccountPage(
            key: ValueKey('read-${account.id}'),
            account: account,
            editable: false,
            newEmail: run.newEmail,
            onBack: () => setState(() => _accountId = null),
            onChanged: (_) {},
            playbookShared: _playbookShared,
            vaultKeepers: _vaultKeeperChoices,
            selectedVaultKeeper: _selectedVaultKeeper,
            onSelectVaultKeeper: _selectVaultKeeper,
            onUpdateInVault: accountsNeedingVaultUpdate(run.accounts).isEmpty
                ? null
                : _updateInVault,
            vaultUpdateBusy: _vaultUpdateBusy,
            vaultSetupBusy: _vaultSetupBusy,
            onRecheckVaultLink: _recheckVaultLink,
            onInstallVaultCli: _installVaultCli,
            onUnlockVaultHelp: _unlockVaultHelp,
            onOpenVaultCredentials: _openVaultCredentials,
            onRevealVaultCredentials:
                (_selectedVaultKeeper == null ||
                        _selectedVaultKeeper == VaultConnectorId.onePassword)
                    ? _revealVaultCredentials
                    : null,
            onCreateVaultImport:
                accountsNeedingVaultUpdate(run.accounts).isEmpty
                    ? null
                    : _createVaultImportReady,
            onExportVaultUpdates:
                accountsNeedingVaultUpdate(run.accounts).isEmpty
                    ? null
                    : _exportVaultUpdates,
            vaultNote: _localizedVaultExportNote(l10n),
          );
        } else if (account != null) {
          page = PurchasePage(
            run: run,
            onBack: () => setState(() => _accountId = null),
            priceSource: _price,
            onPurchase: _buyGuided,
            purchasing: _purchasing,
            purchaseError: _purchaseError,
            storeAvailable: _storeAvailable,
            storeDisplayPrice: _storeDisplayPrice,
            hideUnavailableStoreCopy: widget.screenshotStage != null,
          );
        } else {
          page = RunPage(
            run: run,
            today: _today,
            note: _localizedImportNote(l10n),
            error: _importErrorCode == null
                ? null
                : l10n.csvError(_importErrorCode!),
            onImport: _import,
            onPickFile: _pickCsvFile,
            onOpen: (item) {
              if (!open && item.outcome == Outcome.unset) return;
              setState(() {
                _accountId = item.id;
                _clearSuggestion();
              });
              _toTop();
              _offerPlaybookGuidance(item);
            },
            onRemove: _remove,
            mailboxConnected: _mailboxConnected,
            rankingBusy: _rankingBusy,
            rankingNote: _localizedRankingNote(l10n),
            onRankFromMailbox: _rankFromMailbox,
            onRankFromOutlookDesktop: outlookDesktopSupported()
                ? _rankFromOutlookDesktop
                : null,
            onOpenMailbox: _openMailbox,
            vaultKeepers: _vaultKeeperChoices,
            selectedVaultKeeper: _selectedVaultKeeper,
            onSelectVaultKeeper: _selectVaultKeeper,
            onUpdateInVault: _updateInVault,
            vaultUpdateBusy: _vaultUpdateBusy,
            vaultSetupBusy: _vaultSetupBusy,
            onRecheckVaultLink: _recheckVaultLink,
            onInstallVaultCli: _installVaultCli,
            onUnlockVaultHelp: _unlockVaultHelp,
            onCreateVaultImport: _createVaultImportReady,
            onExportVaultUpdates: _exportVaultUpdates,
            vaultExportNote: _localizedVaultExportNote(l10n),
            onPullFromVault: _importFromVault,
            vaultPullBusy: _vaultPullBusy,
            onOpenSettings: _openSettings,
            onFindPeople: _findPeopleFromMailbox,
            onFindPeopleFromOutlook: outlookDesktopSupported()
                ? _findPeopleFromOutlookDesktop
                : null,
            onNotifyPerson: _notifyHumanSender,
            peopleBusy: _peopleBusy,
            peopleNote: _localizedPeopleNote(l10n),
            canSendNotices: _canSendNotices,
          );
        }

        final content = SelectionArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            child: KeyedSubtree(
              key: ValueKey(
                '$_showingMailbox$_showingSettings$_showingStart$_selectedId$_accountId$emptyHome',
              ),
              child: page,
            ),
          ),
        );

        Widget pageScroll({required EdgeInsetsGeometry padding}) {
          return Scrollbar(
            controller: _scroll,
            child: SingleChildScrollView(
              controller: _scroll,
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,
              padding: padding,
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: content,
              ),
            ),
          );
        }

        void newMove() {
          setState(() {
            _showingStart = true;
            _showingSettings = false;
            _showingMailbox = false;
            _accountId = null;
            _clearSuggestion();
          });
          _toTop();
        }

        MoveRail moveRail({Key? key, double? width}) {
          return MoveRail(
            key: key,
            width: width,
            runs: _runs,
            selectedId: _showingStart ||
                    _showingSettings ||
                    _showingMailbox
                ? null
                : _selectedId,
            today: _today,
            showNewMove: _runs.isNotEmpty,
            onNewMove: () {
              _scaffoldKey.currentState?.closeDrawer();
              newMove();
            },
            onSelect: (id) {
              _scaffoldKey.currentState?.closeDrawer();
              _select(id);
            },
            onMailbox: () {
              _scaffoldKey.currentState?.closeDrawer();
              _openMailbox();
            },
            onSettings: () {
              _scaffoldKey.currentState?.closeDrawer();
              _openSettings();
            },
          );
        }

        final compact =
            MediaQuery.sizeOf(context).width < Imoved.compactBreakpoint;

        if (compact) {
          return Scaffold(
            key: _scaffoldKey,
            drawer: Drawer(
              backgroundColor: const Color(0xFF0B0B0E),
              width: 280,
              child: moveRail(key: const Key('move-rail-drawer'), width: 280),
            ),
            body: AppCanvas(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CompactShellBar(
                    onOpenMoves: () =>
                        _scaffoldKey.currentState?.openDrawer(),
                    onMailbox: _openMailbox,
                    onSettings: _openSettings,
                  ),
                  if (_devNote && _guided)
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        24,
                        12,
                        24,
                        0,
                      ),
                      child: Text(
                        l10n.developmentNote,
                        style: Imoved.label,
                      ),
                    ),
                  Expanded(
                    child: pageScroll(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        24,
                        20,
                        24,
                        56,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return Scaffold(
          body: Row(
            children: [
              moveRail(key: const Key('move-rail')),
              Expanded(
                child: AppCanvas(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_devNote && _guided)
                        Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            48,
                            18,
                            48,
                            0,
                          ),
                          child: Text(
                            l10n.developmentNote,
                            style: Imoved.label,
                          ),
                        ),
                      Expanded(
                        child: pageScroll(
                          padding: Imoved.ipadShell
                              ? const EdgeInsetsDirectional.fromSTEB(
                                  36,
                                  32,
                                  36,
                                  64,
                                )
                              : Imoved.macShell
                                  ? const EdgeInsetsDirectional.fromSTEB(
                                      40,
                                      28,
                                      44,
                                      56,
                                    )
                                  : const EdgeInsetsDirectional.fromSTEB(
                                      48,
                                      36,
                                      48,
                                      72,
                                    ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onStartFresh});

  final String message;
  final VoidCallback onStartFresh;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ColoredBox(
      color: Imoved.paper,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BrandMark(size: 36),
              const SizedBox(height: 24),
              Text(message, style: Imoved.body),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: onStartFresh,
                child: Text(l10n.startFresh),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
