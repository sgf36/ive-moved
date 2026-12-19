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

/// Which move step the how-to panel should treat as current.
///
/// Vault updates pending on a few logins must not jump the whole move to
/// step 5 while other logins are still unrecorded.
GuidePhase moveGuidePhase({
  required bool hasAccounts,
  required bool hasUnrecorded,
  required bool hasMailSignals,
  required bool hasVaultPending,
}) {
  if (!hasAccounts) return GuidePhase.importLogins;
  if (hasUnrecorded) {
    return hasMailSignals ? GuidePhase.workList : GuidePhase.optionalRank;
  }
  if (hasVaultPending) return GuidePhase.updateVault;
  return GuidePhase.workList;
}

/// Overall move steps for start / run / mailbox.
List<WalkthroughStep> buildMoveWalkthrough({
  required AppLocalizations l10n,
  required GuidePhase phase,
  bool hasAccounts = false,
  bool hasMailSignals = false,
  bool hasUnrecorded = true,
}) {
  final importDone = hasAccounts;
  final rankDone = hasMailSignals;
  final working = hasAccounts &&
      (phase == GuidePhase.workList ||
          phase == GuidePhase.perLogin ||
          phase == GuidePhase.updateVault);
  final changingLogins = hasUnrecorded || phase == GuidePhase.perLogin;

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
      done: hasAccounts && !hasUnrecorded,
      current: (phase == GuidePhase.workList || phase == GuidePhase.perLogin) &&
          changingLogins,
    ),
    WalkthroughStep(
      title: l10n.guideStep5Title,
      body: l10n.guideStep5Body,
      done: false,
      current: phase == GuidePhase.updateVault,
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
  final hasSteps = account.steps.isNotEmpty;
  return [
    WalkthroughStep(
      title: l10n.guideLoginStep1Title,
      body: l10n.guideLoginStep1Body,
      done: recorded,
      current: !recorded && !hasSteps,
    ),
    WalkthroughStep(
      title: l10n.guideLoginStep2Title,
      body: l10n.guideLoginStep2Body,
      done: recorded,
      current: !recorded && hasSteps,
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

bool accountsHaveUnrecorded(Iterable<AccountItem> accounts) {
  for (final account in accounts) {
    if (account.outcome == Outcome.unset) return true;
  }
  return false;
}
