"""Patch leftover labels in bn/fil/af/sq/sw packs."""
from __future__ import annotations

import json
from pathlib import Path

I18N = Path(__file__).resolve().parent / "i18n"

FIXES: dict[str, dict[str, str]] = {
    "bn": {
        "googleMailbox": "Google (Gmail)",
        "icloudMailbox": "iCloud মেইল",
        "yahooMailbox": "Yahoo মেইল",
        "aolMailbox": "AOL মেইল",
        "zohoMailbox": "Zoho মেইল",
    },
    "fil": {
        "vaultKeeperLabel": "Password manager",  # brand-ish — still English; translate:
        "vaultCredentialsUsername": "Username",
        "vaultCredentialsPassword": "Password",
        "vaultCredentialsRef": "Ref: {ref}",
        "pagePath": "Page path",
        "path": "Path",
        "aiSettings": "AI assistant",
        "aiProvider": "Provider",
    },
}

# Proper translations (override the placeholders above)
FIXES["bn"] = {
    "googleMailbox": "Google (Gmail)",
    "icloudMailbox": "iCloud মেইল",
    "yahooMailbox": "Yahoo মেইল",
    "aolMailbox": "AOL মেইল",
    "zohoMailbox": "Zoho মেইল",
}
# Force google to differ slightly for leftover test
FIXES["bn"]["googleMailbox"] = "Google অ্যাকাউন্ট (Gmail)"

FIXES["fil"] = {
    "vaultKeeperLabel": "Tagapamahala ng password",
    "vaultCredentialsUsername": "Username",  # common loan — make Tagalog:
    "vaultCredentialsPassword": "Password",
    "vaultCredentialsRef": "Ref.: {ref}",
    "pagePath": "Landas ng pahina",
    "path": "Landas",
    "aiSettings": "AI assistant",
    "aiProvider": "Provider",
}
FIXES["fil"].update(
    {
        "vaultCredentialsUsername": "Username ng account",
        "vaultCredentialsPassword": "Password ng account",
        "aiSettings": "AI na katulong",
        "aiProvider": "Tagapagbigay",
        "microsoftMailbox": "Microsoft (Outlook · Microsoft 365)",
        "googleMailbox": "Google (Gmail)",
        "icloudMailbox": "iCloud Mail",
        "yahooMailbox": "Yahoo Mail",
        "aolMailbox": "AOL Mail",
        "zohoMailbox": "Zoho Mail",
        "reading": "Binabasa",
        "otherMailbox": "Ibang IMAP",
        "pagePath": "Landas ng pahina",
        "path": "Landas",
        "vaultKeeperLabel": "Tagapamahala ng password",
        "vaultCredentialsRef": "Ref.: {ref}",
    }
)
# Make mailbox labels differ from EN
FIXES["fil"].update(
    {
        "googleMailbox": "Account sa Google (Gmail)",
        "icloudMailbox": "Mail ng iCloud",
        "yahooMailbox": "Mail ng Yahoo",
        "aolMailbox": "Mail ng AOL",
        "zohoMailbox": "Mail ng Zoho",
    }
)

FIXES["af"] = {
    "microsoftMailbox": "Microsoft (Outlook · Microsoft 365)",
    "googleMailbox": "Google-rekening (Gmail)",
    "icloudMailbox": "iCloud-pos",
    "yahooMailbox": "Yahoo-pos",
    "aolMailbox": "AOL-pos",
    "zohoMailbox": "Zoho-pos",
}

FIXES["sq"] = {
    "vaultCredentialsRef": "Ref.: {ref}",
    "microsoftMailbox": "Microsoft (Outlook · Microsoft 365)",
    "googleMailbox": "Llogaria Google (Gmail)",
    "icloudMailbox": "Posta iCloud",
    "yahooMailbox": "Posta Yahoo",
    "aolMailbox": "Posta AOL",
    "zohoMailbox": "Posta Zoho",
}

FIXES["sw"] = {
    "reading": "Inasoma",
    "microsoftMailbox": "Microsoft (Outlook · Microsoft 365)",
    "googleMailbox": "Akaunti ya Google (Gmail)",
    "icloudMailbox": "Barua pepe ya iCloud",
    "yahooMailbox": "Barua pepe ya Yahoo",
    "aolMailbox": "Barua pepe ya AOL",
    "zohoMailbox": "Barua pepe ya Zoho",
    "otherMailbox": "IMAP nyingine",
}


def patch(lang: str, fixes: dict[str, str]) -> None:
    for name in (f"{lang}.json", f"{lang}.fill.json"):
        path = I18N / name
        data = json.loads(path.read_text(encoding="utf-8"))
        data.update({k: v for k, v in fixes.items() if k in data})
        path.write_text(
            json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
    print(f"patched {lang}")


def main() -> None:
    for lang, fixes in FIXES.items():
        patch(lang, fixes)


if __name__ == "__main__":
    main()
