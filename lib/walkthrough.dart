import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/vault_update.dart';

/// Where the person is in a move — drives the numbered how-to panel.
enum GuidePhase {
  /// Entering old and new addresses.
  addresses,

  /// Connecting a password manager (CSV only if there is no live connection).
  importLogins,

  /// Optional mailbox / Outlook ranking.
  optionalRank,

  /// Working the prioritized login list.
  workList,

  /// Inside one login’s guided change + outcome.
  perLogin,

  /// Updating password-manager usernames after changes.
  updateVault,
}

class WalkthroughStep {
  const WalkthroughStep({
    required this.title,
    required this.body,
    this.done = false,
    this.current = false,
  });

  final String title;
  final String body;
  final bool done;
  final bool current;
}

/// Overall move steps for start / run / mailbox.
List<WalkthroughStep> buildMoveWalkthrough({
  required AppLocalizations l10n,
  required GuidePhase phase,
  bool hasAccounts = false,
  bool hasMailSignals = false,
  bool hasVaultUpdates = false,
}) {
  final importDone = hasAccounts;
  final rankDone = hasMailSignals;
  final working = hasAccounts &&
      (phase == GuidePhase.workList ||
          phase == GuidePhase.perLogin ||
          phase == GuidePhase.updateVault);

  return [
    WalkthroughStep(
      title: l10n.guideStep1Title,
      body: l10n.guideStep1Body,
      done: phase != GuidePhase.addresses,
      current: phase == GuidePhase.addresses,
    ),
    WalkthroughStep(
      title: l10n.guideStep2Title,
      body: l10n.guideStep2Body,
      done: importDone,
      current: phase == GuidePhase.importLogins,
    ),
    WalkthroughStep(
      title: l10n.guideStep3Title,
      body: l10n.guideStep3Body,
      done: rankDone || working,
      current: phase == GuidePhase.optionalRank,
    ),
    WalkthroughStep(
      title: l10n.guideStep4Title,
      body: l10n.guideStep4Body,
      done: hasVaultUpdates || phase == GuidePhase.updateVault,
      current: phase == GuidePhase.workList || phase == GuidePhase.perLogin,
    ),
    WalkthroughStep(
      title: l10n.guideStep5Title,
      body: l10n.guideStep5Body,
      done: false,
      current: phase == GuidePhase.updateVault || hasVaultUpdates,
    ),
  ];
}

/// Short checklist on a single login screen.
List<WalkthroughStep> buildLoginWalkthrough({
  required AppLocalizations l10n,
  required AccountItem account,
}) {
  final recorded = account.outcome != Outcome.unset;
  final needsVault = outcomeNeedsVaultUpdate(account.outcome);
  return [
    WalkthroughStep(
      title: l10n.guideLoginStep1Title,
      body: l10n.guideLoginStep1Body,
      done: recorded,
      current: !recorded,
    ),
    WalkthroughStep(
      title: l10n.guideLoginStep2Title,
      body: l10n.guideLoginStep2Body,
      done: recorded,
      current: false,
    ),
    WalkthroughStep(
      title: l10n.guideLoginStep3Title,
      body: l10n.guideLoginStep3Body,
      done: recorded,
      current: false,
    ),
    WalkthroughStep(
      title: l10n.guideLoginStep4Title,
      body: l10n.guideLoginStep4Body,
      done: false,
      current: needsVault,
    ),
  ];
}

bool accountsHaveMailSignals(Iterable<AccountItem> accounts) {
  for (final account in accounts) {
    if (account.mailHits > 0) return true;
  }
  return false;
}
