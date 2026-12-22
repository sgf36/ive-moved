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
import 'package:ive_moved/login/change_channel.dart';
import 'package:ive_moved/mail/forward_headers.dart';
import 'package:ive_moved/mail/human_senders.dart';
import 'package:ive_moved/mail/http_client.dart';
import 'package:ive_moved/mail/inventory.dart';
import 'package:ive_moved/mail/io_mail_http.dart';
import 'package:ive_moved/mail/mailbox_service.dart';
import 'package:ive_moved/mail/oauth_flow.dart';
import 'package:ive_moved/mail/outlook_desktop.dart';
import 'package:ive_moved/mail/providers.dart';
import 'package:ive_moved/mail/token_store.dart';
import 'package:ive_moved/mail/verification_mail.dart';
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
import 'package:ive_moved/review/review_prompt.dart';
import 'package:ive_moved/review/review_store.dart';
import 'package:ive_moved/review/store_review.dart';
import 'package:ive_moved/store.dart';
import 'package:ive_moved/theme.dart';
import 'package:ive_moved/vault/connector.dart';
import 'package:ive_moved/vault/connectors.dart';
import 'package:ive_moved/vault/credentials.dart';
import 'package:ive_moved/vault/prefs.dart';
import 'package:ive_moved/vault/ref.dart';
import 'package:ive_moved/vault/setup.dart';
import 'package:ive_moved/widgets/draft_mail_dialog.dart';
import 'package:ive_moved/widgets/vault_connection_panel.dart';
import 'package:ive_moved/vault_csv.dart';
import 'package:ive_moved/vault_update.dart';
import 'package:ive_moved/widgets.dart';
import 'package:ive_moved/widgets/startup_splash.dart';
import 'package:ive_moved/work_progress.dart';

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
    this.outlookDesktop,
    this.storeReview,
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

  /// Store-screenshot landing: `start`, `setup`, `run`, `people`, `account`,
  /// `mailbox`, `purchase`.
  final String? screenshotStage;

  /// Tests inject fake keepers. Production uses [allVaultConnectors].
  final List<VaultConnector>? vaultConnectors;
  final VaultPrefsStore? vaultPrefs;

  /// Tests inject a fake reader so Draft selected does not touch Outlook COM.
  final OutlookDesktopReader? outlookDesktop;

  /// Tests inject a fake store-review client. Production uses the official APIs.
  final StoreReviewClient? storeReview;

  @override
  State<IveMovedApp> createState() => _IveMovedAppState();
}

class _IveMovedAppState extends State<IveMovedApp> {
  late final RunStore _store = widget.store ?? FileRunStore();
  late final JobTimesStore _jobTimes = widget.store is MemoryStore
      ? MemoryJobTimesStore()
      : FileJobTimesStore();
  late final AiKeyStore _aiKeys = widget.aiKeyStore ?? FileAiKeyStore();
  late final PriceSource _price = widget.priceSource ?? PriceSource();
  late final AiTransport _transport = widget.aiTransport ?? IoAiTransport();
  late final AiClient _aiClient = AiClient(transport: _transport);
  late final PurchaseService _purchase =
      widget.purchase ??
      FilePurchaseService(
        appleProductId: widget.config.appleProductId,
        microsoftStoreProductId: widget.config.microsoftStoreProductId,
      );
  late final MailboxService _mailbox = MailboxService(
    config: widget.config.oauth,
    http: widget.mailHttp ?? IoMailHttp(),
    tokens: widget.mailTokens ?? FileMailTokenStore(),
  );
  late final OutlookDesktopReader _outlookDesktop =
      widget.outlookDesktop ?? OutlookDesktopReader();
  late final List<VaultConnector> _vaultConnectors =
      widget.vaultConnectors ?? allVaultConnectors();
  late final VaultPrefsStore _vaultPrefs =
      widget.vaultPrefs ??
      (widget.store is MemoryStore ? MemoryVaultPrefs() : FileVaultPrefs());
  late final PlaybookClient _playbook = PlaybookClient(
    transport: _transport,
    baseUrl: widget.config.playbookBaseUrl,
  );
  late final ReviewPromptController _reviewPrompts = ReviewPromptController(
    client: widget.storeReview ?? PlatformStoreReview(),
    store: widget.store is MemoryStore
        ? MemoryReviewPromptStore()
        : FileReviewPromptStore(),
    blocked:
        widget.screenshotStage != null ||
        (widget.store is MemoryStore && widget.storeReview == null),
  );
  late final ConsentAgent _agent = ConsentAgent(mailbox: _mailbox);
  final _scroll = ScrollController();
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  /// Dialogs and localizations live under [MaterialApp]. This State's
  /// [context] sits above that, so a tap that uses it looks like a dead button.
  BuildContext? get _uiContext {
    final host = _scaffoldKey.currentContext;
    if (host == null || !host.mounted) return null;
    return host;
  }

  var _ready = false;
  var _loadError = false;
  List<MigrationRun> _runs = [];
  String? _selectedId;
  String? _accountId;
  var _showingStart = true;
  var _showingSettings = false;
  var _showingMailbox = false;

  /// After Mailbox closes, reopen the run on Setup instead of Logins.
  var _resumeOnSetup = false;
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
  var _verifyBusy = false;
  String? _verifyNote;
  String? _verifyAccountId;
  List<RecentMail> _verifyMails = const [];
  var _notifyBusy = false;
  var _providerAskBusy = false;
  String? _providerAskNote;
  var _showingPurchase = false;
  String? _peopleNote;
  WorkTick? _workProgress;
  String? _vaultExportNote;
  var _vaultUpdateBusy = false;
  var _vaultSetupBusy = false;
  var _vaultPullBusy = false;
  Map<String, DateTime> _appJobTimes = {};
  VaultConnectorId? _selectedVaultKeeper;
  List<VaultKeeperChoice> _vaultKeeperChoices = const [];
  Timer? _playbookSaveDebounce;

  void _setProgress(WorkTick tick) {
    if (!mounted) return;
    setState(() => _workProgress = tick);
  }

  DateTime get _today => widget.clock?.call() ?? DateTime.now();
  bool get _guided => widget.guidedStepsOpen ?? (_entitled || !kReleaseMode);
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
    _reviewPrompts.dispose();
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
      final jobTimes = await _jobTimes.load();
      if (!mounted) return;
      setState(() {
        _runs = [
          for (final run in runs)
            _withRankedMail(_withCatalog(_withFilteredPeople(run))),
        ];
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
        _appJobTimes = jobTimes;
        _ready = true;
        _applyScreenshotStage();
      });
      final selected = _selected;
      if (selected != null && selected.mailRead) {
        if (selected.accounts.isEmpty) {
          _rankingNote = 'rank_need_logins';
        } else if (selected.mailActivity.isEmpty &&
            selected.accounts.every((account) => account.mailHits == 0)) {
          _rankingNote = 'rank_again';
        }
      }
      if (_runs.any((run) {
        for (final original in runs) {
          if (original.id == run.id &&
              original.people.length != run.people.length) {
            return true;
          }
        }
        return false;
      })) {
        try {
          await _persist();
        } catch (_) {}
      }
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
    final firstAccountId = (run == null || run.accounts.isEmpty)
        ? null
        : run.accounts.first.id;
    _showingSettings = false;
    switch (stage) {
      case 'start':
        _showingStart = true;
        _showingMailbox = false;
        _accountId = null;
        _selectedId = null;
      case 'run':
      case 'setup':
      case 'people':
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
      final direct =
          connector.writeKind == VaultWriteKind.direct &&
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
      _workProgress = const WorkTick(phase: WorkPhase.vaultSetup);
    });
    try {
      await _refreshVaultKeepers();
      await _markAppJob('vaultSetup');
    } finally {
      if (mounted) {
        setState(() {
          _vaultSetupBusy = false;
          _workProgress = null;
        });
      }
    }
  }

  Future<void> _installVaultCli() async {
    final id = _selectedVaultKeeper ?? VaultConnectorId.onePassword;
    setState(() {
      _vaultSetupBusy = true;
      _vaultExportNote = null;
      _workProgress = const WorkTick(phase: WorkPhase.vaultSetup);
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
      if (result.ok) await _markAppJob('vaultSetup');
    } finally {
      if (mounted) {
        setState(() {
          _vaultSetupBusy = false;
          _workProgress = null;
        });
      }
    }
  }

  Future<void> _unlockVaultHelp() async {
    final id = _selectedVaultKeeper ?? VaultConnectorId.onePassword;
    setState(() {
      _vaultSetupBusy = true;
      _vaultExportNote = null;
      _workProgress = const WorkTick(phase: WorkPhase.vaultSetup);
    });
    try {
      final opened = await openVaultUnlockHelp(id);
      if (!mounted) return;
      setState(
        () => _vaultExportNote = opened
            ? 'vault_setup:unlock_opened'
            : 'vault_setup:install_failed',
      );
      if (opened) await _markAppJob('vaultSetup');
    } finally {
      if (mounted) {
        setState(() {
          _vaultSetupBusy = false;
          _workProgress = null;
        });
      }
    }
  }

  VaultConnector get _activeVaultConnector {
    final id = _selectedVaultKeeper ?? VaultConnectorId.onePassword;
    return connectorById(_vaultConnectors, id) ?? _vaultConnectors.first;
  }

  Future<void> _persist() => _store.save(_runs);

  Future<void> _markMoveJob(String job) async {
    final run = _selected;
    if (run == null) return;
    final when = DateTime.now();
    setState(() {
      _runs = [
        for (final current in _runs)
          if (current.id == run.id) current.markJobDone(job, when) else current,
      ];
    });
    await _persist();
  }

  void _maybeAskForStoreReview() {
    // Do not hold the progress UI for the store card.
    unawaited(_reviewPrompts.recordSuccessfulMoment());
  }

  Future<void> _markAppJob(String job) async {
    final when = DateTime.now();
    setState(() => _appJobTimes = {..._appJobTimes, job: when});
    await _jobTimes.save(_appJobTimes);
  }

  void _toTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _start(
    String oldEmail,
    String newEmail, {
    required bool alreadyForwards,
  }) {
    final run = MigrationRun(
      id: 'm${_today.microsecondsSinceEpoch}',
      oldEmail: oldEmail,
      newEmail: newEmail,
      startedOn: dateOnly(_today),
      alreadyForwards: alreadyForwards,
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

  Future<void> _setMailboxAlias(String connectedEmail, String role) async {
    final run = _selected;
    if (run == null) return;
    final box = connectedEmail.trim().toLowerCase();
    final nextRole = role.trim().toLowerCase();
    if (box.isEmpty || !mailboxAliasRoles.contains(nextRole)) return;
    if (run.mailboxAliases[box] == nextRole) return;
    setState(() {
      _runs = [
        for (final current in _runs)
          if (current.id == run.id)
            run.copyWith(mailboxAliases: {...run.mailboxAliases, box: nextRole})
          else
            current,
      ];
    });
    await _persist();
  }

  Future<void> _setAlreadyForwards(bool value) async {
    final run = _selected;
    if (run == null || run.alreadyForwards == value) return;
    setState(() {
      _runs = [
        for (final current in _runs)
          if (current.id == run.id)
            run.copyWith(alreadyForwards: value)
          else
            current,
      ];
    });
    await _persist();
  }

  void _select(String id) {
    setState(() {
      _selectedId = id;
      _accountId = null;
      _showingStart = false;
      _showingSettings = false;
      _showingMailbox = false;
      _resumeOnSetup = false;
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
    setState(() {
      _workProgress = const WorkTick(phase: WorkPhase.importing);
    });
    try {
      final result = parseVaultCsv(csv);
      if (!result.ok) {
        setState(() {
          _importErrorCode = result.errorCode;
          _importNote = null;
        });
        return;
      }
      final merged = _rankedAfterImport(run, _merge(run, result.accounts));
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
        _rankingNote = _rankingNoteAfterImport(run, merged);
      });
      await _persist();
      await _markMoveJob('importing');
    } finally {
      if (mounted) setState(() => _workProgress = null);
    }
  }

  Future<void> _importFromVault() async {
    final run = _selected;
    if (run == null) return;
    final connector = _activeVaultConnector;
    setState(() {
      _vaultPullBusy = true;
      _importErrorCode = null;
      _importNote = null;
      _workProgress = const WorkTick(phase: WorkPhase.vaultPull);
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
      final merged = _rankedAfterImport(run, _merge(run, result.accounts));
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
        _rankingNote = _rankingNoteAfterImport(run, merged);
      });
      await _persist();
      await _markMoveJob('vaultPull');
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
      if (mounted) {
        setState(() {
          _vaultPullBusy = false;
          _workProgress = null;
        });
      }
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
    if (note == 'rank_need_logins') return l10n.rankNeedLogins;
    if (note == 'rank_again') return l10n.rankAgainAfterLogins;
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
    if (note == 'people_preparing') return l10n.peoplePreparingSend;
    if (note == 'people_sent') return l10n.draftNoticeSent;
    if (note == 'people_send_failed') return l10n.draftNoticeSendFailed;
    return note;
  }

  String? _localizedProviderNote(AppLocalizations l10n) {
    final note = _providerAskNote;
    if (note == null) return null;
    if (note.startsWith('provider_found:')) {
      final count = int.tryParse(note.split(':')[1]) ?? 0;
      if (count <= 0) return l10n.providerAskNone;
      return l10n.providerAskFound(count);
    }
    if (note.startsWith('provider_sent:')) {
      final parts = note.split(':');
      final sent = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
      final total = int.tryParse(parts.length > 2 ? parts[2] : '') ?? sent;
      return l10n.providerAskSentCount(sent, total);
    }
    if (note == 'provider_send_failed') return l10n.providerAskSendFailed;
    return note;
  }

  bool _requestGuided() {
    if (_guided) return true;
    setState(() => _showingPurchase = true);
    return false;
  }

  MigrationRun _withCatalog(MigrationRun run) {
    return run.copyWith(
      accounts: applyCatalogHints(
        run.accounts,
        oldEmail: run.oldEmail,
        newEmail: run.newEmail,
      ),
    );
  }

  MigrationRun _withRankedMail(MigrationRun run) {
    if (run.mailActivity.isEmpty || run.accounts.isEmpty) return run;
    return run.copyWith(accounts: _rankedAfterImport(run, run.accounts));
  }

  List<AccountItem> _rankedAfterImport(
    MigrationRun run,
    List<AccountItem> accounts,
  ) {
    if (run.mailActivity.isEmpty) {
      return sortByPriority(accounts, run.oldEmail);
    }
    final activity = activityFromMailStamps(run.mailActivity);
    return sortByPriority(
      applyMailActivity(accounts, activity),
      run.oldEmail,
      activity: activity,
    );
  }

  String? _rankingNoteAfterImport(
    MigrationRun run,
    List<AccountItem> accounts,
  ) {
    if (!run.mailRead) return _rankingNote;
    if (run.mailActivity.isEmpty) {
      return accounts.isEmpty ? _rankingNote : 'rank_again';
    }
    final boosted = accounts.where((account) => account.mailHits > 0).length;
    return 'ranked:$boosted:${accounts.length}';
  }

  MigrationRun _withFilteredPeople(MigrationRun run) {
    return run.copyWith(
      people: humanSendersFromCorrespondents(
        [
          for (final person in run.people)
            MailCorrespondent(
              email: person.email,
              displayName: person.displayName,
              messageCount: person.messageCount,
              lastSeen: person.lastSeen,
            ),
        ],
        oldEmail: run.oldEmail,
        newEmail: run.newEmail,
        previouslyNotified: run.people,
      ),
    );
  }

  bool get _canSendNotices =>
      _mailAccounts.isNotEmpty || outlookDesktopSupported();

  Future<void> _rememberSendFrom(MigrationRun run, String email) async {
    final trimmed = email.trim().toLowerCase();
    if (trimmed.isEmpty) return;
    if ((run.sendFromEmail ?? '').trim().toLowerCase() == trimmed) return;
    setState(() {
      _runs = [
        for (final current in _runs)
          if (current.id == run.id)
            current.copyWith(sendFromEmail: trimmed)
          else
            current,
      ];
    });
    await _persist();
  }

  bool _sendAccountBelongs(MigrationRun run, String email) {
    final box = email.trim().toLowerCase();
    if (box.isEmpty || !box.contains('@')) return false;
    if (run.outlookEmails.any((item) => item.trim().toLowerCase() == box)) {
      return true;
    }
    if (sameEmail(box, run.oldEmail) || sameEmail(box, run.newEmail)) {
      return true;
    }
    final role = run.mailboxAliases[box];
    return role == 'leaving' || role == 'arriving';
  }

  Future<List<_SendMailboxChoice>> _collectSendChoices({
    required MigrationRun run,
    bool includeOutlook = true,
  }) async {
    final choices = <_SendMailboxChoice>[];
    final seen = <String>{};
    void add(_SendMailboxChoice choice) {
      final key = choice.email.trim().toLowerCase();
      if (key.isEmpty || !key.contains('@') || !seen.add(key)) return;
      choices.add(
        _SendMailboxChoice(
          email: key,
          displayName: choice.displayName,
          provider: choice.provider,
        ),
      );
    }

    for (final account in _mailAccounts) {
      if (!_sendAccountBelongs(run, account.email)) continue;
      add(
        _SendMailboxChoice(
          email: account.email,
          displayName: account.email,
          provider: account.provider,
        ),
      );
    }
    // Graph/Gmail/IMAP on the new address must not hide the leaving inbox
    // when that inbox is only available through classic Outlook Desktop.
    if (includeOutlook && outlookDesktopSupported()) {
      try {
        final outlook = await _outlookDesktop.listAccounts().timeout(
          const Duration(seconds: 8),
        );
        for (final account in outlook) {
          if (!_sendAccountBelongs(run, account.email)) continue;
          add(
            _SendMailboxChoice(
              email: account.email,
              displayName: account.displayName,
            ),
          );
        }
      } on OutlookDesktopException {
        // Graph/Gmail/IMAP can still send without classic Outlook.
      } on TimeoutException {
        // Do not hang Notify if Outlook COM does not answer.
      }
    }
    return choices;
  }

  Future<T?> _pickListedAccount<T>({
    required String title,
    required String body,
    required List<T> choices,
    required String Function(T) emailOf,
    required String Function(T) nameOf,
    bool forceAsk = false,
  }) async {
    if (!mounted || choices.isEmpty) return null;
    if (!forceAsk && choices.length == 1) return choices.single;
    final host = _uiContext;
    if (host == null) return null;
    final l10n = AppLocalizations.of(host);
    return showDialog<T>(
      context: host,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(body, style: Imoved.quiet),
              const SizedBox(height: 12),
              for (final choice in choices)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(emailOf(choice), style: Imoved.body),
                  subtitle: nameOf(choice).trim().isEmpty
                      ? null
                      : Text(nameOf(choice), style: Imoved.quiet),
                  onTap: () => Navigator.pop(context, choice),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.draftNoticeCancel),
          ),
        ],
      ),
    );
  }

  T? _preferredChoice<T>({
    required List<T> choices,
    required String Function(T) emailOf,
    required MigrationRun run,
  }) {
    if (choices.isEmpty) return null;
    final want = preferredSendEmail(
      choices: [for (final choice in choices) emailOf(choice)],
      oldEmail: run.oldEmail,
      aliases: run.mailboxAliases,
      remembered: run.sendFromEmail,
    );
    if (want == null) return null;
    for (final choice in choices) {
      if (emailOf(choice).trim().toLowerCase() == want) return choice;
    }
    return null;
  }

  Future<_SendMailboxChoice?> _chooseSendMailbox({
    required MigrationRun run,
    required AppLocalizations l10n,
    required String emptyTitle,
    required String emptyBody,
    bool allowMissing = false,
    bool requireLeavingConfirm = false,
  }) async {
    setState(() => _providerAskBusy = true);
    var choices = <_SendMailboxChoice>[];
    try {
      choices = await _collectSendChoices(run: run);
    } catch (_) {
      if (!mounted) return null;
      setState(() => _providerAskBusy = false);
      await _alert(emptyTitle, l10n.providerAskSendFailed);
      return null;
    } finally {
      if (mounted) setState(() => _providerAskBusy = false);
    }
    if (!mounted) return null;
    if (choices.isEmpty) {
      if (!allowMissing) await _alert(emptyTitle, emptyBody);
      return null;
    }
    final preferred = _preferredChoice(
      choices: choices,
      emailOf: (choice) => choice.email,
      run: run,
    );
    if (preferred != null &&
        (!requireLeavingConfirm ||
            isLeavingSendEmail(
              email: preferred.email,
              oldEmail: run.oldEmail,
              aliases: run.mailboxAliases,
            ))) {
      return preferred;
    }
    return _pickSendAccount(choices: choices, l10n: l10n, forceAsk: true);
  }

  Future<_SendMailboxChoice?> _pickSendAccount({
    required List<_SendMailboxChoice> choices,
    required AppLocalizations l10n,
    bool forceAsk = false,
  }) {
    if (!forceAsk && choices.length == 1) {
      return Future.value(choices.single);
    }
    return _pickListedAccount(
      title: l10n.pickSendAccountTitle,
      body: l10n.pickSendAccountBody,
      choices: choices,
      emailOf: (choice) => choice.email,
      forceAsk: forceAsk,
      nameOf: (choice) {
        if (choice.usesOutlook) {
          final name = choice.displayName.trim();
          if (name.isEmpty || name.toLowerCase() == choice.email) {
            return 'Outlook Desktop';
          }
          return '$name · Outlook Desktop';
        }
        return switch (choice.provider) {
          MailProvider.google => 'Google',
          MailProvider.microsoft => 'Microsoft',
          MailProvider.icloud => 'iCloud',
          MailProvider.yahoo => 'Yahoo',
          MailProvider.aol => 'AOL',
          MailProvider.zoho => 'Zoho',
          MailProvider.fastmail => 'Fastmail',
          MailProvider.gmx => 'GMX',
          MailProvider.other => 'IMAP',
          null => '',
        };
      },
    );
  }

  OutlookDesktopAccount? _preferredOutlookInbox({
    required List<OutlookDesktopAccount> accounts,
    required MigrationRun run,
  }) {
    if (accounts.isEmpty) return null;
    final covering = _coveringEmails(run);
    bool isLeaving(OutlookDesktopAccount account) {
      final email = account.email;
      return sameEmail(email, run.oldEmail) ||
          run.mailboxAliases[email.trim().toLowerCase()] == 'leaving';
    }

    bool isArriving(OutlookDesktopAccount account) {
      final email = account.email;
      return sameEmail(email, run.newEmail) ||
          run.mailboxAliases[email.trim().toLowerCase()] == 'arriving';
    }

    final leavingCovered = mailboxCoversTarget(
      covering,
      run.oldEmail,
      oldEmail: run.oldEmail,
      newEmail: run.newEmail,
      aliases: run.mailboxAliases,
    );
    final arrivingCovered = mailboxCoversTarget(
      covering,
      run.newEmail,
      oldEmail: run.oldEmail,
      newEmail: run.newEmail,
      aliases: run.mailboxAliases,
    );
    if (!leavingCovered) {
      final matches = [
        for (final account in accounts)
          if (isLeaving(account)) account,
      ];
      if (matches.length == 1) return matches.single;
    }
    if (!arrivingCovered) {
      final matches = [
        for (final account in accounts)
          if (isArriving(account)) account,
      ];
      if (matches.length == 1) return matches.single;
    }
    if (accounts.length == 1) return accounts.single;
    return null;
  }

  Future<String?> _resolveOutlookInbox(MigrationRun run) async {
    final accounts = await _outlookDesktop.listAccounts();
    if (accounts.isEmpty) {
      throw const OutlookDesktopException('outlook_no_account');
    }
    final preferred = _preferredOutlookInbox(accounts: accounts, run: run);
    if (preferred != null) return preferred.email;
    if (!mounted) return null;
    final host = _uiContext;
    if (host == null || !host.mounted) return null;
    final l10n = AppLocalizations.of(host);
    final picked = await _pickListedAccount(
      title: l10n.pickInboxAccountTitle,
      body: l10n.pickInboxAccountBody,
      choices: accounts,
      emailOf: (account) => account.email,
      nameOf: (account) => account.displayName.toLowerCase() == account.email
          ? ''
          : account.displayName,
    );
    return picked?.email;
  }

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
      for (final account in accounts) ...[
        '${account.host}|${account.username.toLowerCase()}',
        if ((account.previousUsername ?? '').trim().isNotEmpty)
          '${account.host}|${account.previousUsername!.trim().toLowerCase()}',
      ],
    };
    final hiddenHosts = {
      for (final account in accounts)
        if (account.hidden) account.host.toLowerCase(),
    };
    for (final draft in drafts) {
      if (hiddenHosts.contains(draft.host.toLowerCase())) continue;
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
            nextAccount = nextAccount.copyWith(vaultItemId: draft.vaultItemId);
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
        applyCatalogIfNeeded(
          AccountItem(
            id: 'a$next',
            name: draft.name,
            host: draft.host,
            username: draft.username,
            lastUsed: draft.lastUsed,
            vaultItemId: draft.vaultItemId,
            vaultRef:
                draft.vaultRef ??
                computeVaultRef(host: draft.host, username: draft.username),
          ),
          oldEmail: run.oldEmail,
          newEmail: run.newEmail,
        ),
      );
      next++;
    }
    return sortByPriority(accounts, run.oldEmail);
  }

  bool get _mailboxConnected =>
      _mailAccounts.isNotEmpty ||
      (_selected?.outlookEmails.isNotEmpty ?? false);

  List<String> _coveringEmails([MigrationRun? run]) => mergeMailboxEmails([
    for (final box in _mailAccounts) box.email,
  ], (run ?? _selected)?.outlookEmails ?? const []);

  void _closeMailbox({bool resumeSetup = true}) {
    setState(() {
      _showingMailbox = false;
      _mailboxActionNote = null;
      if (resumeSetup) _resumeOnSetup = true;
    });
    _toTop();
  }

  Future<void> _rememberOutlookInbox(MigrationRun run, String email) async {
    final box = email.trim().toLowerCase();
    if (box.isEmpty || !box.contains('@')) return;
    final already = [
      for (final item in run.outlookEmails) item.trim().toLowerCase(),
    ];
    if (!already.contains(box)) {
      setState(() {
        _runs = [
          for (final current in _runs)
            if (current.id == run.id)
              run.copyWith(outlookEmails: [...already, box])
            else
              current,
        ];
      });
      await _persist();
    }
    await _rememberSendFrom(_selected ?? run, box);
  }

  Future<void> _rankFromMailbox() async {
    final run = _selected;
    if (run == null) return;
    if (_mailAccounts.isEmpty && !outlookDesktopSupported()) return;
    final includePeople = _guided;
    setState(() {
      _rankingBusy = true;
      _rankingNote = null;
      if (includePeople) {
        _peopleBusy = true;
        _peopleNote = null;
      }
      _workProgress = const WorkTick(phase: WorkPhase.readingMail);
    });
    _toTop();
    try {
      final rows = <MailCorrespondent>[];
      final sources = <String>[];
      final apiBoxes = [
        for (final account in _mailAccounts)
          if (mailboxParticipatesInMove(
            mailboxEmail: account.email,
            oldEmail: run.oldEmail,
            newEmail: run.newEmail,
            aliases: run.mailboxAliases,
          ))
            account,
      ];
      var mailboxIndex = 0;
      var mailboxTotal = apiBoxes.length;
      for (final account in apiBoxes) {
        mailboxIndex += 1;
        _setProgress(
          WorkTick(
            phase: run.alreadyForwards == true
                ? WorkPhase.readingHeaders
                : WorkPhase.readingMail,
            mailbox: account.email,
            mailboxIndex: mailboxIndex,
            mailboxTotal: mailboxTotal,
          ),
        );
        rows.addAll(
          await _mailbox.inventory(
            provider: account.provider,
            email: account.email,
            leavingEmail: run.oldEmail,
            arrivingEmail: run.newEmail,
            alreadyForwards: run.alreadyForwards == true,
            mailboxAliases: run.mailboxAliases,
            onProgress: (tick) => _setProgress(
              tick.copyWith(
                mailboxIndex: mailboxIndex,
                mailboxTotal: mailboxTotal,
              ),
            ),
          ),
        );
        sources.add(account.email);
      }
      final leavingOnApi = mailboxCoversTarget(
        [for (final account in _mailAccounts) account.email],
        run.oldEmail,
        oldEmail: run.oldEmail,
        newEmail: run.newEmail,
        aliases: run.mailboxAliases,
      );
      if (outlookDesktopSupported()) {
        try {
          final outlookAccounts = await _outlookDesktop.listAccounts();
          var scannedOutlook = false;
          for (final outlook in outlookAccounts) {
            final inboxEmail = outlook.email.trim();
            if (inboxEmail.isEmpty) continue;
            final alreadyOnApi = _mailAccounts.any(
              (box) => sameEmail(box.email, inboxEmail),
            );
            if (alreadyOnApi) continue;
            if (!mailboxParticipatesInMove(
              mailboxEmail: inboxEmail,
              oldEmail: run.oldEmail,
              newEmail: run.newEmail,
              aliases: run.mailboxAliases,
            )) {
              continue;
            }
            await _rememberOutlookInbox(_selected ?? run, inboxEmail);
            final currentRun = _selected ?? run;
            final scanForwarded = shouldScanForwardedHeaders(
              mailboxEmail: inboxEmail,
              leavingEmail: currentRun.oldEmail,
              arrivingEmail: currentRun.newEmail,
              alreadyForwards: currentRun.alreadyForwards == true,
              aliases: currentRun.mailboxAliases,
            );
            mailboxTotal += 1;
            mailboxIndex += 1;
            _setProgress(
              WorkTick(
                phase: WorkPhase.readingOutlook,
                mailbox: inboxEmail,
                mailboxIndex: mailboxIndex,
                mailboxTotal: mailboxTotal,
              ),
            );
            rows.addAll(
              await _outlookDesktop.listRecentCorrespondents(
                accountEmail: inboxEmail,
                leavingEmail: scanForwarded ? currentRun.oldEmail : null,
                arrivingEmail: scanForwarded ? currentRun.newEmail : null,
                onProgress: (tick) => _setProgress(
                  tick.copyWith(
                    mailboxIndex: mailboxIndex,
                    mailboxTotal: mailboxTotal,
                  ),
                ),
              ),
            );
            sources.add(inboxEmail);
            scannedOutlook = true;
          }
          if (!scannedOutlook && !leavingOnApi) {
            final inboxEmail = await _resolveOutlookInbox(run);
            final alreadyOnApi =
                inboxEmail != null &&
                _mailAccounts.any((box) => sameEmail(box.email, inboxEmail));
            if (inboxEmail != null &&
                !alreadyOnApi &&
                mailboxParticipatesInMove(
                  mailboxEmail: inboxEmail,
                  oldEmail: run.oldEmail,
                  newEmail: run.newEmail,
                  aliases: run.mailboxAliases,
                )) {
              await _rememberOutlookInbox(_selected ?? run, inboxEmail);
              final currentRun = _selected ?? run;
              final scanForwarded = shouldScanForwardedHeaders(
                mailboxEmail: inboxEmail,
                leavingEmail: currentRun.oldEmail,
                arrivingEmail: currentRun.newEmail,
                alreadyForwards: currentRun.alreadyForwards == true,
                aliases: currentRun.mailboxAliases,
              );
              mailboxTotal += 1;
              mailboxIndex += 1;
              rows.addAll(
                await _outlookDesktop.listRecentCorrespondents(
                  accountEmail: inboxEmail,
                  leavingEmail: scanForwarded ? currentRun.oldEmail : null,
                  arrivingEmail: scanForwarded ? currentRun.newEmail : null,
                  onProgress: (tick) => _setProgress(
                    tick.copyWith(
                      mailboxIndex: mailboxIndex,
                      mailboxTotal: mailboxTotal,
                    ),
                  ),
                ),
              );
              sources.add(inboxEmail);
            }
          }
        } catch (_) {
          if (!leavingOnApi) rethrow;
        }
      }
      await _applyMailActivity(
        _selected ?? run,
        activityFromCorrespondents(rows),
      );
      if (includePeople) {
        await _applyHumanSenders(_selected ?? run, rows, sourceEmails: sources);
      }
      await _markMoveJob('mailRead');
      _maybeAskForStoreReview();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _rankingNote = 'rank_failed';
        if (includePeople) _peopleNote = 'people_failed';
      });
    } finally {
      if (mounted) {
        setState(() {
          _rankingBusy = false;
          _peopleBusy = false;
          _workProgress = null;
        });
      }
    }
  }

  Future<void> _rankFromOutlookDesktop() async {
    await _readOutlookDesktop(applyLogins: true, applyPeople: _guided);
  }

  Future<void> _importFromOutlookDesktop() async {
    await _readOutlookDesktop(applyLogins: true, applyPeople: _guided);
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
      _workProgress = const WorkTick(phase: WorkPhase.readingOutlook);
    });
    try {
      final inboxEmail = await _resolveOutlookInbox(run);
      if (inboxEmail == null) return;
      await _rememberOutlookInbox(_selected ?? run, inboxEmail);
      final currentRun = _selected ?? run;
      final scanForwarded = shouldScanForwardedHeaders(
        mailboxEmail: inboxEmail,
        leavingEmail: currentRun.oldEmail,
        arrivingEmail: currentRun.newEmail,
        alreadyForwards: currentRun.alreadyForwards == true,
        aliases: currentRun.mailboxAliases,
      );
      final rows = await _outlookDesktop.listRecentCorrespondents(
        accountEmail: inboxEmail,
        leavingEmail: scanForwarded ? currentRun.oldEmail : null,
        arrivingEmail: scanForwarded ? currentRun.newEmail : null,
        onProgress: _setProgress,
      );
      if (!mounted) return;
      if (applyLogins) {
        await _applyMailActivity(currentRun, activityFromCorrespondents(rows));
      }
      final latest = _selected ?? currentRun;
      if (applyPeople) {
        await _applyHumanSenders(latest, rows, sourceEmails: [inboxEmail]);
      }
      if (_showingMailbox) {
        _closeMailbox();
      }
      await _markMoveJob('mailRead');
      _maybeAskForStoreReview();
    } catch (error) {
      if (!mounted) return;
      final code = error is OutlookDesktopException
          ? error.code
          : 'outlook_failed';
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
          _workProgress = null;
        });
      }
    }
  }

  Future<void> _applyMailActivity(
    MigrationRun run,
    Map<String, HostActivity> activity,
  ) async {
    final latest = _selected?.id == run.id ? _selected! : run;
    final stamped = applyMailActivity(latest.accounts, activity);
    final ranked = sortByPriority(stamped, latest.oldEmail, activity: activity);
    final boosted = ranked.where((account) => account.mailHits > 0).length;
    setState(() {
      _runs = [
        for (final current in _runs)
          if (current.id == latest.id)
            latest.copyWith(
              accounts: ranked,
              mailRead: true,
              mailActivity: stampsFromActivity(activity),
            )
          else
            current,
      ];
      _rankingNote = latest.accounts.isEmpty
          ? 'rank_need_logins'
          : 'ranked:$boosted:${ranked.length}';
    });
    await _persist();
  }

  Future<void> _lookForVerification(AccountItem account) async {
    if (_mailAccounts.isEmpty) {
      setState(() {
        _verifyAccountId = account.id;
        _verifyMails = const [];
        _verifyNote = 'need_inbox';
        _verifyBusy = false;
      });
      return;
    }
    setState(() {
      _verifyAccountId = account.id;
      _verifyBusy = true;
      _verifyNote = null;
      _verifyMails = const [];
      _workProgress = const WorkTick(phase: WorkPhase.verificationLook);
    });
    final rows = <RecentMail>[];
    var failures = 0;
    var boxIndex = 0;
    for (final box in _mailAccounts) {
      boxIndex += 1;
      _setProgress(
        WorkTick(
          phase: WorkPhase.verificationLook,
          mailbox: box.email,
          done: boxIndex,
          total: _mailAccounts.length,
          mailboxIndex: boxIndex,
          mailboxTotal: _mailAccounts.length,
        ),
      );
      try {
        rows.addAll(
          await _mailbox.listRecentMail(
            provider: box.provider,
            email: box.email,
          ),
        );
      } catch (_) {
        failures++;
      }
    }
    if (!mounted) return;
    if (_accountId != account.id) {
      setState(() {
        _verifyBusy = false;
        _workProgress = null;
      });
      return;
    }
    final hits = verificationMailsFor(
      messages: rows,
      host: account.host,
      accountName: account.name,
    );
    setState(() {
      _verifyMails = hits;
      _verifyBusy = false;
      _workProgress = null;
      if (hits.isEmpty) {
        _verifyNote = failures == _mailAccounts.length ? 'failed' : 'none';
      }
    });
    if (failures < _mailAccounts.length) {
      await _markMoveJob('verificationLook');
    }
  }

  Future<void> _applyHumanSenders(
    MigrationRun run,
    List<MailCorrespondent> rows, {
    Iterable<String> sourceEmails = const [],
  }) async {
    final latest = _selected ?? run;
    final people = humanSendersFromCorrespondents(
      rows,
      oldEmail: latest.oldEmail,
      newEmail: latest.newEmail,
      previouslyNotified: latest.people,
    );
    final sources = {
      for (final email in sourceEmails)
        if (email.trim().isNotEmpty) email.trim().toLowerCase(),
    };
    setState(() {
      _runs = [
        for (final current in _runs)
          if (current.id == latest.id)
            latest.copyWith(
              people: people,
              peopleSourceEmails: sources.toList(),
              mailRead: true,
            )
          else
            current,
      ];
      _peopleNote = 'people:${people.length}';
    });
    await _persist();
  }

  Future<void> _notifyHumanSender(HumanSender person) async {
    if (!_requestGuided()) return;
    final run = _selected;
    if (run == null || person.notified || _notifyBusy) return;
    final host = _uiContext;
    if (host == null) return;
    final l10n = AppLocalizations.of(host);
    setState(() {
      _notifyBusy = true;
      _workProgress = const WorkTick(phase: WorkPhase.notify);
    });
    var choices = <_SendMailboxChoice>[];
    try {
      choices = await _collectSendChoices(run: run);
    } catch (_) {
      if (!mounted) return;
      setState(() => _peopleNote = 'people_send_failed');
      await _alert(l10n.draftNoticeTitle, l10n.draftNoticeSendFailed);
      return;
    } finally {
      if (mounted) {
        setState(() {
          _notifyBusy = false;
          _workProgress = null;
        });
      }
    }
    if (!mounted) return;
    if (choices.isEmpty) {
      await _alert(l10n.draftNoticeTitle, l10n.peopleCannotSend);
      return;
    }
    final preferred = _preferredChoice(
      choices: choices,
      emailOf: (choice) => choice.email,
      run: run,
    );
    final leavingPreferred =
        preferred != null &&
        isLeavingSendEmail(
          email: preferred.email,
          oldEmail: run.oldEmail,
          aliases: run.mailboxAliases,
        );
    final choice = leavingPreferred
        ? preferred
        : await _pickSendAccount(choices: choices, l10n: l10n, forceAsk: true);
    if (choice == null || !mounted) return;
    await _rememberSendFrom(_selected ?? run, choice.email);
    if (!mounted || !host.mounted) return;
    final sendingRun = _selected ?? run;
    final draft = _agent.draftNotice(
      recipientEmail: person.email,
      subject: l10n.draftNoticeSubject,
      body: l10n.draftNoticeTemplate(sendingRun.oldEmail, sendingRun.newEmail),
      replyTo: sendingRun.newEmail,
    );
    final confirmed = await showDialog<bool>(
      context: host,
      useRootNavigator: true,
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
              const SizedBox(height: 8),
              Text(l10n.peopleSendFrom(choice.email), style: Imoved.label),
              if (draft.replyTo.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  l10n.peopleSendReplyTo(draft.replyTo),
                  style: Imoved.label,
                ),
              ],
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
      if (choice.usesOutlook) {
        await _outlookDesktop.sendMail(
          to: draft.to,
          subject: draft.subject,
          bodyText: draft.body,
          accountEmail: choice.email,
          replyTo: draft.replyTo,
        );
      } else {
        await _agent.sendNotice(
          provider: choice.provider!,
          mailboxEmail: choice.email,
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
      await _markMoveJob('notify');
      _maybeAskForStoreReview();
    } catch (error) {
      if (!mounted) return;
      setState(() => _peopleNote = 'people_send_failed');
      final detail = error is OutlookDesktopException
          ? (error.detail.trim().isEmpty ? error.code : error.detail.trim())
          : '';
      await _alert(
        l10n.draftNoticeTitle,
        detail.isEmpty
            ? l10n.draftNoticeSendFailed
            : '${l10n.draftNoticeSendFailed} $detail',
      );
    }
  }

  DraftNotice _providerDraft({
    required AccountItem account,
    required MigrationRun run,
    required AppLocalizations l10n,
  }) {
    final to = resolvedSupportEmail(
      account,
      oldEmail: run.oldEmail,
      newEmail: run.newEmail,
    );
    final subjectTemplate = (run.providerDraftSubject ?? '').trim().isEmpty
        ? l10n.providerAskSubject('{host}')
        : run.providerDraftSubject!.trim();
    final bodyTemplate = (run.providerDraftBody ?? '').trim().isEmpty
        ? l10n.providerAskTemplate(
            host: '{host}',
            oldEmail: '{old}',
            newEmail: '{new}',
            username: '{username}',
          )
        : run.providerDraftBody!.trim();
    return _agent.draftNotice(
      recipientEmail: to,
      subject: fillProviderDraftTemplate(
        subjectTemplate,
        host: account.host,
        oldEmail: run.oldEmail,
        newEmail: run.newEmail,
        username: account.username,
      ),
      body: fillProviderDraftTemplate(
        bodyTemplate,
        host: account.host,
        oldEmail: run.oldEmail,
        newEmail: run.newEmail,
        username: account.username,
      ),
      replyTo: run.newEmail,
    );
  }

  Future<MigrationRun?> _askProviderDraftWording(
    MigrationRun run,
    AppLocalizations l10n,
    BuildContext host,
  ) async {
    final wording = await showDraftWordingDialog(
      context: host,
      subject: (run.providerDraftSubject ?? '').trim().isEmpty
          ? l10n.providerAskSubject('{host}')
          : run.providerDraftSubject!.trim(),
      body: (run.providerDraftBody ?? '').trim().isEmpty
          ? l10n.providerAskTemplate(
              host: '{host}',
              oldEmail: '{old}',
              newEmail: '{new}',
              username: '{username}',
            )
          : run.providerDraftBody!.trim(),
    );
    if (wording == null || !mounted) return null;
    final next = run.copyWith(
      providerDraftSubject: wording.subject,
      providerDraftBody: wording.body,
    );
    setState(() {
      _runs = [
        for (final current in _runs)
          if (current.id == run.id) next else current,
      ];
    });
    await _persist();
    return _selected ?? next;
  }

  Future<void> _findProviderEmails() async {
    final run = _selected;
    if (run == null || _providerAskBusy) return;
    setState(() {
      _providerAskBusy = true;
      _providerAskNote = null;
      _workProgress = const WorkTick(phase: WorkPhase.playbookLookup);
    });
    try {
      var accounts = applyCatalogHints(
        run.accounts,
        oldEmail: run.oldEmail,
        newEmail: run.newEmail,
      );
      final playbookHosts = uniqueHostsNeedingResearch(
        accounts,
      ).take(80).toList();
      final playbookByHost = <String, ChangeChannel>{};
      var playbookDone = 0;
      for (final host in playbookHosts) {
        playbookDone += 1;
        _setProgress(
          WorkTick(
            phase: WorkPhase.playbookLookup,
            detail: host,
            done: playbookDone,
            total: playbookHosts.length,
          ),
        );
        try {
          final guidance = await _playbook.lookup(host: host, path: '/');
          final channel = channelFromPlaybookResult(
            guidance?['result']?.toString(),
          );
          if (channel != null) playbookByHost[host] = channel;
        } catch (_) {}
      }
      if (playbookByHost.isNotEmpty) {
        accounts = [
          for (final account in accounts)
            if (playbookByHost[account.host.trim().toLowerCase()] != null)
              applyChangeHint(
                account,
                ProviderChangeHint(
                  channel: playbookByHost[account.host.trim().toLowerCase()]!,
                  source: changeChannelSourcePlaybook,
                ),
                oldEmail: run.oldEmail,
                newEmail: run.newEmail,
              )
            else
              account,
        ];
      }
      if (_aiSettings.isReady) {
        final groups = groupByPriority(accounts, run.oldEmail);
        final researchHosts = uniqueHostsNeedingResearch([
          ...groups[PriorityBand.essential]!,
          ...groups[PriorityBand.important]!,
        ]).take(25).toList();
        var researchDone = 0;
        for (final host in researchHosts) {
          researchDone += 1;
          _setProgress(
            WorkTick(
              phase: WorkPhase.researchingProviders,
              detail: host,
              done: researchDone,
              total: researchHosts.length,
            ),
          );
          try {
            final hint = await _aiClient.researchChangeChannel(
              settings: _aiSettings,
              host: host,
            );
            accounts = [
              for (final account in accounts)
                if (account.host.trim().toLowerCase() == host)
                  applyChangeHint(
                    account,
                    hint,
                    oldEmail: run.oldEmail,
                    newEmail: run.newEmail,
                  )
                else
                  account,
            ];
          } on AiClientException {
            // Stay quiet — catalog and playbook still apply.
          }
        }
      }
      final pending = pendingProviderAccounts(accounts).length;
      if (!mounted) return;
      setState(() {
        _runs = [
          for (final current in _runs)
            if (current.id == run.id)
              run.copyWith(accounts: accounts)
            else
              current,
        ];
        _providerAskNote = 'provider_found:$pending';
      });
      await _persist();
      await _markMoveJob('providerFind');
    } finally {
      if (mounted) {
        setState(() {
          _providerAskBusy = false;
          _workProgress = null;
        });
      }
    }
  }

  Future<void> _draftProviderEmails(List<AccountItem> selected) async {
    final run = _selected;
    if (run == null || selected.isEmpty) return;
    final host = _uiContext;
    if (host == null) return;
    final l10n = AppLocalizations.of(host);
    final worded = await _askProviderDraftWording(run, l10n, host);
    if (worded == null || !mounted || !host.mounted) return;
    final rows = [
      for (final account in selected)
        if (resolvedSupportEmail(
          account,
          oldEmail: worded.oldEmail,
          newEmail: worded.newEmail,
        ).isNotEmpty)
          (
            account: account,
            draft: _providerDraft(account: account, run: worded, l10n: l10n),
          ),
    ];
    if (rows.isEmpty) {
      await _alert(l10n.providerAskDraftTitle, l10n.providerAskNoneSelected);
      return;
    }
    if (!mounted || !host.mounted) return;
    final from = await _chooseSendMailbox(
      run: worded,
      l10n: l10n,
      emptyTitle: l10n.providerAskDraftTitle,
      emptyBody: l10n.providerAskNeedMailbox,
      allowMissing: true,
      requireLeavingConfirm: true,
    );
    if (!mounted || !host.mounted) return;
    var fromEmail = from?.email;
    final choice = await showDraftMailDialog(
      context: host,
      title: l10n.providerAskDraftTitle,
      fromEmail: fromEmail,
      fromLine: fromEmail == null ? null : l10n.peopleSendFrom(fromEmail),
      note: worded.newEmail.trim().isEmpty
          ? null
          : l10n.peopleSendReplyTo(worded.newEmail),
      onChangeFrom: () async {
        final choices = await _collectSendChoices(run: worded);
        if (choices.isEmpty) return null;
        final picked = await _pickSendAccount(
          choices: choices,
          l10n: l10n,
          forceAsk: true,
        );
        return picked?.email;
      },
      drafts: [
        for (final row in rows)
          DraftMailItem(
            id: row.account.id,
            label: row.account.name.trim().isEmpty
                ? row.account.host
                : row.account.name,
            to: row.draft.to,
            subject: row.draft.subject,
            body: row.draft.body,
            replyTo: row.draft.replyTo,
          ),
      ],
    );
    if (choice == null || !mounted) return;
    await _sendProviderEmails(
      [
        for (final row in rows)
          if (choice.ids.contains(row.account.id)) row.account,
      ],
      skipWording: true,
      skipReview: true,
      fromEmail: choice.fromEmail ?? fromEmail,
    );
  }

  Future<void> _sendProviderEmails(
    List<AccountItem> selected, {
    bool skipWording = false,
    bool skipReview = false,
    String? fromEmail,
  }) async {
    if (!_requestGuided()) return;
    final run = _selected;
    if (run == null || selected.isEmpty || _providerAskBusy) return;
    final host = _uiContext;
    if (host == null) return;
    final l10n = AppLocalizations.of(host);
    final worded = skipWording
        ? run
        : await _askProviderDraftWording(run, l10n, host);
    if (worded == null || !mounted || !host.mounted) return;
    final ready = [
      for (final account in selected)
        if (resolvedSupportEmail(
          account,
          oldEmail: worded.oldEmail,
          newEmail: worded.newEmail,
        ).isNotEmpty)
          account,
    ];
    if (ready.isEmpty) {
      await _alert(l10n.providerAskSendTitle, l10n.providerAskNoneSelected);
      return;
    }
    var choices = <_SendMailboxChoice>[];
    try {
      choices = await _collectSendChoices(run: worded);
    } catch (_) {
      if (!mounted) return;
      await _alert(l10n.providerAskSendTitle, l10n.providerAskSendFailed);
      return;
    }
    if (!mounted) return;
    if (choices.isEmpty) {
      await _alert(l10n.providerAskSendTitle, l10n.providerAskNeedMailbox);
      return;
    }
    final wanted = (fromEmail ?? '').trim().toLowerCase();
    _SendMailboxChoice? choice;
    if (wanted.isNotEmpty) {
      for (final item in choices) {
        if (item.email == wanted) choice = item;
      }
    }
    choice ??= await _chooseSendMailbox(
      run: worded,
      l10n: l10n,
      emptyTitle: l10n.providerAskSendTitle,
      emptyBody: l10n.providerAskNeedMailbox,
      requireLeavingConfirm: true,
    );
    if (choice == null || !mounted) return;
    await _rememberSendFrom(_selected ?? worded, choice.email);
    if (!mounted || !host.mounted) return;
    final sendingRun = _selected ?? worded;
    var drafts = [
      for (final account in ready)
        (
          account: account,
          draft: _providerDraft(account: account, run: sendingRun, l10n: l10n),
        ),
    ];
    if (!skipReview) {
      final reviewFrom = choice.email;
      final reviewed = await showDraftMailDialog(
        context: host,
        title: l10n.providerAskSendTitle,
        fromEmail: reviewFrom,
        fromLine: l10n.peopleSendFrom(reviewFrom),
        note: [
          l10n.providerAskSendBody,
          if (sendingRun.newEmail.trim().isNotEmpty)
            l10n.peopleSendReplyTo(sendingRun.newEmail),
        ].join(' '),
        onChangeFrom: () async {
          final picked = await _pickSendAccount(
            choices: choices,
            l10n: l10n,
            forceAsk: true,
          );
          return picked?.email;
        },
        drafts: [
          for (final row in drafts)
            DraftMailItem(
              id: row.account.id,
              label: row.account.name.trim().isEmpty
                  ? row.account.host
                  : row.account.name,
              to: row.draft.to,
              subject: row.draft.subject,
              body: row.draft.body,
              replyTo: row.draft.replyTo,
            ),
        ],
      );
      if (reviewed == null || !mounted) return;
      final changed = (reviewed.fromEmail ?? '').trim().toLowerCase();
      if (changed.isNotEmpty && changed != choice.email) {
        for (final item in choices) {
          if (item.email == changed) choice = item;
        }
        await _rememberSendFrom(_selected ?? worded, choice!.email);
        if (!mounted) return;
      }
      drafts = [
        for (final row in drafts)
          if (reviewed.ids.contains(row.account.id)) row,
      ];
      if (drafts.isEmpty) return;
    }
    final mailbox = choice;
    setState(() {
      _providerAskBusy = true;
      _providerAskNote = null;
      _workProgress = WorkTick(
        phase: WorkPhase.sending,
        done: 0,
        total: drafts.length,
      );
    });
    var sent = 0;
    var sendFailed = false;
    var sendDetail = '';
    final sentIds = <String>{};
    try {
      for (final row in drafts) {
        if (mailbox.usesOutlook) {
          await _outlookDesktop.sendMail(
            to: row.draft.to,
            subject: row.draft.subject,
            bodyText: row.draft.body,
            accountEmail: mailbox.email,
            replyTo: row.draft.replyTo,
          );
        } else {
          await _agent.sendNotice(
            provider: mailbox.provider!,
            mailboxEmail: mailbox.email,
            draft: row.draft,
            userApproved: true,
          );
        }
        sent += 1;
        sentIds.add(row.account.id);
        _setProgress(
          WorkTick(phase: WorkPhase.sending, done: sent, total: drafts.length),
        );
      }
    } catch (error) {
      sendFailed = true;
      sendDetail = error is OutlookDesktopException
          ? (error.detail.trim().isEmpty ? error.code : error.detail.trim())
          : '';
      if (mounted) {
        setState(() => _providerAskNote = 'provider_send_failed');
      }
    }
    if (!mounted) return;
    final latest = _selected ?? sendingRun;
    setState(() {
      _providerAskBusy = false;
      _workProgress = null;
      _runs = [
        for (final current in _runs)
          if (current.id == latest.id)
            latest.copyWith(
              accounts: [
                for (final account in latest.accounts)
                  if (sentIds.contains(account.id))
                    account.copyWith(
                      outcome: Outcome.support,
                      providerNotified: true,
                      clearSaved: true,
                    )
                  else
                    account,
              ],
            )
          else
            current,
      ];
      _providerAskNote = sendFailed && sent == 0
          ? 'provider_send_failed'
          : 'provider_sent:$sent:${drafts.length}';
    });
    if (sendFailed && mounted) {
      final failBody = sendDetail.isEmpty
          ? l10n.providerAskSendFailed
          : '${l10n.providerAskSendFailed} $sendDetail';
      await _alert(l10n.providerAskSendTitle, failBody);
    }
    await _persist();
    if (sent > 0) {
      await _markMoveJob('providerSend');
      _maybeAskForStoreReview();
    }
    if (sent > 0) {
      for (final account in latest.accounts) {
        if (sentIds.contains(account.id)) {
          _schedulePlaybookSave(
            account.copyWith(outcome: Outcome.support, providerNotified: true),
          );
        }
      }
    }
  }

  Future<void> _alert(String title, String body) async {
    if (!mounted) return;
    final host = _uiContext;
    if (host == null) return;
    final l10n = AppLocalizations.of(host);
    await showDialog<void>(
      context: host,
      useRootNavigator: true,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body, style: Imoved.body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.draftNoticeCancel),
          ),
        ],
      ),
    );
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
    final becameVaultUpdate =
        !migrated.vaultAlreadyUpdated &&
        outcomeNeedsVaultUpdate(migrated.outcome) &&
        (previous == null ||
            previous.id != migrated.id ||
            !outcomeNeedsVaultUpdate(previous.outcome) ||
            previous.vaultAlreadyUpdated);
    if (becameVaultUpdate) {
      Clipboard.setData(ClipboardData(text: run.newEmail.trim()));
      _writebackAccount(migrated);
    }
    _schedulePlaybookSave(migrated);
  }

  Future<void> _writebackAccount(AccountItem account) async {
    final run = _selected;
    if (run == null) return;
    if (account.hidden || account.vaultAlreadyUpdated) return;
    final connector = _activeVaultConnector;
    if (connector.writeKind != VaultWriteKind.direct) return;
    setState(() {
      _vaultUpdateBusy = true;
      _vaultExportNote = null;
      _workProgress = const WorkTick(phase: WorkPhase.vaultUpdate);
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
      await _markMoveJob('vaultUpdate');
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
      if (mounted) {
        setState(() {
          _vaultUpdateBusy = false;
          _workProgress = null;
        });
      }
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
      _workProgress = const WorkTick(phase: WorkPhase.vaultUpdate);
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
      await _markMoveJob('vaultUpdate');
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
      if (mounted) {
        setState(() {
          _vaultUpdateBusy = false;
          _workProgress = null;
        });
      }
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
    final host = _uiContext;
    if (host == null) return;
    final l10n = AppLocalizations.of(host);
    final confirmed = await showDialog<bool>(
      context: host,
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
      updates: vaultRewriteTargets(accounts: pending, newEmail: run.newEmail),
    );
    if (!result.ok) {
      setState(
        () => _vaultExportNote = 'rewrite:${result.errorCode ?? 'failed'}',
      );
      return;
    }
    final domain = domainOf(
      run.oldEmail,
    ).replaceAll(RegExp(r'[^a-zA-Z0-9.-]'), '_');
    final path = await saveCsvFile(
      suggestedName: vaultImportReadySuggestedName(domain),
      contents: result.csv,
    );
    if (!mounted) return;
    setState(
      () => _vaultExportNote = path == null
          ? 'failed'
          : 'import_saved:${result.updated}',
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
    final host = _uiContext;
    if (host == null) return;
    final l10n = AppLocalizations.of(host);
    final confirmed = await showDialog<bool>(
      context: host,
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
    final csv = buildVaultUpdateCsv(accounts: pending, newEmail: run.newEmail);
    final domain = domainOf(
      run.oldEmail,
    ).replaceAll(RegExp(r'[^a-zA-Z0-9.-]'), '_');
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
    if (account.noteContainsAddress ||
        pathProblemCode(account.path, host: account.host) != null) {
      return;
    }
    final card = account.playbookCard();
    final saved = account.copyWith(savedFingerprint: account.fingerprint);
    setState(() {
      _runs = [
        for (final current in _runs)
          if (current.id == run.id) current.replaceAccount(saved) else current,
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
    if (account.noteContainsAddress ||
        pathProblemCode(account.path, host: account.host) != null) {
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
      setState(
        () => _playbookShared = remaining.isEmpty && _playbook.isConfigured,
      );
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
      _workProgress = WorkTick(
        phase: WorkPhase.connectingMailbox,
        detail: provider.name,
      );
    });
    try {
      final tokens = await _mailbox.connect(provider);
      if (!mounted) return;
      setState(() => _upsertMailAccount(tokens.provider, tokens.accountEmail));
      await _markAppJob('connectingMailbox');
      await _markAppJob('connectingMailbox:${provider.name}');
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
      if (mounted) {
        setState(() {
          _mailboxBusy = false;
          _workProgress = null;
        });
      }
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
      _workProgress = WorkTick(
        phase: WorkPhase.connectingMailbox,
        detail: provider.name,
        mailbox: email,
      );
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
      await _markAppJob('connectingMailbox');
      await _markAppJob('connectingMailbox:${provider.name}');
    } catch (error) {
      if (!mounted) return;
      final code = error is OAuthException ? error.code : 'generic';
      setState(() => _mailboxError = code);
    } finally {
      if (mounted) {
        setState(() {
          _mailboxBusy = false;
          _workProgress = null;
        });
      }
    }
  }

  void _upsertMailAccount(MailProvider provider, String email) {
    final trimmed = email.trim();
    if (trimmed.isEmpty) return;
    final key = trimmed.toLowerCase();
    _mailAccounts.removeWhere(
      (account) =>
          account.provider == provider && account.email.toLowerCase() == key,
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
        _showingPurchase = false;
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
    final host = _uiContext;
    if (host == null) return;
    final l10n = AppLocalizations.of(host);
    setState(() {
      _mailboxBusy = true;
      _mailboxActionNote = null;
      _mailboxError = null;
      _workProgress = WorkTick(phase: WorkPhase.mailboxAction, mailbox: email);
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
      await _markAppJob('mailboxAction:${email.trim().toLowerCase()}');
    } catch (_) {
      if (!mounted) return;
      setState(() => _mailboxActionNote = l10n.autoReplyFailed);
    } finally {
      if (mounted) {
        setState(() {
          _mailboxBusy = false;
          _workProgress = null;
        });
      }
    }
  }

  Future<void> _setForwardRule({
    required MailProvider provider,
    required String email,
  }) async {
    final run = _selected;
    final host = _uiContext;
    if (host == null) return;
    final l10n = AppLocalizations.of(host);
    setState(() {
      _mailboxBusy = true;
      _mailboxActionNote = null;
      _mailboxError = null;
      _workProgress = WorkTick(phase: WorkPhase.mailboxAction, mailbox: email);
    });
    try {
      await _agent.setForwardRule(
        provider: provider,
        mailboxEmail: email,
        newAddress: run?.newEmail ?? '',
        userApproved: true,
      );
      if (!mounted) return;
      setState(() => _mailboxActionNote = l10n.forwardMailDone);
      await _markAppJob('mailboxAction:${email.trim().toLowerCase()}');
    } catch (_) {
      if (!mounted) return;
      setState(() => _mailboxActionNote = l10n.forwardMailFailed);
    } finally {
      if (mounted) {
        setState(() {
          _mailboxBusy = false;
          _workProgress = null;
        });
      }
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
    if (account == null || !_aiSettings.isReady) return;
    final run = _selected;
    final hosts = run == null
        ? const <String>[]
        : [
            for (final item in run.accounts)
              if (item.host != account.host) item.host,
          ];
    setState(() {
      _workProgress = WorkTick(
        phase: WorkPhase.suggesting,
        detail: account.host,
      );
    });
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
      await _markMoveJob('suggesting');
    } on AiClientException {
      // Stay quiet in UI for now; suggestion simply does not appear.
    } finally {
      if (mounted) setState(() => _workProgress = null);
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

  Future<bool> _confirmRemove({
    required String title,
    required String body,
  }) async {
    final host = _scaffoldKey.currentContext;
    if (host == null || !host.mounted) return false;
    final l10n = AppLocalizations.of(host);
    final confirmed = await showDialog<bool>(
      context: host,
      builder: (context) => AlertDialog(
        title: Text(title, style: Imoved.title.copyWith(fontSize: 24)),
        content: Text(body, style: Imoved.body),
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
    return confirmed == true;
  }

  Future<void> _remove([String? runId]) async {
    final id = runId ?? _selectedId;
    if (id == null || !_runs.any((run) => run.id == id)) return;
    final host = _scaffoldKey.currentContext;
    if (host == null || !host.mounted) return;
    final l10n = AppLocalizations.of(host);
    final confirmed = await _confirmRemove(
      title: l10n.removeMoveTitle,
      body: l10n.removeMoveBody,
    );
    if (!confirmed) return;
    setState(() {
      final removingSelected = _selectedId == id;
      _runs = [
        for (final current in _runs)
          if (current.id != id) current,
      ];
      if (removingSelected) {
        _selectedId = _runs.isEmpty ? null : _runs.first.id;
        _accountId = null;
        _showingStart = _runs.isEmpty;
        _showingMailbox = false;
        _showingSettings = false;
        _clearSuggestion();
      }
      _importErrorCode = null;
      _importNote = null;
    });
    await _persist();
  }

  Future<void> _removeAccount(AccountItem account) async {
    final run = _selected;
    if (run == null || account.hidden) return;
    final host = _scaffoldKey.currentContext;
    if (host == null || !host.mounted) return;
    final l10n = AppLocalizations.of(host);
    final confirmed = await _confirmRemove(
      title: l10n.removeLoginTitle,
      body: l10n.removeLoginBody,
    );
    if (!confirmed) return;
    setState(() {
      _runs = [
        for (final current in _runs)
          if (current.id == run.id)
            current.replaceAccount(account.copyWith(hidden: true))
          else
            current,
      ];
      if (_accountId == account.id) {
        _accountId = null;
        _clearSuggestion();
      }
    });
    await _persist();
  }

  Future<void> _removePerson(HumanSender person) async {
    final run = _selected;
    if (run == null || person.hidden) return;
    final host = _scaffoldKey.currentContext;
    if (host == null || !host.mounted) return;
    final l10n = AppLocalizations.of(host);
    final confirmed = await _confirmRemove(
      title: l10n.removePersonTitle,
      body: l10n.removePersonBody,
    );
    if (!confirmed) return;
    setState(() {
      _runs = [
        for (final current in _runs)
          if (current.id == run.id)
            current.copyWith(
              people: [
                for (final row in current.people)
                  if (sameAddress(row.email, person.email))
                    row.copyWith(hidden: true)
                  else
                    row,
              ],
            )
          else
            current,
      ];
    });
    await _persist();
  }

  Future<void> _restartSetup() async {
    final run = _selected;
    if (run == null) return;
    final host = _scaffoldKey.currentContext;
    if (host == null || !host.mounted) return;
    final l10n = AppLocalizations.of(host);
    final confirmed = await showDialog<bool>(
      context: host,
      builder: (context) => AlertDialog(
        title: Text(
          l10n.restartSetupTitle,
          style: Imoved.title.copyWith(fontSize: 24),
        ),
        content: Text(l10n.restartSetupBody, style: Imoved.body),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.keepIt),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.restartSetupConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() {
      _runs = [
        for (final current in _runs)
          if (current.id == run.id) current.restartSetup() else current,
      ];
      _accountId = null;
      _resumeOnSetup = true;
      _showingMailbox = false;
      _showingSettings = false;
      _showingStart = false;
      _importErrorCode = null;
      _importNote = null;
      _rankingNote = null;
      _peopleNote = null;
      _providerAskNote = null;
      _verifyMails = const [];
      _verifyNote = null;
      _verifyBusy = false;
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
      theme: Imoved.theme(
        locale:
            widget.locale ??
            resolveAppLocale(
              WidgetsBinding.instance.platformDispatcher.locale,
              locales,
            ),
      ),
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
        if (!Imoved.ipadShell || child == null) {
          return child ?? const SizedBox.shrink();
        }
        // iPad HIG: body closer to 17pt than dense desktop 15pt.
        return MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(Imoved.typeScale)),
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
          return _LoadError(message: l10n.loadError, onStartFresh: _startFresh);
        }
        final run = _selected;
        final account = _account;
        final open = run?.isOpenOn(_today) ?? false;
        final emptyHome =
            _runs.isEmpty &&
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
            onBack: () => _closeMailbox(),
            extraCoveredEmails: run?.outlookEmails ?? const [],
            hasAccounts: run?.accounts.isNotEmpty ?? false,
            mailRead: run?.mailRead ?? false,
            onImportOutlookDesktop: outlookDesktopSupported()
                ? _importFromOutlookDesktop
                : null,
            onSetAutoReply: _mailAccounts.any((a) => !a.provider.usesImap)
                ? _setAutoReply
                : null,
            onSetForwardRule:
                _mailAccounts.any((a) => a.provider == MailProvider.microsoft)
                ? _setForwardRule
                : null,
            leavingEmail: _selected?.oldEmail,
            newAddress: _selected?.newEmail,
            suggestedProvider: _selected == null
                ? null
                : detectMailProvider(_selected!.oldEmail),
            busy: _mailboxBusy,
            workProgress: _workProgress,
            appJobTimes: _appJobTimes,
            mailReadAt: run?.jobCompletedAt['mailRead'],
            errorCode: _mailboxError,
            actionNote: _mailboxActionNote,
            alreadyForwards: _selected?.alreadyForwards,
            onAlreadyForwardsChanged: _setAlreadyForwards,
            mailboxAliases: _selected?.mailboxAliases ?? const {},
            onSetMailboxAlias: _setMailboxAlias,
          );
        } else if (_showingSettings) {
          page = SettingsPage(
            settings: _aiSettings,
            onSave: _saveAi,
            onTestConnection: (settings) =>
                _aiClient.testConnection(settings: settings),
            onListModels: (settings) =>
                _aiClient.listModels(settings: settings),
            onBack: () => setState(() => _showingSettings = false),
            vaultKeepers: _vaultKeeperChoices,
            selectedVaultKeeper: _selectedVaultKeeper,
            onSelectVaultKeeper: _selectVaultKeeper,
            onRecheckVaultLink: _recheckVaultLink,
            onInstallVaultCli: _installVaultCli,
            onUnlockVaultHelp: _unlockVaultHelp,
            vaultBusy: _vaultSetupBusy,
            vaultNote: _localizedVaultExportNote(l10n),
            workProgress: _workProgress,
            vaultSetupAt: _appJobTimes['vaultSetup'],
            onRateApp: widget.screenshotStage == null
                ? _reviewPrompts.openListingFromSettings
                : null,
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
            oldEmail: run.oldEmail,
            connectedMailboxEmails: _coveringEmails(run),
            mailboxAliases: run.mailboxAliases,
            onLookForVerification: () => _lookForVerification(account),
            verificationMails: _verifyAccountId == account.id
                ? _verifyMails
                : const [],
            verificationBusy: _verifyAccountId == account.id && _verifyBusy,
            workProgress: _workProgress,
            jobCompletedAt: run.jobCompletedAt,
            vaultSetupAt: _appJobTimes['vaultSetup'],
            verificationNote: _verifyAccountId == account.id
                ? _verifyNote
                : null,
            onOpenMailbox: _openMailbox,
            onChanged: _changeAccount,
            pendingSuggestion: _suggestionAccountId == account.id
                ? _pendingSuggestion
                : null,
            onSuggest: _aiSettings.isReady ? _suggest : null,
            onApproveSuggestion: _approveSuggestion,
            onDiscardSuggestion: () => setState(_clearSuggestion),
            aiConfigured: _aiSettings.isReady,
            onOpenChangePage: _openChangePage,
            onDraftProvider: () => _draftProviderEmails([account]),
            onSendProvider: () => _sendProviderEmails([account]),
            canSendProvider: _canSendNotices,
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
            workProgress: _workProgress,
            jobCompletedAt: run.jobCompletedAt,
            vaultSetupAt: _appJobTimes['vaultSetup'],
          );
        } else if (account != null || _showingPurchase) {
          page = PurchasePage(
            run: run,
            onBack: () => setState(() {
              _accountId = null;
              _showingPurchase = false;
            }),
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
                if (_verifyAccountId != item.id) {
                  _verifyMails = const [];
                  _verifyNote = null;
                  _verifyBusy = false;
                }
              });
              _toTop();
              _offerPlaybookGuidance(item);
            },
            onRemove: _remove,
            onRemoveAccount: _removeAccount,
            onRemovePerson: _removePerson,
            onMarkAlreadyChanged: (account, value) {
              _changeAccount(
                markAccountAlreadyChanged(
                  account: account,
                  oldEmail: run.oldEmail,
                  newEmail: run.newEmail,
                  value: value,
                ),
              );
            },
            onRestartSetup: _restartSetup,
            mailboxConnected: _mailboxConnected,
            connectedMailboxEmails: _coveringEmails(run),
            resumeOnSetup: _resumeOnSetup,
            screenshotSurface: switch (widget.screenshotStage?.trim()) {
              'setup' => 'setup',
              'people' => 'people',
              'run' => 'logins',
              _ => null,
            },
            onLeftSetup: () {
              if (_resumeOnSetup) setState(() => _resumeOnSetup = false);
            },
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
            onSetAlreadyForwards: _setAlreadyForwards,
            onSetMailboxAlias: _setMailboxAlias,
            workProgress: _workProgress,
            onNotifyPerson: _notifyHumanSender,
            peopleBusy: _peopleBusy,
            notifyBusy: _notifyBusy,
            peopleNote: _localizedPeopleNote(l10n),
            canSendNotices: _canSendNotices,
            onFindProviderEmails: _findProviderEmails,
            onDraftProviderEmails: _draftProviderEmails,
            onSendProviderEmails: _sendProviderEmails,
            providerAskBusy: _providerAskBusy,
            providerAskNote: _localizedProviderNote(l10n),
            aiConfigured: _aiSettings.isReady,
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
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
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
            selectedId: _showingStart || _showingSettings || _showingMailbox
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
            onRemove: (id) {
              _scaffoldKey.currentState?.closeDrawer();
              _remove(id);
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
                    onOpenMoves: () => _scaffoldKey.currentState?.openDrawer(),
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
                      child: Text(l10n.developmentNote, style: Imoved.label),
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
          key: _scaffoldKey,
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

class _SendMailboxChoice {
  const _SendMailboxChoice({
    required this.email,
    this.displayName = '',
    this.provider,
  });

  final String email;
  final String displayName;
  final MailProvider? provider;

  bool get usesOutlook => provider == null;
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
