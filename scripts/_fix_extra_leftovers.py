"""Translate leftover technical/mailbox labels in new packs."""
from __future__ import annotations

import json
from pathlib import Path

I18N = Path(__file__).resolve().parent / "i18n"

# Per-language overrides for keys MT left identical to English.
FIXES: dict[str, dict[str, str]] = {
    "sk": {
        "host": "Hosť",
        "vaultCredentialsRef": "Ref.: {ref}",
        "microsoftMailbox": "Microsoft (Outlook · Microsoft 365)",
        "googleMailbox": "Účet Google (Gmail)",
        "icloudMailbox": "Pošta iCloud",
        "yahooMailbox": "Pošta Yahoo",
        "aolMailbox": "Pošta AOL",
        "zohoMailbox": "Pošta Zoho",
    },
    "bg": {
        "vaultCredentialsRef": "Реф.: {ref}",
        "microsoftMailbox": "Microsoft (Outlook · Microsoft 365)",
        "googleMailbox": "Google акаунт (Gmail)",
        "icloudMailbox": "Поща iCloud",
        "yahooMailbox": "Поща Yahoo",
        "aolMailbox": "Поща AOL",
        "zohoMailbox": "Поща Zoho",
    },
    "hr": {
        "host": "Domaćin",
        "vaultCredentialsRef": "Ref.: {ref}",
        "microsoftMailbox": "Microsoft (Outlook · Microsoft 365)",
        "googleMailbox": "Google račun (Gmail)",
        "icloudMailbox": "iCloud pošta",
        "yahooMailbox": "Yahoo pošta",
        "aolMailbox": "AOL pošta",
        "zohoMailbox": "Zoho pošta",
    },
    "lt": {
        "icloudMailbox": "iCloud paštas",
        "yahooMailbox": "Yahoo paštas",
        "aolMailbox": "AOL paštas",
        "zohoMailbox": "Zoho paštas",
    },
    "ms": {
        "microsoftMailbox": "Microsoft (Outlook · Microsoft 365)",
        "googleMailbox": "Akaun Google (Gmail)",
        "icloudMailbox": "Mel iCloud",
        "yahooMailbox": "Mel Yahoo",
        "aolMailbox": "Mel AOL",
        "zohoMailbox": "Mel Zoho",
    },
}


def patch(lang: str, fixes: dict[str, str]) -> None:
    for name in (f"{lang}.json", f"{lang}.fill.json"):
        path = I18N / name
        if not path.exists():
            continue
        data = json.loads(path.read_text(encoding="utf-8"))
        for k, v in fixes.items():
            if k in data:
                data[k] = v
        path.write_text(
            json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
    print(f"patched {lang}")


def main() -> None:
    for lang, fixes in FIXES.items():
        patch(lang, fixes)


if __name__ == "__main__":
    main()
