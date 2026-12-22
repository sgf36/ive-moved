import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:ive_moved/l10n/locale_resolve.dart';
import 'package:ive_moved/l10n/translations.dart';
import 'package:ive_moved/vault/setup.dart';
import 'package:ive_moved/mail/providers.dart';
import 'package:ive_moved/priority.dart';
import 'package:ive_moved/work_progress.dart';

/// Brand display name — never translated.
const brandName = "I've Moved";

class AppLocalizations {
  AppLocalizations(this.locale) : _table = lookupTranslations(locale);

  final Locale locale;
  final Map<String, String> _table;

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static AppLocalizations of(BuildContext context) {
    final found = Localizations.of<AppLocalizations>(context, AppLocalizations);
    assert(found != null, 'AppLocalizations not found');
    return found!;
  }

  String _t(String key) => _table[key] ?? englishStrings[key] ?? key;

  String get tagline => _t('tagline');
  String get yourMoves => _t('yourMoves');
  String get newMove => _t('newMove');
  String get whereShouldMailGo => _t('whereShouldMailGo');
  String get whereShouldMailGoBody => _t('whereShouldMailGoBody');
  String get howAMoveWorks => _t('howAMoveWorks');
  String get howTellPeopleWorks => _t('howTellPeopleWorks');
  String get howSetupWorks => _t('howSetupWorks');
  String get setupSurfaceTitle => _t('setupSurfaceTitle');
  String get setupSurfaceBody => _t('setupSurfaceBody');
  String get setupReadMail => _t('setupReadMail');
  String get setupReadMailForwarded => _t('setupReadMailForwarded');
  String get setupReadOutlook => _t('setupReadOutlook');
  String get setupReadOutlookForwarded => _t('setupReadOutlookForwarded');
  String get setupReading => _t('setupReading');
  String get setupMailDone => _t('setupMailDone');
  String get setupMailDoneHint => _t('setupMailDoneHint');
  String get setupMailRereading => _t('setupMailRereading');
  String get setupNeedMailbox => _t('setupNeedMailbox');
  String get setupConnectBoth => _t('setupConnectBoth');
  String get setupConnectBothBody => _t('setupConnectBothBody');
  String setupOldInbox(String email) =>
      _t('setupOldInbox').replaceAll('{email}', email);
  String setupNewInbox(String email) =>
      _t('setupNewInbox').replaceAll('{email}', email);
  String get setupInboxConnected => _t('setupInboxConnected');
  String get setupInboxMissing => _t('setupInboxMissing');
  String get setupNeedBothInboxes => _t('setupNeedBothInboxes');
  String get verifyMailTitle => _t('verifyMailTitle');
  String get verifyMailBody => _t('verifyMailBody');
  String get verifyMailLook => _t('verifyMailLook');
  String get verifyMailLooking => _t('verifyMailLooking');
  String get verifyMailNone => _t('verifyMailNone');
  String get verifyMailNeedInbox => _t('verifyMailNeedInbox');
  String verifyMailIn(String email) =>
      _t('verifyMailIn').replaceAll('{email}', email);
  String get verifyMailCopyCode => _t('verifyMailCopyCode');
  String get verifyMailCopyLink => _t('verifyMailCopyLink');
  String get verifyMailFailed => _t('verifyMailFailed');
  String get setupGoLogins => _t('setupGoLogins');
  String get setupGoPeople => _t('setupGoPeople');
  String setupStepLoginsDone(int count) =>
      _t('setupStepLoginsDone').replaceAll('{count}', '$count');
  String get setupReadMailNeedLogins => _t('setupReadMailNeedLogins');
  String get backToSetup => _t('backToSetup');
  String get restartSetup => _t('restartSetup');
  String get restartSetupTitle => _t('restartSetupTitle');
  String get restartSetupBody => _t('restartSetupBody');
  String get restartSetupConfirm => _t('restartSetupConfirm');
  String get loginsNeedSetup => _t('loginsNeedSetup');
  String get peopleNeedSetup => _t('peopleNeedSetup');
  String get guideSetupStep1Title => _t('guideSetupStep1Title');
  String get guideSetupStep1Body => _t('guideSetupStep1Body');
  String get guideSetupStep2Title => _t('guideSetupStep2Title');
  String get guideSetupStep2Body => _t('guideSetupStep2Body');
  String get guideSetupStep3Title => _t('guideSetupStep3Title');
  String get guideSetupStep3Body => _t('guideSetupStep3Body');
  String get guidePeopleStep1Title => _t('guidePeopleStep1Title');
  String get guidePeopleStep1Body => _t('guidePeopleStep1Body');
  String get guidePeopleStep2Title => _t('guidePeopleStep2Title');
  String get guidePeopleStep2Body => _t('guidePeopleStep2Body');
  String get guidePeopleStep3Title => _t('guidePeopleStep3Title');
  String get guidePeopleStep3Body => _t('guidePeopleStep3Body');
  String get howThisLoginWorks => _t('howThisLoginWorks');
  String get guideStep1Title => _t('guideStep1Title');
  String get guideStep1Body => _t('guideStep1Body');
  String get guideStep2Title => _t('guideStep2Title');
  String get guideStep2Body => _t('guideStep2Body');
  String get guideStep3Title => _t('guideStep3Title');
  String get guideStep3Body => _t('guideStep3Body');
  String get guideStep4Title => _t('guideStep4Title');
  String get guideStep4Body => _t('guideStep4Body');
  String get guideStep5Title => _t('guideStep5Title');
  String get guideStep5Body => _t('guideStep5Body');
  String get guideLoginStep1Title => _t('guideLoginStep1Title');
  String get guideLoginStep1Body => _t('guideLoginStep1Body');
  String get guideLoginStep2Title => _t('guideLoginStep2Title');
  String get guideLoginStep2Body => _t('guideLoginStep2Body');
  String get guideLoginStep3Title => _t('guideLoginStep3Title');
  String get guideLoginStep3Body => _t('guideLoginStep3Body');
  String get guideLoginStep4Title => _t('guideLoginStep4Title');
  String get guideLoginStep4Body => _t('guideLoginStep4Body');
  String get youAreHere => _t('youAreHere');
  String get vaultUpdateTitle => _t('vaultUpdateTitle');
  String get vaultUpdateBody => _t('vaultUpdateBody');
  String get vaultUpdateRecommended => _t('vaultUpdateRecommended');
  String get vaultUpdateIfUnavailable => _t('vaultUpdateIfUnavailable');
  String get vaultUpdatePasteYourself => _t('vaultUpdatePasteYourself');
  String get vaultUpdateLastResortLabel => _t('vaultUpdateLastResortLabel');
  String get vaultConnectTitle => _t('vaultConnectTitle');
  String get vaultConnectBody => _t('vaultConnectBody');
  String vaultBringInFrom(String keeper) =>
      _t('vaultBringInFrom').replaceAll('{keeper}', keeper);
  String vaultBringInFromBusy(String keeper) =>
      _t('vaultBringInFromBusy').replaceAll('{keeper}', keeper);
  String get vaultCsvFallback => _t('vaultCsvFallback');
  String get vaultKeeperLabel => _t('vaultKeeperLabel');
  String vaultKeeperTitle(String titleKey) => _t(titleKey);
  String vaultUpdateDirect(String keeper) =>
      _t('vaultUpdateDirect').replaceAll('{keeper}', keeper);
  String vaultUpdateDirectBusy(String keeper) =>
      _t('vaultUpdateDirectBusy').replaceAll('{keeper}', keeper);
  String vaultUpdateDirectDone(String keeper, int updated, int skipped) =>
      _t('vaultUpdateDirectDone')
          .replaceAll('{keeper}', keeper)
          .replaceAll('{updated}', '$updated')
          .replaceAll('{skipped}', '$skipped');
  String get vaultUpdateIn1Password => _t('vaultUpdateIn1Password');
  String get vaultUpdateIn1PasswordBusy => _t('vaultUpdateIn1PasswordBusy');
  String vaultUpdateIn1PasswordDone(int updated, int skipped) => _t(
    'vaultUpdateIn1PasswordDone',
  ).replaceAll('{updated}', '$updated').replaceAll('{skipped}', '$skipped');
  String get vaultOpCliMissing => _t('vaultOpCliMissing');
  String get vaultOpNotSignedIn => _t('vaultOpNotSignedIn');
  String get vaultOpFailed => _t('vaultOpFailed');
  String get vaultNeedDatabase => _t('vaultNeedDatabase');
  String get vaultImportReady => _t('vaultImportReady');

  String vaultConnectorError(String code) => switch (code) {
    'cli_missing' => vaultOpCliMissing,
    'not_signed_in' ||
    'not_unlocked' ||
    'op_cli_integration' => vaultOpNotSignedIn,
    'need_database' || 'need_password' => vaultNeedDatabase,
    'reveal_unsupported' => vaultCredentialsRevealFailed,
    'use_csv' => vaultCsvFallback,
    _ => vaultOpFailed,
  };

  String onePasswordError(String code) => vaultConnectorError(code);
  String get vaultImportReadyTitle => _t('vaultImportReadyTitle');
  String get vaultImportReadyBody => _t('vaultImportReadyBody');
  String get vaultImportReadyConfirm => _t('vaultImportReadyConfirm');
  String get vaultImportReadyCancel => _t('vaultImportReadyCancel');
  String get vaultChecklistFallback => _t('vaultChecklistFallback');
  String get vaultExportWarningTitle => _t('vaultExportWarningTitle');
  String get vaultExportWarningBody => _t('vaultExportWarningBody');
  String get vaultExportConfirm => _t('vaultExportConfirm');
  String get vaultExportCancel => _t('vaultExportCancel');
  String get copyNewEmail => _t('copyNewEmail');
  String get copyOldToNew => _t('copyOldToNew');
  String get newEmailCopied => _t('newEmailCopied');
  String get oldToNewCopied => _t('oldToNewCopied');
  String get exportVaultUpdates => _t('exportVaultUpdates');
  String get vaultExportSaved => _t('vaultExportSaved');
  String vaultImportSaved(int updated) =>
      _t('vaultImportSaved').replaceAll('{updated}', '$updated');
  String get vaultExportEmpty => _t('vaultExportEmpty');
  String get vaultExportFailed => _t('vaultExportFailed');
  String get vaultRewriteNoPasswordColumn => _t('vaultRewriteNoPasswordColumn');
  String get vaultRewriteNoneMatched => _t('vaultRewriteNoneMatched');
  String get vaultRewriteUnreadable => _t('vaultRewriteUnreadable');
  String get vaultUsernameUpdated => _t('vaultUsernameUpdated');
  String get vaultCredentials => _t('vaultCredentials');
  String get vaultCredentialsTitle => _t('vaultCredentialsTitle');
  String get vaultCredentialsBody => _t('vaultCredentialsBody');
  String get vaultCredentialsOpen => _t('vaultCredentialsOpen');
  String get vaultCredentialsReveal => _t('vaultCredentialsReveal');
  String get vaultCredentialsRevealBusy => _t('vaultCredentialsRevealBusy');
  String get vaultCredentialsUsername => _t('vaultCredentialsUsername');
  String get vaultCredentialsPassword => _t('vaultCredentialsPassword');
  String get vaultCredentialsCopyUser => _t('vaultCredentialsCopyUser');
  String get vaultCredentialsCopyPass => _t('vaultCredentialsCopyPass');
  String get vaultCredentialsClose => _t('vaultCredentialsClose');
  String get vaultCredentialsOpenFailed => _t('vaultCredentialsOpenFailed');
  String get vaultCredentialsRevealFailed => _t('vaultCredentialsRevealFailed');
  String get vaultCredentialsRevealMissing =>
      _t('vaultCredentialsRevealMissing');
  String vaultCredentialsRef(String ref) =>
      _t('vaultCredentialsRef').replaceAll('{ref}', ref);
  String get vaultLinkInstallCli => _t('vaultLinkInstallCli');
  String get vaultLinkUnlock => _t('vaultLinkUnlock');
  String get vaultLinkRecheck => _t('vaultLinkRecheck');
  String get vaultLinkRecheckBusy => _t('vaultLinkRecheckBusy');
  String get vaultLinkReadyShort => _t('vaultLinkReadyShort');
  String get vaultLinkMissingShort => _t('vaultLinkMissingShort');
  String get vaultLinkUnlockShort => _t('vaultLinkUnlockShort');
  String get vaultLinkCsvShort => _t('vaultLinkCsvShort');
  String get vaultLinkInstallDone => _t('vaultLinkInstallDone');
  String get vaultLinkInstallOpenedHelp => _t('vaultLinkInstallOpenedHelp');
  String get vaultLinkInstallFailed => _t('vaultLinkInstallFailed');
  String get vaultLinkUnlockOpened => _t('vaultLinkUnlockOpened');

  String vaultLinkStatus(VaultLinkState state, String detail, String keeper) {
    switch (state) {
      case VaultLinkState.ready:
        final suffix = detail.trim().isEmpty
            ? ''
            : _t(
                'vaultLinkDetailAccount',
              ).replaceAll('{detail}', detail.trim());
        return _t(
          'vaultLinkStatusReady',
        ).replaceAll('{keeper}', keeper).replaceAll('{detail}', suffix);
      case VaultLinkState.missingCli:
        return _t('vaultLinkStatusMissing').replaceAll('{keeper}', keeper);
      case VaultLinkState.needsUnlock:
        final extra = switch (detail) {
          'bw_session' => _t('vaultLinkDetailBwSession'),
          'need_database' ||
          'need_password' => _t('vaultLinkDetailNeedDatabase'),
          'not_signed_in' || 'not_unlocked' || 'op_cli_integration' =>
            keeper == '1Password' ? _t('vaultLinkDetailOpCli') : '',
          _ =>
            detail.trim().isEmpty
                ? ''
                : _t(
                    'vaultLinkDetailAccount',
                  ).replaceAll('{detail}', detail.trim()),
        };
        return _t(
          'vaultLinkStatusUnlock',
        ).replaceAll('{keeper}', keeper).replaceAll('{detail}', extra);
      case VaultLinkState.csvOnly:
        return _t('vaultLinkStatusCsv').replaceAll('{keeper}', keeper);
    }
  }

  String vaultRewriteError(String code) => switch (code) {
    'no_password_column' => vaultRewriteNoPasswordColumn,
    'none_matched' => vaultRewriteNoneMatched,
    'unreadable' ||
    'empty' ||
    'no website column' ||
    'no_username_column' => vaultRewriteUnreadable,
    _ => vaultExportFailed,
  };
  String get oldAddress => _t('oldAddress');
  String get newAddress => _t('newAddress');
  String get startThisMove => _t('startThisMove');
  String get bothNeedAt => _t('bothNeedAt');
  String get newMustDiffer => _t('newMustDiffer');
  String priceSentence(String price) =>
      _t('priceSentence').replaceAll('{price}', price);
  String get developmentNote => _t('developmentNote');
  String get loadError => _t('loadError');
  String get startFresh => _t('startFresh');
  String get removeMoveTitle => _t('removeMoveTitle');
  String get removeMoveBody => _t('removeMoveBody');
  String get keepIt => _t('keepIt');
  String get remove => _t('remove');
  String get removeThisMove => _t('removeThisMove');
  String get removeThisLogin => _t('removeThisLogin');
  String get removeLoginTitle => _t('removeLoginTitle');
  String get removeLoginBody => _t('removeLoginBody');
  String get removeThisPerson => _t('removeThisPerson');
  String get removePersonTitle => _t('removePersonTitle');
  String get removePersonBody => _t('removePersonBody');
  String get alreadyChanged => _t('alreadyChanged');
  String leavingDomain(String domain) =>
      _t('leavingDomain').replaceAll('{domain}', domain);
  String openThrough(String date) =>
      _t('openThrough').replaceAll('{date}', date);
  String runEndedOn(String date) => _t('runEndedOn').replaceAll('{date}', date);
  String recordedOf(int recorded, int total) => _t(
    'recordedOf',
  ).replaceAll('{recorded}', '$recorded').replaceAll('{total}', '$total');
  String progressSummary(int recorded, int total) {
    if (total <= 0) return recordedOf(recorded, total);
    if (recorded <= 0) {
      return _t('progressNone').replaceAll('{total}', '$total');
    }
    if (recorded >= total) {
      return _t('progressComplete').replaceAll('{total}', '$total');
    }
    return _t(
      'progressPartial',
    ).replaceAll('{recorded}', '$recorded').replaceAll('{total}', '$total');
  }

  String get runEndedNote => _t('runEndedNote');
  String get bringInLogins => _t('bringInLogins');
  String get bringInLoginsBody => _t('bringInLoginsBody');
  String get addAnotherExport => _t('addAnotherExport');
  String get importTheseLogins => _t('importTheseLogins');
  String get reading => _t('reading');
  String get csvHint => _t('csvHint');
  String get signedInWithAddress => _t('signedInWithAddress');
  String get otherSavedLogins => _t('otherSavedLogins');
  String get whatNextTitle => _t('whatNextTitle');
  String get whatNextBody => _t('whatNextBody');
  String get whatNextProviderBody => _t('whatNextProviderBody');
  String continueWithAccount(String name) =>
      _t('continueWithAccount').replaceAll('{name}', name);
  String get continueWithSites => _t('continueWithSites');
  String get tapRowToOpen => _t('tapRowToOpen');
  String get providerAskTitle => _t('providerAskTitle');
  String get providerAskBody => _t('providerAskBody');
  String get providerAskFind => _t('providerAskFind');
  String get providerAskFinding => _t('providerAskFinding');
  String providerAskFound(int count) =>
      _t('providerAskFound').replaceAll('{count}', '$count');
  String providerAskChecked(int checked, int total) => _t(
    'providerAskChecked',
  ).replaceAll('{checked}', '$checked').replaceAll('{total}', '$total');
  String get providerAskNone => _t('providerAskNone');
  String get providerAskDraft => _t('providerAskDraft');
  String get providerAskSend => _t('providerAskSend');
  String get providerAskSending => _t('providerAskSending');
  String get providerAskNeedMailbox => _t('providerAskNeedMailbox');
  String get providerAskNeedAi => _t('providerAskNeedAi');
  String get providerAskBadge => _t('providerAskBadge');
  String get providerAskAll => _t('providerAskAll');
  String get providerAskDeselectAll => _t('providerAskDeselectAll');
  String get providerAskNoneSelected => _t('providerAskNoneSelected');
  String get providerAskDraftTitle => _t('providerAskDraftTitle');
  String get providerAskSendTitle => _t('providerAskSendTitle');
  String get providerAskSendBody => _t('providerAskSendBody');
  String get providerAskSendConfirm => _t('providerAskSendConfirm');
  String get providerAskSent => _t('providerAskSent');
  String providerAskSentCount(int sent, int total) => _t(
    'providerAskSentCount',
  ).replaceAll('{sent}', '$sent').replaceAll('{total}', '$total');
  String get providerAskSendFailed => _t('providerAskSendFailed');
  String providerAskSubject(String host) =>
      _t('providerAskSubject').replaceAll('{host}', host);
  String providerAskTemplate({
    required String host,
    required String oldEmail,
    required String newEmail,
    required String username,
  }) => _t('providerAskTemplate')
      .replaceAll('{host}', host)
      .replaceAll('{old}', oldEmail)
      .replaceAll('{new}', newEmail)
      .replaceAll('{username}', username);
  String get providerAskToHint => _t('providerAskToHint');
  String get channelEmailLabel => _t('channelEmailLabel');
  String get channelWebLabel => _t('channelWebLabel');
  String get guideLoginProviderTitle => _t('guideLoginProviderTitle');
  String get guideLoginProviderBody => _t('guideLoginProviderBody');
  String get allCaughtUp => _t('allCaughtUp');
  String get priorityExplainer => _t('priorityExplainer');
  String get rankWithMailbox => _t('rankWithMailbox');
  String get rankingFromMailbox => _t('rankingFromMailbox');
  String get connectMailboxToRank => _t('connectMailboxToRank');
  String rankedBoosted(int boosted, int total) => _t(
    'rankedBoosted',
  ).replaceAll('{boosted}', '$boosted').replaceAll('{total}', '$total');
  String get rankFailed => _t('rankFailed');
  String get rankNeedLogins => _t('rankNeedLogins');
  String get rankAgainAfterLogins => _t('rankAgainAfterLogins');
  String get bandEssential => _t('bandEssential');
  String get bandImportant => _t('bandImportant');
  String get bandJudgment => _t('bandJudgment');
  String get bandOptional => _t('bandOptional');
  String get bandDisregard => _t('bandDisregard');
  String get bandEssentialBody => _t('bandEssentialBody');
  String get bandImportantBody => _t('bandImportantBody');
  String get bandJudgmentBody => _t('bandJudgmentBody');
  String get bandOptionalBody => _t('bandOptionalBody');
  String get bandDisregardBody => _t('bandDisregardBody');
  String get bandEmpty => _t('bandEmpty');
  String bandTitle(PriorityBand band) => switch (band) {
    PriorityBand.essential => bandEssential,
    PriorityBand.important => bandImportant,
    PriorityBand.judgment => bandJudgment,
    PriorityBand.optional => bandOptional,
    PriorityBand.disregard => bandDisregard,
  };
  String bandBody(PriorityBand band) => switch (band) {
    PriorityBand.essential => bandEssentialBody,
    PriorityBand.important => bandImportantBody,
    PriorityBand.judgment => bandJudgmentBody,
    PriorityBand.optional => bandOptionalBody,
    PriorityBand.disregard => bandDisregardBody,
  };
  String get mailHitLabel => _t('mailHitLabel');
  String lastUsedLabel(String date) =>
      _t('lastUsedLabel').replaceAll('{date}', date);
  String get noneMatchOld => _t('noneMatchOld');
  String get ended => _t('ended');
  String get noLoginsYet => _t('noLoginsYet');
  String recordedProgress(int recorded, int total) {
    if (total <= 0) {
      return _t(
        'recordedProgress',
      ).replaceAll('{recorded}', '$recorded').replaceAll('{total}', '$total');
    }
    if (recorded <= 0) {
      return _t('railProgressNone').replaceAll('{total}', '$total');
    }
    if (recorded >= total) return _t('railProgressComplete');
    return _t(
      'railProgressPartial',
    ).replaceAll('{recorded}', '$recorded').replaceAll('{total}', '$total');
  }

  String get allAccounts => _t('allAccounts');
  String get whatHappened => _t('whatHappened');
  String get theWayThrough => _t('theWayThrough');
  String get theWayThroughBody => _t('theWayThroughBody');
  String get addAStep => _t('addAStep');
  String get addStepHint => _t('addStepHint');
  String get addStep => _t('addStep');
  String get pagePath => _t('pagePath');
  String get pagePathHint => _t('pagePathHint');
  String get pathNeedsSlash => _t('pathNeedsSlash');
  String get pathNoQuery => _t('pathNoQuery');
  String get pathOffSite => _t('pathOffSite');
  String get playbookIntro => _t('playbookIntro');
  String get sharedPlaybook => _t('sharedPlaybook');
  String get wholeNote => _t('wholeNote');
  String get host => _t('host');
  String get path => _t('path');
  String get steps => _t('steps');
  String get result => _t('result');
  String get none => _t('none');
  String get noteHasAddress => _t('noteHasAddress');
  String get fixPathBeforeSave => _t('fixPathBeforeSave');
  String get runClosedPlaybook => _t('runClosedPlaybook');
  String get savedOnComputer => _t('savedOnComputer');
  String get saveForPlaybook => _t('saveForPlaybook');
  String get updateSavedNote => _t('updateSavedNote');
  String get sharingNotConnected => _t('sharingNotConnected');
  String get guidedChanges => _t('guidedChanges');
  String guidedChangesBody(String domain) =>
      _t('guidedChangesBody').replaceAll('{domain}', domain);
  String guidedOpenThrough(String date) =>
      _t('guidedOpenThrough').replaceAll('{date}', date);
  String get storePurchaseLater => _t('storePurchaseLater');
  String get outcomeUnset => _t('outcomeUnset');
  String get outcomeChanged => _t('outcomeChanged');
  String get outcomeBothInboxes => _t('outcomeBothInboxes');
  String get outcomeSupport => _t('outcomeSupport');
  String get outcomeImpossible => _t('outcomeImpossible');
  String get outcomeChangedTitle => _t('outcomeChangedTitle');
  String get outcomeBothInboxesTitle => _t('outcomeBothInboxesTitle');
  String get outcomeSupportTitle => _t('outcomeSupportTitle');
  String get outcomeImpossibleTitle => _t('outcomeImpossibleTitle');
  String get outcomeChangedDetail => _t('outcomeChangedDetail');
  String get outcomeBothInboxesDetail => _t('outcomeBothInboxesDetail');
  String get outcomeSupportDetail => _t('outcomeSupportDetail');
  String get outcomeImpossibleDetail => _t('outcomeImpossibleDetail');
  String get csvEmpty => _t('csvEmpty');
  String get csvUnreadable => _t('csvUnreadable');
  String get csvNoWebsiteColumn => _t('csvNoWebsiteColumn');
  String loginsAdded(int added) =>
      _t('loginsAdded').replaceAll('{added}', '$added');
  String loginsAddedWithSkipped(int added, int skipped) => _t(
    'loginsAddedWithSkipped',
  ).replaceAll('{added}', '$added').replaceAll('{skipped}', '$skipped');
  String get settings => _t('settings');
  String get aiSettings => _t('aiSettings');
  String get aiProvider => _t('aiProvider');
  String get apiKey => _t('apiKey');
  String get forgetKey => _t('forgetKey');
  String get baseUrlOptional => _t('baseUrlOptional');
  String get modelOptional => _t('modelOptional');
  String get aiModel => _t('aiModel');
  String get aiFindModels => _t('aiFindModels');
  String aiFindingModels(String provider) =>
      _t('aiFindingModels').replaceAll('{provider}', provider);
  String aiModelsFound(String provider) =>
      _t('aiModelsFound').replaceAll('{provider}', provider);
  String get aiPickModel => _t('aiPickModel');
  String get aiNeedModel => _t('aiNeedModel');
  String get aiNoModels => _t('aiNoModels');
  String get aiSearchModels => _t('aiSearchModels');
  String aiModelSelected(String model) =>
      _t('aiModelSelected').replaceAll('{model}', model);
  String get saveAiSettings => _t('saveAiSettings');
  String get aiTestConnection => _t('aiTestConnection');
  String get aiTesting => _t('aiTesting');
  String get aiTestOk => _t('aiTestOk');
  String get aiTestNeedKey => _t('aiTestNeedKey');
  String aiTestFailed(String detail) =>
      _t('aiTestFailed').replaceAll('{detail}', detail);
  String get aiKeyKeptNote => _t('aiKeyKeptNote');
  String get noAiKeyEnrollTitle => _t('noAiKeyEnrollTitle');
  String get noAiKeyEnrollBody => _t('noAiKeyEnrollBody');
  String get noAiKeyEnrollOpen => _t('noAiKeyEnrollOpen');
  String aggregatorAffiliateNote(String provider) =>
      _t('aggregatorAffiliateNote').replaceAll('{provider}', provider);
  String get suggestWithAi => _t('suggestWithAi');
  String get approveSuggestion => _t('approveSuggestion');
  String get discardSuggestion => _t('discardSuggestion');
  String get suggestionPending => _t('suggestionPending');
  String get aiNotConfigured => _t('aiNotConfigured');
  String get backToApp => _t('backToApp');
  String get connectMailbox => _t('connectMailbox');
  String get connectMailboxBody => _t('connectMailboxBody');
  String get multipleMailboxesNote => _t('multipleMailboxesNote');
  String get addAnotherMailbox => _t('addAnotherMailbox');
  String get microsoftMailbox => _t('microsoftMailbox');
  String get googleMailbox => _t('googleMailbox');
  String get oauthNotConfigured => _t('oauthNotConfigured');
  String get connect => _t('connect');
  String get disconnect => _t('disconnect');
  String get icloudYahooNote => _t('icloudYahooNote');
  String get icloudMailbox => _t('icloudMailbox');
  String get yahooMailbox => _t('yahooMailbox');
  String get aolMailbox => _t('aolMailbox');
  String get zohoMailbox => _t('zohoMailbox');
  String get fastmailMailbox => _t('fastmailMailbox');
  String get gmxMailbox => _t('gmxMailbox');
  String get otherMailbox => _t('otherMailbox');
  String get appPassword => _t('appPassword');
  String get imapHost => _t('imapHost');
  String get imapAppPasswordHelp => _t('imapAppPasswordHelp');
  String get oauthPreferredNote => _t('oauthPreferredNote');
  String get enterpriseOauthNote => _t('enterpriseOauthNote');
  String get adminConsentTitle => _t('adminConsentTitle');
  String get adminConsentBody => _t('adminConsentBody');
  String get adminConsentJustification => _t('adminConsentJustification');
  String get copyJustification => _t('copyJustification');
  String get justificationCopied => _t('justificationCopied');
  String get useCsvInstead => _t('useCsvInstead');
  String get importFromOutlookDesktop => _t('importFromOutlookDesktop');
  String outlookDesktopConnected(String email) =>
      _t('outlookDesktopConnected').replaceAll('{email}', email);
  String get searchLogins => _t('searchLogins');
  String get searchPeople => _t('searchPeople');
  String get searchProviders => _t('searchProviders');
  String get searchNoMatches => _t('searchNoMatches');
  String get clearSearch => _t('clearSearch');
  String get progressWorking => _t('progressWorking');
  String progressCount(int done, int total) => _t(
    'progressCount',
  ).replaceAll('{done}', '$done').replaceAll('{total}', '$total');
  String progressMailboxCount(int index, int total) => _t(
    'progressMailboxCount',
  ).replaceAll('{index}', '$index').replaceAll('{total}', '$total');
  String progressReadingMail(String mailbox) =>
      _t('progressReadingMail').replaceAll('{mailbox}', mailbox);
  String progressReadingHeaders(String mailbox) =>
      _t('progressReadingHeaders').replaceAll('{mailbox}', mailbox);
  String progressReadingOutlook(String mailbox) =>
      _t('progressReadingOutlook').replaceAll('{mailbox}', mailbox);
  String get progressPlaybook => _t('progressPlaybook');
  String progressResearch(String host) =>
      _t('progressResearch').replaceAll('{host}', host);
  String progressSending(int done, int total) => _t(
    'progressSending',
  ).replaceAll('{done}', '$done').replaceAll('{total}', '$total');
  String get progressVaultPull => _t('progressVaultPull');
  String get progressVaultUpdate => _t('progressVaultUpdate');
  String get progressConnecting => _t('progressConnecting');
  String get progressVerification => _t('progressVerification');
  String get progressImport => _t('progressImport');
  String get progressNotify => _t('progressNotify');
  String get progressVaultSetup => _t('progressVaultSetup');
  String get progressMailboxAction => _t('progressMailboxAction');
  String get progressSuggesting => _t('progressSuggesting');
  String lastCompletedAt(String when) =>
      _t('lastCompletedAt').replaceAll('{when}', when);

  String workProgressLabel(WorkTick progress) {
    final mailbox = (progress.mailbox ?? '').trim();
    return switch (progress.phase) {
      WorkPhase.working => progressWorking,
      WorkPhase.readingMail =>
        mailbox.isEmpty ? progressWorking : progressReadingMail(mailbox),
      WorkPhase.readingHeaders =>
        mailbox.isEmpty
            ? rankingFromForwarded
            : progressReadingHeaders(mailbox),
      WorkPhase.readingOutlook =>
        mailbox.isEmpty ? progressWorking : progressReadingOutlook(mailbox),
      WorkPhase.playbookLookup => progressPlaybook,
      WorkPhase.researchingProviders => progressResearch(
        (progress.detail ?? '').trim().isEmpty
            ? progressWorking
            : progress.detail!.trim(),
      ),
      WorkPhase.sending =>
        progress.total > 0
            ? progressSending(progress.done, progress.total)
            : progressWorking,
      WorkPhase.vaultPull => progressVaultPull,
      WorkPhase.vaultUpdate => progressVaultUpdate,
      WorkPhase.vaultSetup => progressVaultSetup,
      WorkPhase.connectingMailbox => progressConnecting,
      WorkPhase.mailboxAction => progressMailboxAction,
      WorkPhase.verificationLook => progressVerification,
      WorkPhase.importing => progressImport,
      WorkPhase.notify => progressNotify,
      WorkPhase.suggesting => progressSuggesting,
    };
  }

  String get outlookDesktopHelp => _t('outlookDesktopHelp');
  String get outlookDesktopNotWindows => _t('outlookDesktopNotWindows');
  String get outlookDesktopMissing => _t('outlookDesktopMissing');
  String get outlookDesktopNoInbox => _t('outlookDesktopNoInbox');
  String get outlookDesktopFailed => _t('outlookDesktopFailed');
  String get rankWithOutlookDesktop => _t('rankWithOutlookDesktop');
  String get signInWithOauth => _t('signInWithOauth');

  String outlookDesktopError(String code) => switch (code) {
    'not_windows' => outlookDesktopNotWindows,
    'outlook_missing' => outlookDesktopMissing,
    'outlook_no_inbox' => outlookDesktopNoInbox,
    'outlook_no_account' => _t('outlookDesktopNoAccount'),
    'outlook_failed' => outlookDesktopFailed,
    _ => outlookDesktopFailed,
  };
  String get imapProvidersTitle => _t('imapProvidersTitle');
  String get openAppPasswordHelp => _t('openAppPasswordHelp');
  String suggestedProvider(String provider) =>
      _t('suggestedProvider').replaceAll('{provider}', provider);
  String get mailbox => _t('mailbox');

  String providerTitle(MailProvider provider) => switch (provider) {
    MailProvider.microsoft => microsoftMailbox,
    MailProvider.google => googleMailbox,
    MailProvider.icloud => icloudMailbox,
    MailProvider.yahoo => yahooMailbox,
    MailProvider.aol => aolMailbox,
    MailProvider.zoho => zohoMailbox,
    MailProvider.fastmail => fastmailMailbox,
    MailProvider.gmx => gmxMailbox,
    MailProvider.other => otherMailbox,
  };
  String get chooseCsvFile => _t('chooseCsvFile');
  String get dropCsvHint => _t('dropCsvHint');
  String get buyGuided => _t('buyGuided');
  String get purchaseNotConnected => _t('purchaseNotConnected');
  String get purchaseViaStore => _t('purchaseViaStore');
  String get purchaseFailed => _t('purchaseFailed');
  String get openChangePage => _t('openChangePage');
  String get draftNotice => _t('draftNotice');
  String get draftNoticeTitle => _t('draftNoticeTitle');
  String get draftNoticeBody => _t('draftNoticeBody');
  String get draftNoticeTo => _t('draftNoticeTo');
  String get draftNoticeSubject => _t('draftNoticeSubject');
  String draftNoticeTemplate(String oldEmail, String newEmail) => _t(
    'draftNoticeTemplate',
  ).replaceAll('{old}', oldEmail).replaceAll('{new}', newEmail);
  String get draftNoticeCopy => _t('draftNoticeCopy');
  String get draftMailSubjectLabel => _t('draftMailSubjectLabel');
  String get draftMailCopySelected => _t('draftMailCopySelected');
  String get draftMailCopyAll => _t('draftMailCopyAll');
  String draftMailCount(int count) =>
      _t('draftMailCount').replaceAll('{count}', '$count');
  String get draftMailSendSelected => _t('draftMailSendSelected');
  String get draftMailSendAll => _t('draftMailSendAll');
  String get draftMailReplyTo => _t('draftMailReplyTo');
  String get draftMailChangeFrom => _t('draftMailChangeFrom');
  String get draftWordingTitle => _t('draftWordingTitle');
  String get draftWordingBody => _t('draftWordingBody');
  String get draftWordingMessage => _t('draftWordingMessage');
  String get draftWordingContinue => _t('draftWordingContinue');
  String get draftNoticeCopied => _t('draftNoticeCopied');
  String get draftNoticeSend => _t('draftNoticeSend');
  String get draftNoticeSendConfirmTitle => _t('draftNoticeSendConfirmTitle');
  String get draftNoticeSendConfirmBody => _t('draftNoticeSendConfirmBody');
  String get draftNoticeSendConfirm => _t('draftNoticeSendConfirm');
  String get draftNoticeCancel => _t('draftNoticeCancel');
  String get draftNoticeNeedMailbox => _t('draftNoticeNeedMailbox');
  String get draftNoticeSent => _t('draftNoticeSent');
  String get draftNoticeSendFailed => _t('draftNoticeSendFailed');
  String get peopleWorkTitle => _t('peopleWorkTitle');
  String get peopleSurfaceTitle => _t('peopleSurfaceTitle');
  String get peopleSurfaceBody => _t('peopleSurfaceBody');
  String get peopleFind => _t('peopleFind');
  String get peopleFromOutlook => _t('peopleFromOutlook');
  String get peopleFinding => _t('peopleFinding');
  String peopleFound(int count) =>
      _t('peopleFound').replaceAll('{count}', '$count');
  String get peopleNone => _t('peopleNone');
  String get peopleNeedMailbox => _t('peopleNeedMailbox');
  String get peopleHigh => _t('peopleHigh');
  String get peopleNotify => _t('peopleNotify');
  String get peopleNotified => _t('peopleNotified');
  String get peopleCannotSend => _t('peopleCannotSend');
  String peoplePreviewTo(String name, String email) => _t(
    'peoplePreviewTo',
  ).replaceAll('{name}', name).replaceAll('{email}', email);
  String peopleSendFrom(String email) =>
      _t('peopleSendFrom').replaceAll('{email}', email);
  String peopleSendReplyTo(String email) =>
      _t('peopleSendReplyTo').replaceAll('{email}', email);
  String peopleSourceFrom(String email) =>
      _t('peopleSourceFrom').replaceAll('{email}', email);
  String peopleSourceFromMany(String emails) =>
      _t('peopleSourceFromMany').replaceAll('{emails}', emails);
  String get peoplePreparingSend => _t('peoplePreparingSend');
  String get forwardedMailHint => _t('forwardedMailHint');
  String get alreadyForwardsTitle => _t('alreadyForwardsTitle');
  String get alreadyForwardsBody => _t('alreadyForwardsBody');
  String get alreadyForwardsYes => _t('alreadyForwardsYes');
  String get alreadyForwardsNo => _t('alreadyForwardsNo');
  String get alreadyForwardsChosenYes => _t('alreadyForwardsChosenYes');
  String get alreadyForwardsChosenNo => _t('alreadyForwardsChosenNo');
  String get alreadyForwardsChange => _t('alreadyForwardsChange');
  String get mailboxAliasTitle => _t('mailboxAliasTitle');
  String mailboxAliasBody(String connected) =>
      _t('mailboxAliasBody').replaceAll('{connected}', connected);
  String mailboxAliasHintSameDomain(String connected, String email) => _t(
    'mailboxAliasHintSameDomain',
  ).replaceAll('{connected}', connected).replaceAll('{email}', email);
  String mailboxAliasLeaving(String email) =>
      _t('mailboxAliasLeaving').replaceAll('{email}', email);
  String mailboxAliasArriving(String email) =>
      _t('mailboxAliasArriving').replaceAll('{email}', email);
  String get mailboxAliasNeither => _t('mailboxAliasNeither');
  String mailboxAliasChosenLeaving(String connected) =>
      _t('mailboxAliasChosenLeaving').replaceAll('{connected}', connected);
  String mailboxAliasChosenArriving(String connected) =>
      _t('mailboxAliasChosenArriving').replaceAll('{connected}', connected);
  String mailboxAliasChosenNeither(String connected) =>
      _t('mailboxAliasChosenNeither').replaceAll('{connected}', connected);
  String get mailboxAliasNeedAnswer => _t('mailboxAliasNeedAnswer');
  String get alreadyForwardsNeedAnswer => _t('alreadyForwardsNeedAnswer');
  String get forwardedMailWorking => _t('forwardedMailWorking');
  String get forwardedMailOff => _t('forwardedMailOff');
  String get peopleFindForwarded => _t('peopleFindForwarded');
  String get peopleFromOutlookForwarded => _t('peopleFromOutlookForwarded');
  String get peopleFindingForwarded => _t('peopleFindingForwarded');
  String get rankWithMailboxForwarded => _t('rankWithMailboxForwarded');
  String get rankWithOutlookForwarded => _t('rankWithOutlookForwarded');
  String get rankingFromForwarded => _t('rankingFromForwarded');
  String get pickSendAccountTitle => _t('pickSendAccountTitle');
  String get pickSendAccountBody => _t('pickSendAccountBody');
  String get pickInboxAccountTitle => _t('pickInboxAccountTitle');
  String get pickInboxAccountBody => _t('pickInboxAccountBody');
  String get forwardMailTitle => _t('forwardMailTitle');
  String get forwardMailBody => _t('forwardMailBody');
  String get forwardMailEnable => _t('forwardMailEnable');
  String get forwardMailConfirmTitle => _t('forwardMailConfirmTitle');
  String forwardMailConfirm(String email, String newAddress) => _t(
    'forwardMailConfirm',
  ).replaceAll('{email}', email).replaceAll('{new}', newAddress);
  String get forwardMailDone => _t('forwardMailDone');
  String get forwardMailFailed => _t('forwardMailFailed');
  String get setAutoReply => _t('setAutoReply');
  String get autoReplyTitle => _t('autoReplyTitle');
  String get autoReplyBody => _t('autoReplyBody');
  String get autoReplyEnable => _t('autoReplyEnable');
  String get autoReplyDisable => _t('autoReplyDisable');
  String get autoReplyConfirmTitle => _t('autoReplyConfirmTitle');
  String autoReplyConfirmEnable(String email, String newAddress) => _t(
    'autoReplyConfirmEnable',
  ).replaceAll('{email}', email).replaceAll('{new}', newAddress);
  String autoReplyConfirmDisable(String email) =>
      _t('autoReplyConfirmDisable').replaceAll('{email}', email);
  String get autoReplyConfirm => _t('autoReplyConfirm');
  String get autoReplyCancel => _t('autoReplyCancel');
  String get autoReplyDone => _t('autoReplyDone');
  String get autoReplyFailed => _t('autoReplyFailed');
  String get autoReplyNeedMailbox => _t('autoReplyNeedMailbox');
  String get mailboxActionsTitle => _t('mailboxActionsTitle');
  String get playbookSyncOk => _t('playbookSyncOk');
  String get playbookSyncLocal => _t('playbookSyncLocal');
  String get rateAppTitle => _t('rateAppTitle');
  String get rateApp => _t('rateApp');
  String get rateAppBody => _t('rateAppBody');

  String mailboxError(String code) => switch (code) {
    'not_configured' => _t('mailboxErrorNotConfigured'),
    'timeout' => _t('mailboxErrorTimeout'),
    'denied' => _t('mailboxErrorDenied'),
    'admin_consent' => _t('mailboxErrorAdminConsent'),
    'imap_auth' => _t('mailboxErrorImapAuth'),
    'imap_credentials' => _t('mailboxErrorImapCredentials'),
    'imap_failed' => _t('mailboxErrorImapFailed'),
    'imap_host' => _t('mailboxErrorImapHost'),
    'imap_no_send' => _t('mailboxErrorImapNoSend'),
    'gmail_forward_manual' => _t('mailboxErrorGmailForward'),
    'smtp_failed' => _t('mailboxErrorSmtpFailed'),
    'smtp_insecure' => _t('mailboxErrorSmtpInsecure'),
    'smtp_host' => _t('mailboxErrorSmtpHost'),
    'smtp_auth' => _t('mailboxErrorSmtpAuth'),
    _ => _t('mailboxErrorGeneric'),
  };

  String csvError(String code) => switch (code) {
    'empty' => csvEmpty,
    'unreadable' => csvUnreadable,
    'no website column' => csvNoWebsiteColumn,
    _ => vaultConnectorError(code),
  };
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<AppLocalizations> load(Locale locale) {
    final resolved = resolveAppLocale(locale, materialRenderableLocales());
    return SynchronousFuture(AppLocalizations(resolved));
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
