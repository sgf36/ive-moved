import 'package:flutter/material.dart';
import 'package:ive_moved/ai/client.dart';
import 'package:ive_moved/ai/key_store.dart';
import 'package:ive_moved/ai/providers.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/platform/open_url.dart';
import 'package:ive_moved/theme.dart';
import 'package:ive_moved/vault/connector.dart';
import 'package:ive_moved/widgets.dart';
import 'package:ive_moved/widgets/vault_connection_panel.dart';
import 'package:ive_moved/work_progress.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.settings,
    required this.onSave,
    required this.onBack,
    this.onTestConnection,
    this.onListModels,
    this.vaultKeepers = const [],
    this.selectedVaultKeeper,
    this.onSelectVaultKeeper,
    this.onRecheckVaultLink,
    this.onInstallVaultCli,
    this.onUnlockVaultHelp,
    this.vaultBusy = false,
    this.vaultNote,
    this.workProgress,
    this.vaultSetupAt,
    this.onRateApp,
  });

  final AiSettings settings;
  final Future<void> Function(AiSettings settings) onSave;
  final Future<AiConnectionCheck> Function(AiSettings settings)?
  onTestConnection;
  final Future<AiModelList> Function(AiSettings settings)? onListModels;
  final VoidCallback onBack;
  final List<VaultKeeperChoice> vaultKeepers;
  final VaultConnectorId? selectedVaultKeeper;
  final ValueChanged<VaultConnectorId>? onSelectVaultKeeper;
  final Future<void> Function()? onRecheckVaultLink;
  final Future<void> Function()? onInstallVaultCli;
  final Future<void> Function()? onUnlockVaultHelp;
  final bool vaultBusy;
  final String? vaultNote;
  final WorkTick? workProgress;
  final DateTime? vaultSetupAt;

  /// Opens the store listing. Never triggers the quota-limited review card.
  final Future<void> Function()? onRateApp;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late String _providerId;
  late final TextEditingController _key;
  late final TextEditingController _baseUrl;
  late final TextEditingController _model;
  late final TextEditingController _modelSearch;
  final _modelListScroll = ScrollController();
  final _selectedModelKey = GlobalKey();
  var _saving = false;
  var _testing = false;
  var _listing = false;
  String? _testNote;
  var _testOk = false;
  String? _modelsNote;
  var _models = <String>[];
  var _modelQuery = '';

  AiSettings _draft() {
    return AiSettings(
      providerId: _providerId,
      apiKey: _key.text.trim(),
      baseUrl: _baseUrl.text.trim(),
      model: _model.text.trim(),
    );
  }

  void _clearModels() {
    _models = <String>[];
    _modelsNote = null;
    _model.clear();
    _modelSearch.clear();
    _modelQuery = '';
  }

  @override
  void initState() {
    super.initState();
    _providerId = widget.settings.providerId;
    _key = TextEditingController(text: widget.settings.apiKey);
    _baseUrl = TextEditingController(text: widget.settings.baseUrl);
    _model = TextEditingController(text: widget.settings.model);
    _modelSearch = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.onListModels != null && _key.text.trim().isNotEmpty) {
        _findModels();
      }
    });
  }

  @override
  void dispose() {
    _key.dispose();
    _baseUrl.dispose();
    _model.dispose();
    _modelSearch.dispose();
    _modelListScroll.dispose();
    super.dispose();
  }

  void _revealSelectedModel() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final selected = _selectedModelKey.currentContext;
      if (selected == null) return;
      Scrollable.ensureVisible(
        selected,
        alignment: 0.35,
        duration: const Duration(milliseconds: 180),
      );
    });
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final draft = _draft();
    if (draft.hasKey && !draft.hasModel) {
      setState(() {
        _testOk = false;
        _testNote = l10n.aiNeedModel;
      });
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.onSave(draft);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _forget() {
    setState(() {
      _key.clear();
      _clearModels();
      _testNote = null;
      _testOk = false;
    });
  }

  Future<void> _findModels() async {
    final l10n = AppLocalizations.of(context);
    final draft = _draft();
    if (!draft.hasKey) {
      setState(() {
        _modelsNote = l10n.aiTestNeedKey;
        _models = <String>[];
      });
      return;
    }
    final lister = widget.onListModels;
    if (lister == null) return;
    final provider = providerById(_providerId);
    setState(() {
      _listing = true;
      _modelsNote = l10n.aiFindingModels(provider.label);
      _models = <String>[];
    });
    try {
      final listed = await lister(draft);
      if (!mounted) return;
      setState(() {
        _models = listed.models;
        _modelsNote = listed.models.isEmpty
            ? l10n.aiNoModels
            : l10n.aiModelsFound(listed.providerLabel);
        if (_model.text.trim().isNotEmpty &&
            !listed.models.contains(_model.text.trim())) {
          _model.clear();
        }
      });
      _revealSelectedModel();
    } on AiClientException catch (error) {
      if (!mounted) return;
      setState(() {
        _models = <String>[];
        _modelsNote = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _models = <String>[];
        _modelsNote = '$error';
      });
    } finally {
      if (mounted) setState(() => _listing = false);
    }
  }

  Future<void> _testConnection() async {
    final l10n = AppLocalizations.of(context);
    final draft = _draft();
    if (!draft.hasKey) {
      setState(() {
        _testOk = false;
        _testNote = l10n.aiTestNeedKey;
      });
      return;
    }
    if (!draft.hasModel) {
      setState(() {
        _testOk = false;
        _testNote = l10n.aiNeedModel;
      });
      return;
    }
    final tester = widget.onTestConnection;
    if (tester == null) return;
    setState(() {
      _testing = true;
      _testNote = l10n.aiTesting;
      _testOk = false;
    });
    try {
      final result = await tester(draft);
      if (!mounted) return;
      setState(() {
        _testOk = result.ok;
        _testNote = result.ok
            ? l10n.aiTestOk
            : l10n.aiTestFailed(result.detail);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _testOk = false;
        _testNote = l10n.aiTestFailed('$error');
      });
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final provider = providerById(_providerId);
    final needsBaseUrl =
        provider.id == 'custom' ||
        provider.id == 'azure' ||
        provider.defaultBaseUrl.isEmpty;
    return ConstrainedBox(
      constraints: Imoved.pane(windows: 460, mac: 560),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          QuietButton(label: l10n.backToApp, onPressed: widget.onBack),
          const SizedBox(height: 18),
          Text(l10n.vaultConnectTitle, style: Imoved.title),
          const SizedBox(height: 12),
          if (widget.vaultKeepers.isNotEmpty)
            VaultConnectionPanel(
              keepers: widget.vaultKeepers,
              selectedKeeper: widget.selectedVaultKeeper,
              onSelectKeeper: widget.onSelectVaultKeeper,
              onRecheckVaultLink: widget.onRecheckVaultLink,
              onInstallVaultCli: widget.onInstallVaultCli,
              onUnlockVaultHelp: widget.onUnlockVaultHelp,
              busy: widget.vaultBusy,
              workProgress: widget.workProgress,
              lastCompleted: widget.vaultSetupAt,
            )
          else
            Text(l10n.vaultConnectBody, style: Imoved.quiet),
          if (widget.vaultNote != null) ...[
            const SizedBox(height: 10),
            Text(widget.vaultNote!, style: Imoved.label),
          ],
          const SizedBox(height: 36),
          Text(l10n.aiSettings, style: Imoved.title),
          const SizedBox(height: 12),
          Text(l10n.aiKeyKeptNote, style: Imoved.quiet),
          const SizedBox(height: 28),
          Text(l10n.aiProvider, style: Imoved.label),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            key: ValueKey('ai-provider-$_providerId'),
            initialValue: _providerId,
            items: [
              for (final item in aiProviders)
                DropdownMenuItem(value: item.id, child: Text(item.label)),
            ],
            onChanged: (value) {
              if (value == null) return;
              setState(() {
                _providerId = value;
                if (value == 'cometapi') _baseUrl.clear();
                _clearModels();
                _testNote = null;
                _testOk = false;
              });
              if (_key.text.trim().isNotEmpty) _findModels();
            },
            decoration: const InputDecoration(),
            dropdownColor: Imoved.elevated,
            style: Imoved.body,
          ),
          const SizedBox(height: 18),
          LabeledField(
            label: l10n.apiKey,
            controller: _key,
            obscure: true,
            fieldKey: const Key('ai-api-key'),
            onSubmitted: (_) {
              if (_key.text.trim().isNotEmpty) _findModels();
            },
          ),
          QuietButton(label: l10n.forgetKey, onPressed: _forget),
          if (_key.text.trim().isEmpty) ...[
            const SizedBox(height: 18),
            Text(l10n.noAiKeyEnrollTitle, style: Imoved.label),
            const SizedBox(height: 8),
            Text(l10n.noAiKeyEnrollBody, style: Imoved.quiet),
            const SizedBox(height: 8),
            QuietButton(
              key: const Key('ai-enroll-cometapi'),
              label: l10n.noAiKeyEnrollOpen,
              onPressed: () {
                setState(() {
                  _providerId = 'cometapi';
                  _baseUrl.clear();
                });
                openExternalUrl(Uri.parse(cometApiSignupUrl));
              },
            ),
            const SizedBox(height: 8),
            Text(
              l10n.aggregatorAffiliateNote(providerById('cometapi').label),
              style: Imoved.quiet,
            ),
          ] else if (provider.signupUrl != null) ...[
            const SizedBox(height: 12),
            Text(
              l10n.aggregatorAffiliateNote(provider.label),
              style: Imoved.quiet,
            ),
          ],
          if (needsBaseUrl || _baseUrl.text.isNotEmpty) ...[
            const SizedBox(height: 12),
            LabeledField(
              label: l10n.baseUrlOptional,
              controller: _baseUrl,
              hint: provider.defaultBaseUrl.isEmpty
                  ? 'https://…/v1'
                  : provider.defaultBaseUrl,
              fieldKey: const Key('ai-base-url'),
              onSubmitted: (_) {
                if (_key.text.trim().isNotEmpty) _findModels();
              },
            ),
          ],
          const SizedBox(height: 12),
          Text(l10n.aiModel, style: Imoved.label),
          const SizedBox(height: 8),
          Text(l10n.aiPickModel, style: Imoved.quiet),
          if (_model.text.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              l10n.aiModelSelected(_model.text.trim()),
              key: const Key('ai-model-selected'),
              style: Imoved.body,
            ),
          ],
          if (widget.onListModels != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              key: const Key('ai-find-models'),
              onPressed: _saving || _testing || _listing ? null : _findModels,
              child: Text(l10n.aiFindModels),
            ),
          ],
          if (_modelsNote != null) ...[
            const SizedBox(height: 10),
            Text(
              _modelsNote!,
              key: const Key('ai-models-note'),
              style: Imoved.label,
            ),
          ],
          if (_models.isNotEmpty) ...[
            const SizedBox(height: 12),
            SearchField(
              key: const Key('ai-model-search'),
              controller: _modelSearch,
              hint: l10n.aiSearchModels,
              onChanged: (value) => setState(() => _modelQuery = value),
            ),
            const SizedBox(height: 8),
            DecoratedBox(
              decoration: BoxDecoration(
                color: Imoved.elevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Imoved.line),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: ListView(
                  key: const Key('ai-model-list'),
                  controller: _modelListScroll,
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(6),
                  children: [
                    for (final model in _models)
                      if (_modelQuery.trim().isEmpty ||
                          model.toLowerCase().contains(
                            _modelQuery.trim().toLowerCase(),
                          ))
                        _ModelChoice(
                          key: Key('ai-model-$model'),
                          selectedKey: _model.text.trim() == model
                              ? _selectedModelKey
                              : null,
                          model: model,
                          selected: _model.text.trim() == model,
                          onTap: () {
                            setState(() {
                              _model.text = model;
                              _testNote = null;
                              _testOk = false;
                            });
                            _revealSelectedModel();
                          },
                        ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 28),
          if (widget.onTestConnection != null) ...[
            OutlinedButton(
              key: const Key('ai-test-connection'),
              onPressed: _saving || _testing || _listing
                  ? null
                  : _testConnection,
              child: Text(l10n.aiTestConnection),
            ),
            if (_testNote != null) ...[
              const SizedBox(height: 10),
              Text(
                _testNote!,
                key: const Key('ai-test-result'),
                style: Imoved.label.copyWith(
                  color: _testOk ? Imoved.recorded : Imoved.muted,
                ),
              ),
            ],
            const SizedBox(height: 12),
          ],
          FilledButton(
            key: const Key('ai-save'),
            onPressed: _saving || _testing || _listing ? null : _save,
            child: Text(l10n.saveAiSettings),
          ),
          if (widget.onRateApp != null) ...[
            const SizedBox(height: 36),
            Text(l10n.rateAppTitle, style: Imoved.title),
            const SizedBox(height: 12),
            Text(l10n.rateAppBody, style: Imoved.quiet),
            const SizedBox(height: 12),
            QuietButton(
              key: const Key('rate-app'),
              label: l10n.rateApp,
              onPressed: () {
                widget.onRateApp!();
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _ModelChoice extends StatelessWidget {
  const _ModelChoice({
    super.key,
    required this.model,
    required this.selected,
    required this.onTap,
    this.selectedKey,
  });

  final String model;
  final bool selected;
  final VoidCallback onTap;
  final Key? selectedKey;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: selectedKey,
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: selected ? Imoved.ink : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Imoved.minTap),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      model,
                      style: Imoved.body.copyWith(
                        color: selected ? Imoved.paper : Imoved.ink,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (selected)
                    Icon(
                      Icons.check,
                      key: const Key('ai-model-selected-mark'),
                      color: Imoved.paper,
                      size: 20,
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
