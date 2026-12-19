# I've Moved — handoff for a new agent

Written 17 Dec 2026. This chat is finished with the product. Continue in a new agent whose workspace is this folder: `C:\Users\SpencerFields\ive-moved`.

Do not reopen the product decisions below. Do not launch the window until `flutter analyze` is clean and `flutter test` is green.

## What it is

A Windows and Mac desktop app, Mac App Store and Microsoft Partner Center, that coaches someone through changing logins off an old email and pointing senders at a new one. It is a guided one-time migration, not an unattended login changer.

Name: **I've Moved**. Package `ive_moved`. Bundle ID and SKU `com.ivemoved.app`. Apple Team ID `7WA4F8P743` (not `7WA4FB743` — that was a typo). Version `1.0.0+1`. `publish_to: none`. Flutter 3.44.8 / Dart 3.12.2 at `C:\src\flutter`. Org `com.ivemoved`. Platforms `windows`, `macos`, `ios` (**iPad only**, not iPhone), `android` (phones + tablets). Windows tablets are `Windows.Desktop` (already in the Microsoft listing). iPad is App Store iOS, not MAS.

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

## What is on disk (updated 19 Dec 2026)

Dark UI is in place (tokens match the settled palette). Georgia logo unchanged: “I've” roman, “Moved” italic. Localization ships **50** complete packs (322 keys each) via `lib/l10n/locale_packs.dart` — no `englishStrings` spread; brand “I've Moved” untranslated; English fallback only for unsupported locales / allowlisted product strings. Coverage tests in `test/locale_packs_test.dart`.

Also built: vault CSV + multi-keeper CLI connectors, mailbox plumbing (Graph/Gmail/IMAP clients + Outlook Desktop on Windows), consent agent, BYOK AI clients, `lib/price.dart`, purchase service that stays honest when the store is not connected, local playbook outbox (“sharing not connected yet”).

Dependencies (see `pubspec.yaml`): `flutter_localizations`, `intl`, `csv`, `crypto`, `enough_mail`, plus `desktop_drop`, `file_selector`, `in_app_purchase` / `in_app_purchase_msstore` (present; do not pretend store billing works until product ids and StoreKit / MS Store are wired). Paste CSV remains the reliable importer if Developer Mode blocks plugin file pick.

Sources of truth for strings: `scripts/_en_map.json`, `scripts/i18n/{lang}.json`, rebuild with `py scripts/build_full_packs.py`. Generator helpers live under `scripts/_gen_new_langs_mt.py` and related `_fix_*.py` / `_verify_new_langs.py`.

Windows: title “I've Moved”, 1240×840. Bundle ID `com.ivemoved.app`. Import merge key `host|username` lowercase. Matching old-email usernames sort first; mail/vault priority ranking exists in code. Touch/2-in-1: 48px tap targets, press highlight (no ripple), always-visible scrollbars, finger/stylus/trackpad drag-scroll, on-screen keyboard dismiss-on-drag. Below 960px width the move list is a drawer (`CompactShellBar`), so store screenshots at 1240/1440 stay on the wide rail.

**Audit after 2:00 a.m. shutdown (18 Dec afternoon):** 45 packs on disk survived intact; analyze clean and 89 tests green before adding five more packs (eu, is, cy, ne, ta).

## Still to build / Spencer supplies

1. **Microsoft Store parent app + IAP:** Listing `9MW1D42X75SR`; add-on `IveMovedInAppPurchase` = `9NFVH2355XNM`. Package identity: `SFields.IveMoved` / `CN=A7D4B6C0-27D4-4F66-82EB-82F5DD466788` / PFN `SFields.IveMoved_qhnp6qavahs3g`. **Parent (`1152921505702768787`):** Spencer submitted for certification on 19 Dec. Dashboard 19 Dec evening: **In certification** (apps list: **Waiting to be released**). Five Desktop screenshots only. Other listing languages wait until this first publish.

   **Add-on draft (`1152921505702762710`):** Dashboard **Complete** — Properties (Durable, lifetime Forever, content type Electronic software download, privacy `https://ive-moved-playbook.sgf36.workers.dev/privacy`, support Apps@spencerfields.com); Pricing worldwide public **GBP £49.99** (Tier1202); Age ratings; **33 Store listings Complete** (title + description + 300×300 icon `addon-icon-300.png` / fileId `3022365510479637780` on every language). Add-on listings have no screenshot gallery — the icon is the only image field. Submission options: publish as soon as possible. **Do not click Submit to the Store** — Partner Center blocks add-on submit until the parent is **published**. After parent publishes, Spencer clicks Submit on this add-on (do not `submit_addon.py --commit` after this dashboard fill). Apple product id remains `com.ivemoved.app.run`. Re-import: `py packaging/build_addon_listing_import.py <fresh-export.csv>` then Partner Center **Import listings** (CSV, not folder).

   **Self-use without paying (store-honest):** Debug Windows build is on this PC — Desktop shortcut `I've Moved (dev).lnk` → `C:\Users\SpencerFields\ive-moved\build\windows\x64\runner\Debug\ive_moved.exe` (kernel 19 Dec; `!kReleaseMode` opens guided steps). Partner Center promo codes: Attract → Promo codes (`https://partner.microsoft.com/en-us/dashboard/monetization/tokens/web`) → Order codes → app **I've Moved** → add-on **IveMovedInAppPurchase** → name `Spencer self-use` → **one code usable multiple times** → **5** redemptions → download the TSV the same day → redeem at `https://account.microsoft.com/billing/redeem`. Partner Center currently: *The selected product has not been published to retail. No tokens can be ordered at this time.* Order button stays disabled until the **add-on** is in the Store (parent published, then add-on Submit). Durable add-ons **do** appear in that dropdown (EasyPost’s old “no promo for add-on” note is wrong here). Do not start the 6-month 1600-code window until then.

   **MAS is the EasyPost/Dawnlist GitHub lane, not a Mac on this desk.** Public repo `sgf36/ive-moved`. Workflow `.github/workflows/build.yml` job `mas` (`environment: app-store`, `macos-latest`) builds, signs, `productbuild`, and `altool --upload-app`. It **never** submits for App Review. Entitlements, `PRODUCT_NAME = IveMoved`, hardened runtime, and `packaging/mas/build_mas.sh` are in the tree. Screenshots are **rendered** at 1440×900 (`test/render_store_screenshots_test.dart`), not captured from a window. Team-wide signing: Dawnlist’s two p12s at `C:\Users\SpencerFields\dawnlist\secrets\mas-app.p12` and `mas-ins.p12` (do not use the combined `mas-certs.p12`). ASC IAP `com.ivemoved.app.run` id **6849589609** (NON_CONSUMABLE, GBR £49.99, 175 territories, en-GB localisation). Free offer campaign **Spencer self-use** id `e7704c25-6008-4614-b519-5987fcbf6fc6`. IAP still **MISSING_METADATA** (review screenshot). Re-run `py packaging/mas/prepare_iap.py` is idempotent. **Do not mint production offer codes** until the app is Ready for Distribution and the IAP is Approved. **Still Spencer:** Mac App Store provisioning profile for `com.ivemoved.app`; GitHub secrets for p12s/password/profile/ASC key. Setup: `packaging/mas/CI-MAS-SETUP.md`. Do not copy the Windows 1550×1050 shots into App Store Connect. Do not tick Submit for Review until Spencer says so.
2. **OAuth console:** desktop done — Azure has `http://127.0.0.1:47831/callback`; Google Desktop client has no redirect list (loopback is allowed). **Tablets** use `com.ivemoved.app://oauth/callback`. **Still Spencer:** add that URI on the Azure public client; create Google **iOS** and **Android** OAuth clients (desktop Google cannot use a custom scheme). Overrides: `IM_MS_CLIENT_ID`, `IM_GOOGLE_CLIENT_ID`, `IM_GOOGLE_IOS_CLIENT_ID`, `IM_GOOGLE_ANDROID_CLIENT_ID`. Live sign-in smoke test still pending when Spencer asks.
3. **Playbook Worker:** live at `https://ive-moved-playbook.sgf36.workers.dev`. App flushes local outbox on launch and can offer shared guidance on empty logins.
4. **Native-speaker review** of MT locale packs; more Material locales only as complete 322-key packs.
5. Optional UI / MSIX packaging (`msix_config` using the Partner Center identity above) when Spencer asks — do not `flutter run` or submit a listing without him.
6. **iPad / Android tablets:** Flutter `ios/` + `android/` are in the tree (bundle/application id `com.ivemoved.app`). CI jobs `ios` / `android` are workflow_dispatch only and never submit for Review / Play production. Setup: `packaging/tablet/CI-TABLET-SETUP.md`. **Still Spencer:** iOS App ID + App Store profile (or add iOS to the existing ASC app); Play app + upload keystore secrets; Azure/Google tablet redirects above. Vault CLIs and Outlook Desktop stay desktop-only; tablets use CSV paste/file pick.

## Do not

- Do not `flutter run`, and do not bring a window forward, until analyze and tests are clean.
- Do not add Flutter plugins (`path_provider`, `file_selector`, `desktop_drop`, `in_app_purchase`) if Windows Developer Mode is off (symlink builds fail). **On 19 Dec it is on** (`AllowDevelopmentWithoutDevLicense=1`); the 19 Dec debug build used those plugins. Paste CSV stays as the fallback importer.
- Do not nest this project under OneDrive. The path ceiling is why it lives at `C:\Users\SpencerFields\ive-moved`.
- Do not put an apostrophe in `PRODUCT_NAME` or the xcconfig.
- Do not pretend mailbox OAuth or the store purchase exists.
- Do not send mail, publish, or submit a store listing.

## Feasibility notes, already delivered

`C:\Users\SpencerFields\OneDrive - Spencer Fields\Apps\Grok\reports\Email move desktop app feasibility.md`

Notes beside it: `research_notes\Email move desktop app feasibility\` (`mailbox-apis.md`, `account-changes.md`, `store-policy.md`, `market.md`). Do not rewrite that report unless asked.

## First message for the new agent

Read `C:\Users\SpencerFields\ive-moved\HANDOFF.md` and continue the unfinished build. Do not show the UI until analyze and tests are clean.
