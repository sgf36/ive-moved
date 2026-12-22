import 'package:flutter/widgets.dart';
import 'package:ive_moved/l10n/locale_packs.dart';
import 'package:ive_moved/l10n/locale_resolve.dart';

const englishStrings = <String, String>{
  'tagline': 'Move every account\nto a new email.',
  'yourMoves': 'Your moves',
  'newMove': 'New move',
  'whereShouldMailGo': 'Where should mail go?',
  'whereShouldMailGoBody':
      'Enter the address you are leaving, and the one that should replace it.',
  'howAMoveWorks': 'How an email move works',
  'howTellPeopleWorks': 'How telling people works',
  'howSetupWorks': 'How setup works',
  'setupSurfaceTitle': 'Setup',
  'setupSurfaceBody':
      'Do this in order: bring in saved logins, connect both inboxes, then read mail once. Ranking and Tell people fill from that pass. Sites often send a verification email to each inbox while you change a login.',
  'setupReadMail': 'Read mail',
  'setupReadMailForwarded': 'Read forwarded-mail headers',
  'setupReadOutlook': 'Read Outlook Desktop',
  'setupReadOutlookForwarded': 'Read forwarded Outlook headers',
  'setupReading': 'Reading mail once…',
  'setupMailDone':
      'Mail has been read. Logins and Tell people are filled from that pass.',
  'setupMailDoneHint':
      'Need a fresh pass? Read again here — not on Logins or Tell people.',
  'setupMailRereading':
      'This pass is still running. The last result stays until it finishes.',
  'setupNeedMailbox':
      'Connect the old inbox and the new one, then read mail once. Logins and Tell people fill from that pass. Verification messages for login changes can land in either inbox.',
  'setupConnectBoth': 'Connect old and new inboxes',
  'setupConnectBothBody':
      'Connect both the address you are leaving and the new one. When you change a login, the site often sends a verification email to each inbox. I’ve Moved can then look in both for that message.',
  'setupOldInbox': 'Leaving  {email}',
  'setupNewInbox': 'Arriving  {email}',
  'setupInboxConnected': 'Connected',
  'setupInboxMissing': 'Not connected yet',
  'setupNeedBothInboxes':
      'Connect both inboxes so verification mail for login changes can be found in either.',
  'verifyMailTitle': 'Verification mail',
  'verifyMailBody':
      'Sites often send a code or a confirm link to your old address, your new address, or both. Look in the connected inboxes — the messages stay on this device and are not saved in the move.',
  'verifyMailLook': 'Look in connected inboxes',
  'verifyMailLooking': 'Looking in connected inboxes…',
  'verifyMailNone':
      'No recent verification mail for this site in the connected inboxes.',
  'verifyMailNeedInbox':
      'Connect the missing inbox in Setup to look there too.',
  'verifyMailIn': 'In {email}',
  'verifyMailCopyCode': 'Copy code',
  'verifyMailCopyLink': 'Copy link',
  'verifyMailFailed':
      'Could not read verification mail. Try again from this login.',
  'setupGoLogins': 'Continue to logins',
  'setupGoPeople': 'Continue to Tell people',
  'setupStepLoginsDone': '{count} saved logins imported.',
  'setupReadMailNeedLogins':
      'Bring in saved logins first so Read mail can rank them. Tell people still fills from that pass.',
  'backToSetup': 'Back to Setup',
  'restartSetup': 'Restart setup from clean',
  'restartSetupTitle': 'Restart setup from clean?',
  'restartSetupBody':
      'This move keeps the old and new addresses. Logins, Tell people, aliases, the forwarding answer, and the mail pass are cleared so you can set it up again. Connected inboxes stay signed in.',
  'restartSetupConfirm': 'Restart',
  'loginsNeedSetup': 'Bring in saved logins in Setup first.',
  'peopleNeedSetup':
      'Read mail in Setup first. Tell people fills from that pass.',
  'guideSetupStep1Title': 'Bring in logins',
  'guideSetupStep1Body':
      'Connect a password manager (or drop a CSV if there is no live connection). That fills the Logins tab.',
  'guideSetupStep2Title': 'Connect both inboxes',
  'guideSetupStep2Body':
      'Connect the address you are leaving and the new one. Sites often send a verification email to each while you change a login. On Windows you can use classic Outlook Desktop if work or school blocks OAuth.',
  'guideSetupStep3Title': 'Read mail once',
  'guideSetupStep3Body':
      'One pass ranks logins and fills Tell people. Those tabs then work from that result. They do not read the mailbox again.',
  'guidePeopleStep1Title': 'Review the list',
  'guidePeopleStep1Body':
      'Setup already read the mailbox. This list keeps people who would change how they write, not mailing lists or no-reply senders.',
  'guidePeopleStep2Title': 'Check the list',
  'guidePeopleStep2Body':
      'The panel names the mailbox Setup read. High means they wrote recently or often.',
  'guidePeopleStep3Title': 'Send one notice',
  'guidePeopleStep3Body':
      'Notify opens a draft from your connected mailbox. Approve that person before anything is sent.',
  'howThisLoginWorks': 'How to finish this login',
  'guideStep1Title': 'Name the move',
  'guideStep1Body':
      'Tell I’ve Moved which address you are leaving and which address should replace it. That pair is this move.',
  'guideStep2Title': 'Bring in your saved logins',
  'guideStep2Body':
      'Connect a supported password manager in Settings (or here). When it is unlocked, I’ve Moved fills the login list from that connection — no CSV. A CSV export is only for keepers without a live connection. Passwords are discarded; only sites and usernames are kept.',
  'guideStep3Title': 'Optionally rank by recent mail',
  'guideStep3Body':
      'In Setup, connect the old mailbox (or Outlook Desktop on Windows) and read it once so tabs can put logins you still hear from near the top. You can skip this and work the list as-is.',
  'guideStep4Title': 'Change each important login',
  'guideStep4Body':
      'Start with Essential. Email providers who need a support request, then open each remaining site and change the login email there. Come back and record what happened.',
  'guideLoginProviderTitle': 'Ask this provider',
  'guideLoginProviderBody':
      'This login is usually changed by emailing the provider, not in account settings. Review the draft, then copy or send it from your connected mailbox.',
  'guideStep5Title': 'Update your password manager',
  'guideStep5Body':
      'When a password manager is connected, I’ve Moved writes the new email back to that login after you record the change on the site. If you are not connected, create an import-ready CSV from a full vault export (usernames rewritten, passwords kept — not stored in the app). The no-password checklist is a fallback only and must never be imported.',
  'guideLoginStep1Title': 'Open the site',
  'guideLoginStep1Body':
      'Use “Open change-email page” if shown, or sign in on the website yourself.',
  'guideLoginStep2Title': 'Switch to your new address',
  'guideLoginStep2Body':
      'In that site’s account or email settings, replace the old address with your new one. Confirm any messages they send — they often go to both inboxes. Use Verification mail below to look in the connected accounts.',
  'guideLoginStep3Title': 'Record the result here',
  'guideLoginStep3Body':
      'Pick what happened below (changed, both inboxes, needs support, or cannot change). That keeps your progress on this device.',
  'guideLoginStep4Title': 'Update the vault entry',
  'guideLoginStep4Body':
      'If a password manager is connected, I’ve Moved writes the new email back through that connection after you record the change. Otherwise create an import-ready CSV, or copy the new email and edit the login yourself. Never import the no-password checklist.',
  'youAreHere': 'You are here',
  'vaultUpdateTitle': 'Save the new email in your password manager',
  'vaultUpdateBody':
      'This writes the new address over the old username. Passwords stay in your password manager — I’ve Moved never stores them. Use one of the actions below, not all of them.',
  'vaultUpdateRecommended': 'Recommended',
  'vaultUpdateIfUnavailable': 'If a live update isn’t available',
  'vaultUpdatePasteYourself': 'Or paste it yourself',
  'vaultUpdateLastResortLabel': 'Last resort — not an import file',
  'vaultConnectTitle': 'Connect your password manager',
  'vaultConnectBody':
      'Set this up in Settings. Pick your keeper, install its CLI if needed, unlock / sign in, then Recheck. A live connection fills your login list and writes the new email back after each change. Passwords are never stored in I’ve Moved.',
  'vaultBringInFrom': 'Bring in logins from {keeper}',
  'vaultBringInFromBusy': 'Reading logins from {keeper}…',
  'vaultCsvFallback':
      'No live connection? Use a CSV export. Passwords are discarded.',
  'vaultKeeperLabel': 'Password manager',
  'vaultKeeperOnePassword': '1Password',
  'vaultKeeperBitwarden': 'Bitwarden',
  'vaultKeeperLastPass': 'LastPass',
  'vaultKeeperKeePassXc': 'KeePassXC',
  'vaultKeeperDashlane': 'Dashlane',
  'vaultKeeperApplePasswords': 'Apple Passwords',
  'vaultKeeperChrome': 'Chrome',
  'vaultKeeperEdge': 'Edge',
  'vaultKeeperFirefox': 'Firefox',
  'vaultKeeperNordPass': 'NordPass',
  'vaultKeeperProtonPass': 'Proton Pass',
  'vaultKeeperKeeper': 'Keeper',
  'vaultKeeperGenericCsv': 'Other (CSV export)',
  'vaultUpdateDirect': 'Write the new email in {keeper}',
  'vaultUpdateDirectBusy': 'Writing the new email in {keeper}…',
  'vaultUpdateDirectDone':
      'Updated {updated} {keeper} login(s). Skipped {skipped}.',
  'vaultUpdateIn1Password': 'Write the new email in 1Password',
  'vaultUpdateIn1PasswordBusy': 'Writing the new email in 1Password…',
  'vaultUpdateIn1PasswordDone':
      'Updated {updated} 1Password login(s). Skipped {skipped}.',
  'vaultOpCliMissing':
      'That password manager’s CLI is not installed (or not ready). Install and unlock it, then try again — or use the import-ready CSV path.',
  'vaultOpNotSignedIn':
      'The CLI is installed but not signed in / unlocked. Unlock the password manager (1Password desktop CLI, bw unlock / BW_SESSION, lpass login, np unlock, pass-cli auth, or keeper login). For KeePassXC set IM_KEEPASSXC_DB (and IM_KEEPASSXC_PASSWORD).',
  'vaultOpFailed':
      'Could not update the password manager. Check that the CLI is unlocked and try again.',
  'vaultNeedDatabase':
      'KeePassXC needs IM_KEEPASSXC_DB set to your .kdbx path (and IM_KEEPASSXC_PASSWORD, or use the import-ready CSV path).',
  'vaultImportReady': 'Make a CSV to import into your password manager',
  'vaultImportReadyTitle': 'Make a CSV to import into your password manager',
  'vaultImportReadyBody':
      'Next you’ll pick your password manager’s full CSV export (the one that includes passwords). I’ve Moved will rewrite only matching usernames to your new email, leave passwords alone, and ask where to save the result. Passwords are not kept in I’ve Moved. When you import, use merge/update. Do not delete your vault and replace it unless you have verified the new file still has your passwords.',
  'vaultImportReadyConfirm': 'Choose your password manager’s export',
  'vaultImportReadyCancel': 'Cancel',
  'vaultChecklistFallback':
      'Save a reminder list — no passwords, do not import',
  'vaultExportWarningTitle': 'Checklist only — do not import',
  'vaultExportWarningBody':
      'This reminder list has no passwords. Importing it, or deleting your vault to replace it with this file, would destroy saved passwords. Prefer “Make a CSV to import into your password manager” with your full export instead.',
  'vaultExportConfirm': 'I understand — export checklist only',
  'vaultExportCancel': 'Cancel',
  'copyNewEmail': 'Copy the new email',
  'copyOldToNew': 'Copy old and new together',
  'newEmailCopied': 'New email copied',
  'oldToNewCopied': 'Old and new copied',
  'exportVaultUpdates': 'Export checklist (do not import)',
  'vaultExportSaved':
      'Saved checklist. Do not import it into your password manager.',
  'vaultImportSaved':
      'Saved import-ready CSV ({updated} usernames updated). Import with merge/update — do not empty your vault first.',
  'vaultExportEmpty': 'Record a Changed (or Both inboxes) login first.',
  'vaultExportFailed': 'Could not save the file.',
  'vaultRewriteNoPasswordColumn':
      'That CSV has no password column. Export a full login export from your password manager (not the I’ve Moved checklist).',
  'vaultRewriteNoneMatched':
      'No rows matched your changed logins. Use the same vault export you imported earlier, with the old email still in the username column.',
  'vaultRewriteUnreadable': 'That file could not be read as a vault CSV.',
  'vaultUsernameUpdated':
      'This list now shows the new email. Create an import-ready vault CSV (or edit this login in your password manager).',
  'vaultCredentials': 'Login credentials…',
  'vaultCredentialsTitle': 'Login credentials',
  'vaultCredentialsBody':
      'I’ve Moved stores only a vault item id / reference — never the password. Open the login in your password manager, or briefly reveal it via CLI (shown here only; nothing is saved).',
  'vaultCredentialsOpen': 'Open in password manager',
  'vaultCredentialsReveal': 'Reveal via CLI (not saved)',
  'vaultCredentialsRevealBusy': 'Fetching from CLI…',
  'vaultCredentialsUsername': 'Username',
  'vaultCredentialsPassword': 'Password',
  'vaultCredentialsCopyUser': 'Copy username',
  'vaultCredentialsCopyPass': 'Copy password',
  'vaultCredentialsClose': 'Close',
  'vaultCredentialsOpenFailed':
      'Could not open the password manager. Unlock it and try again, or search for this site there yourself.',
  'vaultCredentialsRevealFailed':
      'Could not reveal this login. Unlock the CLI, or use “Open in password manager”.',
  'vaultCredentialsRevealMissing': 'No matching login found in the vault CLI.',
  'vaultCredentialsRef': 'Ref: {ref}',
  'vaultLinkInstallCli': 'Install CLI…',
  'vaultLinkUnlock': 'Open unlock / sign-in…',
  'vaultLinkRecheck': 'Check the connection again',
  'vaultLinkRecheckBusy': 'Checking the connection…',
  'vaultLinkReadyShort': 'ready',
  'vaultLinkMissingShort': 'install CLI',
  'vaultLinkUnlockShort': 'unlock',
  'vaultLinkCsvShort': 'CSV',
  'vaultLinkStatusReady': '{keeper} is connected{detail}.',
  'vaultLinkStatusMissing':
      '{keeper} CLI is not installed. Install it here, then Recheck.',
  'vaultLinkStatusUnlock':
      '{keeper} CLI is installed but not unlocked / signed in. Open unlock, finish sign-in, then Recheck.{detail}',
  'vaultLinkStatusCsv':
      '{keeper} has no write CLI — use the import-ready CSV path.',
  'vaultLinkInstallDone': 'CLI installed. Click Recheck connection.',
  'vaultLinkInstallOpenedHelp':
      'Opened install instructions. When the CLI is installed, click Recheck.',
  'vaultLinkInstallFailed': 'Could not install the CLI automatically.',
  'vaultLinkUnlockOpened':
      'Opened unlock / sign-in. When finished, click Recheck connection.',
  'vaultLinkDetailOpCli':
      ' Unlock 1Password, then Settings → Developer → Integrate with 1Password CLI, approve the prompt, and Recheck.',
  'vaultLinkDetailBwSession': ' Run: bw unlock --raw, then set BW_SESSION.',
  'vaultLinkDetailNeedDatabase':
      ' Set IM_KEEPASSXC_DB to your .kdbx path (and IM_KEEPASSXC_PASSWORD).',
  'vaultLinkDetailAccount': ' ({detail})',
  'oldAddress': 'Old address',
  'newAddress': 'New address',
  'startThisMove': 'Start this move',
  'bothNeedAt': 'Both addresses need an @ and a domain.',
  'newMustDiffer': 'The new address needs to be a different one.',
  'priceSentence':
      'Seeing the list is free. Guided changes for this address are {price}, open for 90 days.',
  'developmentNote':
      'Development build. Guided steps are open without a store purchase.',
  'loadError':
      'Saved moves could not be read. A copy was kept beside the file.',
  'startFresh': 'Start fresh',
  'removeMoveTitle': 'Remove this move?',
  'removeMoveBody':
      'The account list on this device is deleted. Nothing has been shared.',
  'keepIt': 'Keep it',
  'remove': 'Remove',
  'removeThisMove': 'Remove this move',
  'removeThisLogin': 'Remove this login',
  'removeLoginTitle': 'Remove this login?',
  'removeLoginBody':
      'This login is dropped from this move. It is not deleted from your password manager.',
  'removeThisPerson': 'Remove this person',
  'removePersonTitle': 'Remove this person?',
  'removePersonBody':
      'They will not appear on Tell people for this move. Nothing is sent.',
  'alreadyChanged': 'Already changed',
  'leavingDomain': 'Leaving {domain}',
  'openThrough': 'Open through {date}.',
  'runEndedOn': 'This run ended on {date}.',
  'recordedOf': '{recorded} of {total} recorded.',
  'progressNone': '{total} logins imported · none recorded yet',
  'progressPartial': '{recorded} of {total} done',
  'progressComplete': 'All {total} recorded',
  'runEndedNote':
      'Recorded outcomes stay in the list. Guiding another address is a new move.',
  'bringInLogins': 'Bring in your saved logins',
  'bringInLoginsBody':
      'This is step 2. Connect a supported password manager so I’ve Moved can fill the list from that vault. CSV is only when there is no live connection. The site and username are kept; the password is discarded. Direct connections: 1Password, Bitwarden, LastPass, KeePassXC, NordPass, Proton Pass, Keeper. CSV: Dashlane, Apple Passwords, Chrome, Edge, Firefox, and similar.',
  'addAnotherExport': 'Add another export',
  'importTheseLogins': 'Import these logins',
  'reading': 'Reading',
  'csvHint': 'title,url,username,password',
  'signedInWithAddress': 'Signed in with this address',
  'otherSavedLogins': 'Other saved logins',
  'whatNextTitle': 'What to do next',
  'whatNextBody':
      'Step 4: first email the providers who cannot change a login in settings. Then open each remaining site, change the email there, and record what happened. Work Essential first when you can.',
  'whatNextProviderBody':
      'These logins typically need a message to the provider, not a settings page. Draft or send those requests first — then change the rest on the websites.',
  'continueWithAccount': 'Continue with {name}',
  'continueWithSites': 'Continue with website changes',
  'tapRowToOpen':
      'Each row opens that login’s walkthrough and outcome choices.',
  'allCaughtUp': 'Every login in this list has an outcome recorded.',
  'priorityExplainer':
      'Most saved logins do not need a move. Optional step 3: rank by recent mail (Mailbox or Outlook Desktop). Tabs then put likely keepers first.',
  'rankWithMailbox': 'Rank by recent mail',
  'rankingFromMailbox': 'Reading recent mail…',
  'connectMailboxToRank': 'Connect a mailbox to rank by recent mail',
  'rankedBoosted':
      '{boosted} of {total} logins matched recent mail. Tabs update from that sample.',
  'rankNeedLogins':
      'Mail was read, but no saved logins were imported yet. Bring in the vault, then ranking uses that same mail pass.',
  'rankAgainAfterLogins':
      'These logins are not ranked from mail yet. Read mail again in Setup.',
  'rankFailed': 'Could not read recent mail for ranking. Try Mailbox again.',
  'bandEssential': 'Essential',
  'bandImportant': 'Important',
  'bandJudgment': 'Judgment',
  'bandOptional': 'Optional',
  'bandDisregard': 'Disregard',
  'bandEssentialBody':
      'Strong recent mail, or very recent vault use on the old address. Do these first.',
  'bandImportantBody':
      'Some recent mail or recent vault use. Worth migrating soon.',
  'bandJudgmentBody':
      'Signed in with the old address, but no clear recent signal yet. Decide case by case.',
  'bandOptionalBody':
      'Stale on the old address, or only weakly related. Fine to defer.',
  'bandDisregardBody':
      'Other vault logins, or long-abandoned on the old address. Safe to skip for this move.',
  'bandEmpty': 'Nothing in this tab yet.',
  'mailHitLabel': 'In recent mail',
  'lastUsedLabel': 'Last used {date}',
  'noneMatchOld':
      'None of the usernames are the old address. The other logins are listed below.',
  'ended': 'Ended',
  'noLoginsYet': 'No logins yet',
  'recordedProgress': '{recorded} of {total} recorded',
  'railProgressNone': '{total} ready',
  'railProgressPartial': '{recorded}/{total} done',
  'railProgressComplete': 'All done',
  'allAccounts': 'All accounts',
  'whatHappened': 'What happened?',
  'theWayThrough': 'Help the next person',
  'theWayThroughBody':
      'Optional. If you remember the page and the buttons you clicked, add them so the next person sees those steps. Your email is not included.',
  'addAStep': 'Add a step',
  'addStepHint': 'A button or heading on the page',
  'addStep': 'Add step',
  'pagePath': 'Page path',
  'pagePathHint': '/account or the full page URL',
  'pathNeedsSlash': 'The path needs to start with /.',
  'pathNoQuery': 'Use only the path, with no query or address.',
  'pathOffSite': 'It can only be the page on this site.',
  'playbookIntro':
      'When you record the result, this site is saved so other copies of I\'ve Moved can show how the change was done. Your email is not included.',
  'sharedPlaybook': 'Shared playbook',
  'wholeNote': 'This is the whole note. Nothing else is included.',
  'host': 'Host',
  'path': 'Path',
  'steps': 'Steps',
  'result': 'Result',
  'none': 'None',
  'noteHasAddress':
      'This note contains an email address. Remove it before saving.',
  'fixPathBeforeSave':
      'Fix the path before saving. It can only be the page on this site.',
  'runClosedPlaybook': 'This run can no longer add to the playbook.',
  'savedOnComputer': 'Saved on this device.',
  'saveForPlaybook': 'Save for the shared playbook',
  'updateSavedNote': 'Update the saved note',
  'sharingNotConnected':
      "Sharing with other copies of I've Moved is not connected yet, so this stays on this device.",
  'guidedChanges': 'Guided changes',
  'guidedChangesBody':
      'Working through the accounts on {domain} is one purchase for this address.',
  'guidedOpenThrough':
      'The list stays available. Guided steps stay open through {date}.',
  'storePurchaseLater': 'The store purchase will be added before release.',
  'outcomeUnset': 'Not started',
  'outcomeChanged': 'Changed',
  'outcomeBothInboxes': 'Both inboxes',
  'outcomeSupport': 'Needs support',
  'outcomeImpossible': 'Cannot change',
  'outcomeChangedTitle': 'Changed',
  'outcomeBothInboxesTitle': 'Both inboxes must confirm',
  'outcomeSupportTitle': 'Needs support',
  'outcomeImpossibleTitle': 'Cannot change',
  'outcomeChangedDetail': 'The new address is the login now.',
  'outcomeBothInboxesDetail':
      'The provider writes to the old address and the new one.',
  'outcomeSupportDetail': 'Only the provider can make this change.',
  'outcomeImpossibleDetail': 'This provider does not allow a new address.',
  'csvEmpty': 'That file had no website logins.',
  'csvUnreadable': 'That file could not be read as a CSV of saved logins.',
  'csvNoWebsiteColumn':
      'That CSV has no website column. Export logins as CSV from your password manager or browser (for Dashlane, use credentials.csv from the ZIP).',
  'loginsAdded': '{added} logins added.',
  'loginsAddedWithSkipped':
      '{added} logins added. {skipped} rows had no website and were left out.',
  'settings': 'Settings',
  'aiSettings': 'AI assistant',
  'aiProvider': 'Provider',
  'apiKey': 'API key',
  'forgetKey': 'Forget key',
  'baseUrlOptional': 'Base URL (optional)',
  'modelOptional': 'Model (optional)',
  'aiModel': 'Model',
  'aiFindModels': 'Find models',
  'aiFindingModels': 'Asking {provider} which models this connection can use…',
  'aiModelsFound': '{provider} offers these models. Choose one.',
  'aiPickModel':
      'Choose a model from this connection. I’ve Moved does not pick one for you.',
  'aiNeedModel': 'Choose a model first.',
  'aiNoModels': 'This connection returned no models.',
  'aiSearchModels': 'Search models',
  'aiModelSelected': 'Using {model}',
  'saveAiSettings': 'Save',
  'aiTestConnection': 'Test connection',
  'aiTesting': 'Testing the connection…',
  'aiTestOk':
      'Connection works. I’ve Moved can suggest login steps and research how a site changes its login email.',
  'aiTestNeedKey': 'Paste an API key first.',
  'aiTestFailed': 'Could not use this connection. {detail}',
  'aiKeyKeptNote':
      'Your key stays on this device. Ordinary API keys are often kept by the provider for abuse monitoring, commonly about 30 days, unless that customer has zero-retention.',
  'noAiKeyEnrollTitle': 'Don’t have a key yet?',
  'noAiKeyEnrollBody':
      'An API key is a password from CometAPI. I’ve Moved keeps it on this device and uses it only to suggest the next step. You do not need an OpenAI account.\n\nTheir public site is a developer catalogue. Skip the banners and model lists. On the signup page:\n1. Create an account with Google, GitHub, or email. No card needed to start.\n2. Open API Keys (it may say Tokens). Create a key and copy it.\n3. Paste it above and Save.',
  'noAiKeyEnrollOpen': 'Open CometAPI signup',
  'aggregatorAffiliateNote':
      'You pay {provider}, not I’ve Moved. Signing up through this link may earn Spencer Fields Software a commission. {provider} can show us the email on that billed account, amounts paid to them, and whether the referral is active. I’ve Moved never receives your API key.',
  'suggestWithAi': 'Suggest steps',
  'approveSuggestion': 'Use this suggestion',
  'discardSuggestion': 'Discard',
  'suggestionPending': 'Suggestion ready. Nothing is saved until you approve.',
  'aiNotConfigured':
      'Add an API key and choose a model in Settings to get suggestions.',
  'backToApp': 'Back',
  'connectMailbox': 'Connect a mailbox',
  'connectMailboxBody':
      'Connect both the address you are leaving and the new one. Ranking and Tell people read mail once from those inboxes. Login changes often send a verification email to each address — I’ve Moved can look in both. Prefer Outlook Desktop import when work/school Microsoft blocks OAuth. Mail stays on this device.',
  'multipleMailboxesNote':
      'Link the old inbox and the new one. You can add more than one mailbox on the same provider if needed.',
  'addAnotherMailbox': 'Add another',
  'microsoftMailbox': 'Microsoft (Outlook / Microsoft 365)',
  'googleMailbox': 'Google (Gmail)',
  'oauthNotConfigured':
      'OAuth app registration is not connected yet. Paste CSV still works.',
  'connect': 'Connect',
  'disconnect': 'Disconnect',
  'icloudYahooNote':
      "When a provider has no OAuth mail API, I've Moved uses IMAP with an app-specific password. The password stays on this device.",
  'icloudMailbox': 'iCloud Mail',
  'yahooMailbox': 'Yahoo Mail',
  'aolMailbox': 'AOL Mail',
  'zohoMailbox': 'Zoho Mail',
  'fastmailMailbox': 'Fastmail',
  'gmxMailbox': 'GMX / Mail.com',
  'otherMailbox': 'Other IMAP',
  'appPassword': 'App-specific password',
  'imapHost': 'IMAP server',
  'imapAppPasswordHelp':
      'Create an app-specific password in the account settings, then connect here. I’ve Moved uses that password only on this device, over TLS, to read recent mail and to send a notice you approve. Auto-reply and forwarding stay on the provider’s site.',
  'oauthPreferredNote':
      'Sign in with Microsoft or Google when you can. That uses OAuth and never asks for a mailbox password.',
  'enterpriseOauthNote':
      'Work and school accounts (including many .edu addresses) often need IT approval before Microsoft will let a desktop app read mail. If you see “Approval required,” request it — or skip mailbox sign-in and paste a CSV of senders instead. IMAP usually will not work on those tenants once two-step login is on.',
  'adminConsentTitle': 'Work/school mailbox blocked',
  'adminConsentBody':
      'Many employers and universities block unverified apps from reading mail until IT approves them. On the Microsoft “Approval required” page, paste the justification below and request approval, then Connect again after IT says yes. On Windows, Import from Outlook Desktop can inventory senders and send approved notices if classic Outlook already has that mailbox. IMAP usually fails on those accounts once two-step login is on. Or go back and paste a CSV.',
  'adminConsentJustification':
      'I’ve Moved Desktop inventories recent senders on my old mailbox so I can update account emails after I leave. It runs locally on my device. Scopes: read basic mail, optional auto-reply / send. Please approve for my account.',
  'copyJustification': 'Copy justification for IT',
  'justificationCopied': 'Copied — paste it into the Microsoft approval form.',
  'useCsvInstead': 'Back — I’ll use CSV instead',
  'importFromOutlookDesktop': 'Import from Outlook Desktop',
  'outlookDesktopConnected': 'Connected via Outlook Desktop: {email}',
  'searchLogins': 'Search logins',
  'searchPeople': 'Search people',
  'searchProviders': 'Search providers',
  'searchNoMatches': 'No matches.',
  'clearSearch': 'Clear search',
  'progressWorking': 'Working…',
  'progressCount': '{done} of {total}',
  'progressMailboxCount': 'Mailbox {index} of {total}',
  'progressReadingMail': 'Reading {mailbox}…',
  'progressReadingHeaders': 'Reading forwarded-mail headers in {mailbox}…',
  'progressReadingOutlook': 'Reading Outlook Desktop {mailbox}…',
  'progressPlaybook': 'Looking up how logins are changed…',
  'progressResearch': 'Researching how {host} changes a login…',
  'progressSending': 'Sending {done} of {total}…',
  'progressVaultPull': 'Bringing in saved logins…',
  'progressVaultUpdate': 'Updating the password manager…',
  'progressConnecting': 'Connecting the mailbox…',
  'progressVerification': 'Looking in connected inboxes…',
  'progressImport': 'Importing logins…',
  'progressNotify': 'Preparing the notice…',
  'progressVaultSetup': 'Checking the password manager…',
  'progressMailboxAction': 'Updating mailbox settings…',
  'progressSuggesting': 'Asking the AI assistant for steps…',
  'lastCompletedAt': 'Last completed {when}',
  'outlookDesktopHelp':
      'This is classic Outlook already signed in on this PC (not a Microsoft sign-in in the app). It reads recent Inbox senders from that profile and can send an approved notice. Use it when work/school OAuth needs IT approval. Requires classic Outlook, not the Store-only new Outlook. Mail stays on this device.',
  'outlookDesktopNotWindows':
      'Outlook Desktop import is available on Windows only.',
  'outlookDesktopMissing':
      'Classic Outlook Desktop was not found. Install Microsoft 365 Outlook (classic) or use CSV.',
  'outlookDesktopNoInbox':
      'Outlook is open but no Inbox was found for this address.',
  'outlookDesktopFailed':
      'Could not use Outlook Desktop. Close any Outlook dialogs and try again.',
  'rankWithOutlookDesktop': 'Rank from Outlook Desktop',
  'signInWithOauth': 'Sign in with OAuth',
  'imapProvidersTitle': 'Other providers (IMAP)',
  'openAppPasswordHelp': 'How to create an app password',
  'suggestedProvider': 'Suggested for this address: {provider}.',
  'mailbox': 'Mailbox',
  'mailboxErrorImapAuth':
      'IMAP sign-in failed. Check the address and app-specific password.',
  'mailboxErrorImapCredentials':
      'Enter the email address and app-specific password.',
  'mailboxErrorImapFailed': 'Could not reach the mail server.',
  'mailboxErrorImapHost': 'Enter the IMAP server hostname.',
  'mailboxErrorAdminConsent':
      'Your school or work IT must approve I’ve Moved before Microsoft will connect this mailbox.',
  'chooseCsvFile': 'Choose a CSV file',
  'dropCsvHint': 'Or drop a CSV file here.',
  'buyGuided': 'Buy guided changes',
  'purchaseNotConnected':
      'The store purchase is not connected yet. Development builds can open guided steps without a charge.',
  'purchaseViaStore': 'Payment goes through the store account on this device.',
  'purchaseFailed': 'Purchase did not complete.',
  'openChangePage': 'Open change-email page',
  'draftNotice': 'Draft a notice',
  'draftNoticeTitle': 'Change-of-address notice',
  'draftNoticeBody':
      'A draft for one recipient. Copy it into your mail app, or send only after you approve. I’ve Moved never sends without that yes.',
  'draftNoticeTo': 'To',
  'draftNoticeSubject': "I've moved — please use my new email",
  'draftNoticeTemplate':
      'Hello,\n\nI am moving from {old} to {new}.\nPlease use the new address from now on.\n\nThank you,',
  'draftNoticeCopy': 'Copy draft',
  'draftMailSubjectLabel': 'Subject',
  'draftMailCopySelected': 'Copy this draft',
  'draftMailCopyAll': 'Copy all drafts',
  'draftMailCount': '{count} drafts',
  'draftMailSendSelected': 'Send this draft',
  'draftMailSendAll': 'Send all drafts',
  'draftMailReplyTo': 'Reply-To',
  'draftMailChangeFrom': 'Change sending address',
  'draftWordingTitle': 'How should these emails be written?',
  'draftWordingBody':
      'Edit the subject and message. Each draft fills in {host}, {old}, {new}, and {username} for that login.',
  'draftWordingMessage': 'Message',
  'draftWordingContinue': 'Continue',
  'draftNoticeCopied': 'Draft copied',
  'draftNoticeSend': 'Send this notice',
  'draftNoticeSendConfirmTitle': 'Send this notice?',
  'draftNoticeSendConfirmBody':
      'This sends one email from your connected mailbox, or classic Outlook Desktop on this PC, to this recipient. Nothing else is mailed.',
  'draftNoticeSendConfirm': 'Send',
  'draftNoticeCancel': 'Cancel',
  'draftNoticeNeedMailbox':
      'Connect the old mailbox first if you want I’ve Moved to send this for you. You can still copy the draft.',
  'draftNoticeSent': 'Notice sent.',
  'draftNoticeSendFailed': 'Could not send the notice.',
  'providerAskTitle': 'Ask providers',
  'providerAskBody':
      'Some sites will not let you change the login email yourself. I’ve Moved uses the shared playbook, a known-host list, and optional research to find those, then drafts a request to each provider. This is the Logins work — not Tell people.',
  'providerAskFind': 'Find which logins need a provider email',
  'providerAskFinding': 'Looking up how each login is changed…',
  'providerAskFound':
      '{count} logins typically need a provider email, not a settings page.',
  'providerAskChecked': '{checked} of {total} checked',
  'providerAskNone':
      'None of the ranked logins look like they need a provider email. Change the rest on each website.',
  'providerAskDraft': 'Draft selected',
  'providerAskSend': 'Send selected',
  'providerAskSending': 'Sending provider requests…',
  'providerAskNeedMailbox':
      'Connect a mailbox in Setup if you want I’ve Moved to send these. You can still copy the drafts.',
  'providerAskNeedAi':
      'Add an AI key in Settings to research hosts that are not already in the playbook or known-host list.',
  'providerAskBadge': 'Ask provider',
  'providerAskAll': 'Select all pending',
  'providerAskDeselectAll': 'Deselect all',
  'providerAskNoneSelected': 'Select at least one login.',
  'providerAskDraftTitle': 'Provider requests',
  'providerAskSendTitle': 'Send these provider requests?',
  'providerAskSendBody':
      'This sends one separate email per selected login, from your connected mailbox, to that provider. Nothing is BCC’d. Uncheck any you do not want in the list first.',
  'providerAskSendConfirm': 'Send these requests',
  'providerAskSent': 'Provider request sent.',
  'providerAskSentCount': '{sent} of {total} provider requests sent.',
  'providerAskSendFailed': 'Could not send a provider request.',
  'providerAskSubject': 'Request to update the login email for {host}',
  'providerAskTemplate':
      'Hello,\n\nPlease update the login email on my {host} account from {old} to {new}.\nThe current username is {username}.\n\nI can verify both addresses. Please let me know if you need anything else to complete this change.\n\nThank you,',
  'providerAskToHint': 'Provider email',
  'channelEmailLabel': 'Change by emailing the provider',
  'channelWebLabel': 'Change on the website',
  'peopleWorkTitle': 'Logins',
  'peopleSurfaceTitle': 'Tell people',
  'peopleSurfaceBody':
      'People who would update an address book after a change-of-address email — not mailing lists, shops, or no-reply senders. Filled once in Setup from the same mail pass that ranks logins. Each notice sends only after you approve that person.',
  'peopleFind': 'Find people from recent mail',
  'peopleFromOutlook': 'Find people from Outlook Desktop',
  'peopleFinding': 'Reading recent mail for people…',
  'peopleFound': '{count} people from recent mail.',
  'peopleNone':
      'No people to notify in this mail sample. Mailing lists, shops, and no-reply senders are omitted. Website logins stay on the Logins side. To try a fresh sample, read mail again in Setup.',
  'peopleNeedMailbox':
      'Connect a mailbox in Setup to send notices. You can still review this list.',
  'peopleHigh': 'High',
  'peopleNotify': 'Notify',
  'peopleNotified': 'Notified',
  'peopleCannotSend':
      'I’ve Moved can send this from a connected mailbox or classic Outlook Desktop on this PC.',
  'peoplePreviewTo': '{name}  ·  {email}',
  'peopleSendFrom': 'Sends from {email}.',
  'peopleSendReplyTo': 'Replies go to {email}.',
  'peopleSourceFrom': 'Read from {email}.',
  'peopleSourceFromMany': 'Read from {emails}.',
  'peoplePreparingSend': 'Preparing to send…',
  'forwardedMailHint':
      'If the old inbox already forwards to the new one, connect that new mailbox too. I’ve Moved reads message headers on this device to find mail originally sent to the old address, then uses those senders for ranking and Tell people.',
  'alreadyForwardsTitle': 'Already forwarding?',
  'alreadyForwardsBody':
      'Does the old inbox already forward incoming mail to the new address?',
  'alreadyForwardsYes': 'Yes, it already forwards',
  'alreadyForwardsNo': 'No, not yet',
  'alreadyForwardsChosenYes':
      'You already said mail forwards to the new address.',
  'alreadyForwardsChosenNo': 'You already said mail does not forward yet.',
  'alreadyForwardsChange': 'Change',
  'mailboxAliasTitle': 'Is this an alias?',
  'mailboxAliasBody':
      '{connected} is connected, but it is not the leaving or arriving address you typed. Is it an alias of one of those?',
  'mailboxAliasHintSameDomain': '{connected} is on the same domain as {email}.',
  'mailboxAliasLeaving': 'Alias of the old address  {email}',
  'mailboxAliasArriving': 'Alias of the new address  {email}',
  'mailboxAliasNeither': 'Neither — a different mailbox',
  'mailboxAliasChosenLeaving': '{connected} is an alias of the old address.',
  'mailboxAliasChosenArriving': '{connected} is an alias of the new address.',
  'mailboxAliasChosenNeither':
      '{connected} is a different mailbox, not an alias.',
  'mailboxAliasNeedAnswer':
      'Say whether the connected mailbox is an alias of the old or new address, then read mail.',
  'alreadyForwardsNeedAnswer':
      'Choose whether mail already forwards to the new address.',
  'forwardedMailWorking':
      'Because forwarding is already on, Read mail looks at message headers in the new mailbox on this device. It finds mail originally sent to the old address that was then forwarded here, and uses those senders to fill Logins ranking and Tell people — once. Those tabs do not read the mailbox again.',
  'forwardedMailOff':
      'Read mail uses recent From: senders in the connected mailbox, once, to fill Logins ranking and Tell people. Header scanning of forwarded mail stays off.',
  'peopleFindForwarded': 'Find people from forwarded headers',
  'peopleFromOutlookForwarded': 'Find people from forwarded Outlook headers',
  'peopleFindingForwarded': 'Reading forwarded-mail headers for people…',
  'rankWithMailboxForwarded': 'Rank logins from forwarded headers',
  'rankWithOutlookForwarded': 'Rank logins from forwarded Outlook headers',
  'rankingFromForwarded': 'Reading forwarded-mail headers…',
  'pickSendAccountTitle': 'Which address should send?',
  'pickSendAccountBody':
      'More than one mailbox could send this notice. Pick the address it should come from.',
  'pickInboxAccountTitle': 'Which Outlook inbox?',
  'pickInboxAccountBody':
      'Classic Outlook has more than one account on this PC. Pick the inbox I’ve Moved should read.',
  'outlookDesktopNoAccount':
      'That Outlook account was not found in classic Outlook on this PC.',
  'forwardMailTitle': 'Forward new mail (Microsoft)',
  'forwardMailBody':
      'With your consent, I’ve Moved can create a Microsoft inbox rule that forwards new mail to your new address. IT often blocks forwarding outside the organisation. Gmail cannot create forwarding through this app — use Gmail settings. This is optional catch-up, not a substitute for telling people.',
  'forwardMailEnable': 'Forward new mail to the new address',
  'forwardMailConfirmTitle': 'Create a forward rule?',
  'forwardMailConfirm':
      'Create a Microsoft inbox rule on {email} that forwards new mail to {new}? Your organisation may refuse this.',
  'forwardMailDone': 'Forward rule created.',
  'forwardMailFailed':
      'Could not create a forward rule. Your organisation may block external forwarding.',
  'mailboxErrorImapNoSend':
      'Could not send from this mailbox. Connect Microsoft, Google, or an IMAP mailbox with an app password, or use classic Outlook Desktop.',
  'mailboxErrorGmailForward':
      'Gmail cannot create a forward rule through I’ve Moved. Set forwarding in Gmail settings.',
  'mailboxErrorSmtpFailed':
      'Could not send over SMTP. Check the app-specific password, or try again later.',
  'mailboxErrorSmtpInsecure':
      'The mail server did not offer TLS, so I’ve Moved did not send.',
  'mailboxErrorSmtpHost':
      'Could not determine a safe SMTP server for this mailbox.',
  'mailboxErrorSmtpAuth':
      'SMTP sign-in failed. Check the address and app-specific password.',
  'setAutoReply': 'Set auto-reply (needs consent)',
  'autoReplyTitle': 'Mailbox auto-reply',
  'autoReplyBody':
      'With your consent, I’ve Moved can ask the connected mailbox to set an auto-reply that points people at your new address. Microsoft Graph can do this when IT allows it. Gmail consumer accounts cannot create auto-forward via OAuth — that stays in Gmail settings. Nothing is changed until you approve.',
  'autoReplyEnable': 'Enable auto-reply',
  'autoReplyDisable': 'Turn off auto-reply',
  'autoReplyConfirmTitle': 'Change auto-reply?',
  'autoReplyConfirmEnable':
      'Enable an auto-reply on {email} that mentions {new}?',
  'autoReplyConfirmDisable': 'Turn off the auto-reply on {email}?',
  'autoReplyConfirm': 'Approve',
  'autoReplyCancel': 'Cancel',
  'autoReplyDone': 'Auto-reply updated.',
  'autoReplyFailed':
      'Could not change auto-reply. Your provider or IT may block it.',
  'autoReplyNeedMailbox': 'Connect a mailbox that supports auto-reply first.',
  'mailboxActionsTitle': 'After you connect',
  'playbookSyncOk': "Shared with other copies of I've Moved.",
  'playbookSyncLocal':
      "Sharing with other copies of I've Moved is not connected yet, so this stays on this device.",
  'mailboxErrorNotConfigured': 'Mailbox OAuth is not configured yet.',
  'mailboxErrorTimeout':
      'Sign-in timed out. Keep I\'ve Moved open, then try Connect again.',
  'mailboxErrorDenied': 'Sign-in was cancelled.',
  'mailboxErrorGeneric': 'Mailbox connection failed.',
  'rateAppTitle': 'Reviews',
  'rateApp': "Rate I've Moved",
  'rateAppBody':
      "Opens the store page for this app. The store collects the review. I've Moved does not ask for stars and does not require a review.",
};

Map<String, String> lookupTranslations(Locale locale) {
  final key = _tableKey(normalizeLocale(locale));
  return _tables[key] ?? _tables[locale.languageCode] ?? englishStrings;
}

String _tableKey(Locale locale) {
  if (locale.languageCode == 'zh') {
    return locale.scriptCode == 'Hant' ? 'zh_Hant' : 'zh_Hans';
  }
  return locale.languageCode;
}

final _tables = <String, Map<String, String>>{
  'en': englishStrings,
  for (final entry in localePacks.entries) entry.key: entry.value,
};
