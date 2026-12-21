import 'package:flutter/material.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/theme.dart';
import 'package:ive_moved/vault/connector.dart';
import 'package:ive_moved/vault/setup.dart';
import 'package:ive_moved/widgets.dart';
import 'package:ive_moved/work_progress.dart';

class VaultKeeperChoice {
  const VaultKeeperChoice({
    required this.id,
    required this.titleKey,
    required this.writeKind,
    required this.directAvailable,
    this.supportsInventory = false,
    this.linkState = VaultLinkState.csvOnly,
    this.linkDetail = '',
  });

  final VaultConnectorId id;
  final String titleKey;
  final VaultWriteKind writeKind;
  final bool directAvailable;
  final bool supportsInventory;
  final VaultLinkState linkState;
  final String linkDetail;

  bool get canPullInventory =>
      supportsInventory &&
      writeKind == VaultWriteKind.direct &&
      linkState == VaultLinkState.ready;
}

/// Shared picker + install / unlock / recheck for Settings and step 2.
class VaultConnectionPanel extends StatelessWidget {
  const VaultConnectionPanel({
    super.key,
    required this.keepers,
    this.selectedKeeper,
    this.onSelectKeeper,
    this.onRecheckVaultLink,
    this.onInstallVaultCli,
    this.onUnlockVaultHelp,
    this.busy = false,
    this.title,
    this.body,
    this.accent,
    this.footer,
    this.workProgress,
    this.lastCompleted,
  });

  final List<VaultKeeperChoice> keepers;
  final VaultConnectorId? selectedKeeper;
  final ValueChanged<VaultConnectorId>? onSelectKeeper;
  final Future<void> Function()? onRecheckVaultLink;
  final Future<void> Function()? onInstallVaultCli;
  final Future<void> Function()? onUnlockVaultHelp;
  final bool busy;
  final String? title;
  final String? body;
  final Color? accent;
  final Widget? footer;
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

    return SurfacePanel(
      accent: accent ?? Imoved.recorded.withValues(alpha: 0.45),
      padding: const EdgeInsetsDirectional.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title ?? l10n.vaultConnectTitle, style: Imoved.label),
          const SizedBox(height: 8),
          Text(
            body ?? l10n.vaultConnectBody,
            style: Imoved.quiet.copyWith(fontSize: 14),
          ),
          const SizedBox(height: 12),
          CardWorkProgress(
            progress: workProgress,
            phases: const {
              WorkPhase.vaultSetup,
              WorkPhase.vaultPull,
              WorkPhase.vaultUpdate,
            },
          ),
          LastCompletedLine(when: lastCompleted, busy: busy),
          if (keepers.isNotEmpty && onSelectKeeper != null) ...[
            const SizedBox(height: 12),
            Text(l10n.vaultKeeperLabel, style: Imoved.label),
            const SizedBox(height: 6),
            DropdownButtonFormField<VaultConnectorId>(
              key: Key('vault-keeper-${selected?.id.name ?? 'none'}'),
              initialValue: selected?.id,
              decoration: const InputDecoration(isDense: true),
              items: [
                for (final keeper in keepers)
                  DropdownMenuItem(
                    value: keeper.id,
                    child: Text(
                      '${l10n.vaultKeeperTitle(keeper.titleKey)}'
                      '${keeperStatusSuffix(l10n, keeper)}',
                    ),
                  ),
              ],
              onChanged: busy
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
                    onPressed: busy ? null : () => onInstallVaultCli!(),
                    child: Text(l10n.vaultLinkInstallCli),
                  ),
                if (linkState == VaultLinkState.needsUnlock &&
                    onUnlockVaultHelp != null)
                  FilledButton(
                    onPressed: busy ? null : () => onUnlockVaultHelp!(),
                    child: Text(l10n.vaultLinkUnlock),
                  ),
                if (onRecheckVaultLink != null)
                  OutlinedButton(
                    onPressed: busy ? null : () => onRecheckVaultLink!(),
                    child: Text(
                      busy
                          ? l10n.vaultLinkRecheckBusy
                          : l10n.vaultLinkRecheck,
                    ),
                  ),
              ],
            ),
          ],
          if (footer != null) ...[
            const SizedBox(height: 12),
            footer!,
          ],
        ],
      ),
    );
  }
}

String keeperStatusSuffix(AppLocalizations l10n, VaultKeeperChoice keeper) {
  return switch (keeper.linkState) {
    VaultLinkState.ready => ' — ${l10n.vaultLinkReadyShort}',
    VaultLinkState.missingCli => ' — ${l10n.vaultLinkMissingShort}',
    VaultLinkState.needsUnlock => ' — ${l10n.vaultLinkUnlockShort}',
    VaultLinkState.csvOnly => ' — ${l10n.vaultLinkCsvShort}',
  };
}
