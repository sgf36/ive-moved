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
  'howThisLoginWorks': 'How to finish this login',
  'guideStep1Title': 'Name the move',
  'guideStep1Body':
      'Tell I’ve Moved which address you are leaving and which address should replace it. That pair is this move.',
  'guideStep2Title': 'Bring in your saved logins',
  'guideStep2Body':
      'Connect a supported password manager in Settings (or here). When it is unlocked, I’ve Moved fills the login list from that connection — no CSV. A CSV export is only for keepers without a live connection. Passwords are discarded; only sites and usernames are kept.',
  'guideStep3Title': 'Optionally rank by recent mail',
  'guideStep3Body':
      'Connect the old mailbox (or import from Outlook Desktop on Windows) so tabs can put logins you still hear from near the top. You can skip this and work the list as-is.',
  'guideStep4Title': 'Change each important login',
  'guideStep4Body':
      'Start with Essential. Open a row, change the email on that website to your new address, then come back and record what happened. Repeat until the list feels done.',
  'guideStep5Title': 'Update your password manager',
  'guideStep5Body':
      'When a password manager is connected, I’ve Moved writes the new email back to that login after you record the change on the site. If you are not connected, create an import-ready CSV from a full vault export (usernames rewritten, passwords kept — not stored in the app). The no-password checklist is a fallback only and must never be imported.',
  'guideLoginStep1Title': 'Open the site',
  'guideLoginStep1Body':
      'Use “Open change-email page” if shown, or sign in on the website yourself.',
  'guideLoginStep2Title': 'Switch to your new address',
  'guideLoginStep2Body':
      'In that site’s account or email settings, replace the old address with your new one. Confirm any messages they send.',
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
  'vaultExportSaved': 'Saved checklist. Do not import it into your password manager.',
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
  'vaultCredentialsRevealMissing':
      'No matching login found in the vault CLI.',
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
      'Step 4: open a login, change the email on that website to your new address, then come back and record what happened. Work Essential first when you can.',
  'continueWithAccount': 'Continue with {name}',
  'tapRowToOpen': 'Each row opens that login’s walkthrough and outcome choices.',
  'allCaughtUp': 'Every login in this list has an outcome recorded.',
  'priorityExplainer':
      'Most saved logins do not need a move. Optional step 3: rank by recent mail (Mailbox or Outlook Desktop). Tabs then put likely keepers first.',
  'rankWithMailbox': 'Rank by recent mail',
  'rankingFromMailbox': 'Reading recent mail…',
  'connectMailboxToRank': 'Connect a mailbox to rank by recent mail',
  'rankedBoosted':
      '{boosted} of {total} logins matched recent mail. Tabs update from that sample.',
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
  'pathNeedsSlash': 'The path needs to start with /.',
  'pathNoQuery': 'Use only the path, with no query or address.',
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
  'storePurchaseLater':
      'The store purchase will be added before release.',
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
  'outcomeImpossibleDetail':
      'This provider does not allow a new address.',
  'csvEmpty': 'That file had no website logins.',
  'csvUnreadable':
      'That file could not be read as a CSV of saved logins.',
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
  'saveAiSettings': 'Save',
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
  'aiNotConfigured': 'Add an API key in Settings to get suggestions.',
  'backToApp': 'Back',
  'connectMailbox': 'Connect a mailbox',
  'connectMailboxBody':
      'This is optional step 3. Connect the address you are leaving so I’ve Moved can inventory recent senders and, with your consent, set an auto-reply. Prefer Outlook Desktop import when work/school Microsoft blocks OAuth. Mail stays on this device.',
  'multipleMailboxesNote':
      'You can link more than one inbox — including several on the same provider or domain.',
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
      'Create an app-specific password in the account settings, then connect here. Inventory only — sending and auto-reply stay on the provider’s own site.',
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
  'outlookDesktopHelp':
      'Reads recent Inbox senders from classic Outlook already signed in on this PC, and can send an approved notice from that profile. Works when work/school OAuth needs IT approval. Requires classic Outlook (not the Store-only new Outlook). Mail stays on this device.',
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
  'purchaseViaStore':
      'Payment goes through the store account on this device.',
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
  'draftNoticeCopied': 'Draft copied',
  'draftNoticeSend': 'Send this notice',
  'draftNoticeSendConfirmTitle': 'Send this notice?',
  'draftNoticeSendConfirmBody':
      'This sends one email from Microsoft, Google, or classic Outlook Desktop on this PC to this recipient. Nothing else is mailed.',
  'draftNoticeSendConfirm': 'Send',
  'draftNoticeCancel': 'Cancel',
  'draftNoticeNeedMailbox':
      'Connect the old mailbox first if you want I’ve Moved to send this for you. You can still copy the draft.',
  'draftNoticeSent': 'Notice sent.',
  'draftNoticeSendFailed': 'Could not send the notice.',
  'peopleWorkTitle': 'Logins',
  'peopleSurfaceTitle': 'Tell people',
  'peopleSurfaceBody':
      'People who wrote to this address — not website logins. Ranked by how often and how recently they emailed. Each notice sends only after you approve that person.',
  'peopleFind': 'Find people from recent mail',
  'peopleFromOutlook': 'Find people from Outlook Desktop',
  'peopleFinding': 'Reading recent mail for people…',
  'peopleFound': '{count} people from recent mail.',
  'peopleNone':
      'No people to notify in this mail sample. Automated senders and website logins are left on the logins side.',
  'peopleNeedMailbox':
      'Connect Microsoft or Google mail, or use classic Outlook Desktop on this PC, to find people and send notices.',
  'peopleHigh': 'High',
  'peopleNotify': 'Notify',
  'peopleNotified': 'Notified',
  'peopleCannotSend':
      'I’ve Moved can send this from Microsoft, Google, or classic Outlook Desktop on this PC. IMAP cannot send.',
  'peoplePreviewTo': '{name}  ·  {email}',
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
