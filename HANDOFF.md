# I've Moved — handoff for a new agent

Written 17 Dec 2026. This chat is finished with the product. Continue in a new agent whose workspace is this folder: `C:\Users\SpencerFields\ive-moved`.

Do not reopen the product decisions below. Do not launch the window until `flutter analyze` is clean and `flutter test` is green.

## What it is

A Windows and Mac desktop app, Mac App Store and Microsoft Partner Center, that coaches someone through changing logins off an old email and pointing senders at a new one. It is a guided one-time migration, not an unattended login changer.

Name: **I've Moved**. Package `ive_moved`. Bundle ID and SKU `com.ivemoved.app`. Apple Team ID `7WA4F8P743` (not `7WA4FB743` — that was a typo). Version `1.0.0+1`. `publish_to: none`. Flutter 3.44.8 / Dart 3.12.2 at `C:\src\flutter`. Org `com.ivemoved`. Platforms `windows` and `macos`.

The name is reserved on both stores. PRODUCT_NAME on macOS stays `IveMoved` (no apostrophe in the xcconfig). Display name and window title are `I've Moved`. The Windows exe stays `ive_moved.exe`.

## Settled product

- Free: connect a mailbox, local inventory, see the scale.
- Paid: one run is one old address. Guided steps, drafts, and a consent-by-consent agent. The run stays open 90 days (last day inclusive; 17 Dec 2026 ends 17 Mar 2027). Copy is “Open through {date}”. Resumable across reinstall via the store account. A second address is another purchase. The record kept is the store transaction, a mailbox hash, and the expiry. Mail stays on the device.
- Price is one amount from the user’s store currency. Nominal tier 49.99, formatted with `NumberFormat.simpleCurrency`. Do not hardcode both £ and $. UI language and currency are independent. Until StoreKit / Microsoft Store `displayPrice` exists, use the regional currency (`Platform.localeName`, or Windows `HKCU\Control Panel\International\LocaleName`). Product id later: `com.ivemoved.app.run`. The purchase UI must say the store purchase connects at release, and show one currency.
- Debug builds open guided steps without a purchase (`!kReleaseMode`). Release shows the purchase page. Dev note, quiet: “Development build. Guided steps are open without a store purchase.”
- Inventory from Bitwarden / 1Password CSV, and a generic url + username. Passwords, TOTP, and notes are discarded immediately and never stored or echoed in errors. Paste CSV is the importer. File pick and drag-drop wait until Windows Developer Mode is on.
- Outcomes: changed, both inboxes must confirm, needs support, cannot change. Wire names in JSON stay English. UI labels are localized.
- Shared playbook across all users, not local-only. After the user approves a card, a finished provider contributes host, path, step labels, result, and when. No name, email, account number, typed form values, or query strings. “Confirmation arrived” is reduced on device to yes/no. A path becomes the default only after several separate runs agree. Personal and business stay separate. Records age. A new host cannot become guidance unless it is already the provider’s own domain in that user’s inventory. The playbook proposes; every step still waits for approval. Declining the card keeps the result local. A card is blocked if the path or steps contain `@`. Local outbox until a sharing backend exists: “Sharing with other copies of I've Moved is not connected yet.”
- AI is bring-your-own-key. The user is billed by the provider. The developer does not retain mail. The app supervises the agent. Every action needs explicit consent. Browser control is one approved step at a time, in a browser the app owns. The agent stops at login, passkey, CAPTCHA, and payment. Consent does not override 2FA, bot detection, or an admin ban on forwarding. The in-app agent is the product. MCP is a power-user extra and a Mac App Store sandbox problem; do not make MCP the store product.
- Support as many AI providers as a small set of wires allows: OpenAI-compatible (OpenAI, xAI, Groq, Mistral, DeepSeek, OpenRouter, Together, Fireworks, Perplexity, Azure, and a custom base URL) plus native Anthropic and Gemini. Injectable transport so tests assert the request without a network. Default model per provider. Settings: provider, obscured key, forget key, optional base URL and model. The key never goes in `moves.json`, the playbook, or logs. The prompt must not include the user’s email addresses. A suggestion is not saved until the user approves it. Closed tools: read inventory, open one known change-email page, set auto-reply or a rule where the API allows, draft one notice. Sending, passwords, OTP, and banks or payments each need their own approval.
- Permission copy must name the provider. Ordinary API keys are often kept by the provider for abuse monitoring, commonly about 30 days, unless that customer has zero-retention. Say so before anything derived from mail is sent. Apple 5.1.2(i). Guideline 2.5.2: no downloaded code. Guideline 4.2.2: not a link collection. Contact and send are individualized, no select-all. Gmail restricted scopes allow a visible generative summary with consent, and forbid using mail to train a general model. The prompt carries the inventory or one selected message, not the mailbox.
- Languages: as many as each store offers, defaulting to the system language. Apple App Store Connect has 50 locales. Microsoft Store has 100+. Use the intersection of those lists and the locales Flutter’s material library can render, with English fallback per key. Resolve exact locale, then language and script, then language, then English. Map `no` and `nn` to `nb`. Chinese: script `Hant`, or country TW / HK / MO, is `zh_Hant`; otherwise `zh_Hans`. The brand name “I've Moved” stays untranslated. RTL (Arabic, Hebrew, Urdu, Persian) uses start and directional alignment, not `Alignment.topLeft` or a hardcoded ‹. Do not invent translations for languages you cannot write (Cherokee, Inuktitut, K'iche'); those fall back to English.
- Store-honest description: connect, inventory, open a URL, draft, track. Not “we log into banks for you.”
- Mailbox APIs are not built. Microsoft Graph can set forwarding and an auto-reply unless IT blocks external forwarding. Gmail user OAuth cannot create consumer auto-forward (that is manual in Gmail settings). iCloud and Yahoo are IMAP. The useful window is the last weeks before the mailbox dies. Institution IT often bans external forwarding.

## What is on disk (updated 18 Dec 2026 afternoon)

Dark UI is in place (tokens match the settled palette). Georgia logo unchanged: “I've” roman, “Moved” italic. Localization ships **50** complete packs (322 keys each) via `lib/l10n/locale_packs.dart` — no `englishStrings` spread; brand “I've Moved” untranslated; English fallback only for unsupported locales / allowlisted product strings. Coverage tests in `test/locale_packs_test.dart`.

Also built: vault CSV + multi-keeper CLI connectors, mailbox plumbing (Graph/Gmail/IMAP clients + Outlook Desktop on Windows), consent agent, BYOK AI clients, `lib/price.dart`, purchase service that stays honest when the store is not connected, local playbook outbox (“sharing not connected yet”).

Dependencies (see `pubspec.yaml`): `flutter_localizations`, `intl`, `csv`, `crypto`, `enough_mail`, plus `desktop_drop`, `file_selector`, `in_app_purchase` / `in_app_purchase_msstore` (present; do not pretend store billing works until product ids and StoreKit / MS Store are wired). Paste CSV remains the reliable importer if Developer Mode blocks plugin file pick.

Sources of truth for strings: `scripts/_en_map.json`, `scripts/i18n/{lang}.json`, rebuild with `py scripts/build_full_packs.py`. Generator helpers live under `scripts/_gen_new_langs_mt.py` and related `_fix_*.py` / `_verify_new_langs.py`.

Windows: title “I've Moved”, 1240×840. Bundle ID `com.ivemoved.app`. Import merge key `host|username` lowercase. Matching old-email usernames sort first; mail/vault priority ranking exists in code.

**Audit after 2:00 a.m. shutdown (18 Dec afternoon):** 45 packs on disk survived intact; analyze clean and 89 tests green before adding five more packs (eu, is, cy, ne, ta).

## Still to build / Spencer supplies

1. **Microsoft Store parent app + IAP:** Listing `9MW1D42X75SR`; add-on `IveMovedInAppPurchase` = `9NFVH2355XNM`. Package identity: `SFields.IveMoved` / `CN=A7D4B6C0-27D4-4F66-82EB-82F5DD466788` / PFN `SFields.IveMoved_qhnp6qavahs3g`. **Parent draft (19 Dec, Partner Center UI is the source of truth):** Overview shows Age ratings / Packages / Pricing / Properties **Complete**; **Store listings Not started** (Submit for certification stays disabled). The old Dev Center API still has pending submission `1152921505702768203` with 51 listing *records* and screenshots stuck at `PendingUpload`, status **CommitFailed** (`InvalidState` atomic batch) — that write did **not** land in the new dashboard. **Listings import is ready:** `packaging/store_app/listing_import/` (51 languages, **5 screenshots each**: start / run / account / mailbox / purchase; 255 PNGs). **Next:** Spencer Import folder in Partner Center (select `listing_import`). Do not `--commit` via the old API until the dashboard listings section is Complete. After parent publishes, add-on (`packaging/submit_addon.py`, Tier1202 = GBP £49.99) can `--commit`. Apple product id remains `com.ivemoved.app.run`.

   **MAS is the EasyPost/Dawnlist GitHub lane, not a Mac on this desk.** Public repo `sgf36/ive-moved`. Workflow `.github/workflows/build.yml` job `mas` (`environment: app-store`, `macos-latest`) builds, signs, `productbuild`, and `altool --upload-app`. It **never** submits for App Review. Entitlements, `PRODUCT_NAME = IveMoved`, hardened runtime, and `packaging/mas/build_mas.sh` are in the tree. Screenshots are **rendered** at 1440×900 (`test/render_store_screenshots_test.dart`), not captured from a window. Team-wide signing: Dawnlist’s two p12s at `C:\Users\SpencerFields\dawnlist\secrets\mas-app.p12` and `mas-ins.p12` (do not use the combined `mas-certs.p12`). **Still Spencer:** Mac App Store App ID + provisioning profile for `com.ivemoved.app`; GitHub secrets for those p12s/password/profile/ASC key; App Store Connect macOS app + IAP `com.ivemoved.app.run`. Setup: `packaging/mas/CI-MAS-SETUP.md`. Do not copy the Windows 1550×1050 shots into App Store Connect. Do not tick Submit for Review until Spencer says so.
2. **OAuth console:** done for config — Azure has `http://127.0.0.1:47831/callback`; Google Desktop client has no redirect list (loopback is allowed). Live sign-in smoke test still pending when Spencer asks. Overrides: `IM_MS_CLIENT_ID`, `IM_GOOGLE_CLIENT_ID`.
3. **Playbook Worker:** live at `https://ive-moved-playbook.sgf36.workers.dev`. App flushes local outbox on launch and can offer shared guidance on empty logins.
4. **Native-speaker review** of MT locale packs; more Material locales only as complete 322-key packs.
5. Optional UI / MSIX packaging (`msix_config` using the Partner Center identity above) when Spencer asks — do not `flutter run` or submit a listing without him.

## Do not

- Do not `flutter run`, and do not bring a window forward, until analyze and tests are clean.
- Do not add Flutter plugins (`path_provider`, `file_selector`, `desktop_drop`, `in_app_purchase`) while Windows Developer Mode is off. `AllowDevelopmentWithoutDevLicense` is missing, so plugin builds fail on symlinks. Paste CSV stays.
- Do not nest this project under OneDrive. The path ceiling is why it lives at `C:\Users\SpencerFields\ive-moved`.
- Do not put an apostrophe in `PRODUCT_NAME` or the xcconfig.
- Do not pretend mailbox OAuth or the store purchase exists.
- Do not send mail, publish, or submit a store listing.

## Feasibility notes, already delivered

`C:\Users\SpencerFields\OneDrive - Spencer Fields\Apps\Grok\reports\Email move desktop app feasibility.md`

Notes beside it: `research_notes\Email move desktop app feasibility\` (`mailbox-apis.md`, `account-changes.md`, `store-policy.md`, `market.md`). Do not rewrite that report unless asked.

## First message for the new agent

Read `C:\Users\SpencerFields\ive-moved\HANDOFF.md` and continue the unfinished build. Do not show the UI until analyze and tests are clean.
