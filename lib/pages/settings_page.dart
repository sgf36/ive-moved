import 'package:flutter/material.dart';
import 'package:ive_moved/ai/key_store.dart';
import 'package:ive_moved/ai/providers.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/platform/open_url.dart';
import 'package:ive_moved/theme.dart';
import 'package:ive_moved/vault/connector.dart';
import 'package:ive_moved/widgets.dart';
import 'package:ive_moved/widgets/vault_connection_panel.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.settings,
    required this.onSave,
    required this.onBack,
    this.vaultKeepers = const [],
    this.selectedVaultKeeper,
    this.onSelectVaultKeeper,
    this.onRecheckVaultLink,
    this.onInstallVaultCli,
    this.onUnlockVaultHelp,
    this.vaultBusy = false,
    this.vaultNote,
  });

  final AiSettings settings;
  final Future<void> Function(AiSettings settings) onSave;
  final VoidCallback onBack;
  final List<VaultKeeperChoice> vaultKeepers;
  final VaultConnectorId? selectedVaultKeeper;
  final ValueChanged<VaultConnectorId>? onSelectVaultKeeper;
  final Future<void> Function()? onRecheckVaultLink;
  final Future<void> Function()? onInstallVaultCli;
  final Future<void> Function()? onUnlockVaultHelp;
  final bool vaultBusy;
  final String? vaultNote;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late String _providerId;
  late final TextEditingController _key;
  late final TextEditingController _baseUrl;
  late final TextEditingController _model;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _providerId = widget.settings.providerId;
    _key = TextEditingController(text: widget.settings.apiKey);
    _baseUrl = TextEditingController(text: widget.settings.baseUrl);
    _model = TextEditingController(text: widget.settings.model);
  }

  @override
  void dispose() {
    _key.dispose();
    _baseUrl.dispose();
    _model.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.onSave(
        AiSettings(
          providerId: _providerId,
          apiKey: _key.text.trim(),
          baseUrl: _baseUrl.text.trim(),
          model: _model.text.trim(),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _forget() {
    setState(() => _key.clear());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final provider = providerById(_providerId);
    final needsBaseUrl = provider.id == 'custom' ||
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
              });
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
            ),
          ],
          const SizedBox(height: 12),
          LabeledField(
            label: l10n.modelOptional,
            controller: _model,
            hint: provider.defaultModel,
            fieldKey: const Key('ai-model'),
          ),
          const SizedBox(height: 28),
          FilledButton(
            key: const Key('ai-save'),
            onPressed: _saving ? null : _save,
            child: Text(l10n.saveAiSettings),
          ),
        ],
      ),
    );
  }
}
