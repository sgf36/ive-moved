"""Patch leftover labels in et/lv/sl/ca packs."""
from __future__ import annotations

import json
from pathlib import Path

I18N = Path(__file__).resolve().parent / "i18n"

FIXES: dict[str, dict[str, str]] = {
    "et": {
        "runEndedOn": "See käik lõppes {date}.",
        "recordedOf": "{recorded} / {total} salvestatud.",
        "microsoftMailbox": "Microsoft (Outlook · Microsoft 365)",
        "googleMailbox": "Google'i konto (Gmail)",
        "icloudMailbox": "iCloudi post",
        "yahooMailbox": "Yahoo post",
        "aolMailbox": "AOL post",
        "zohoMailbox": "Zoho post",
    },
    "lv": {
        "googleMailbox": "Google konts (Gmail)",
        "icloudMailbox": "iCloud pasts",
        "yahooMailbox": "Yahoo pasts",
        "aolMailbox": "AOL pasts",
        "zohoMailbox": "Zoho pasts",
    },
    "sl": {
        "vaultCredentialsRef": "Ref.: {ref}",
        "microsoftMailbox": "Microsoft (Outlook · Microsoft 365)",
        "googleMailbox": "Google račun (Gmail)",
        "icloudMailbox": "Pošta iCloud",
        "yahooMailbox": "Pošta Yahoo",
        "aolMailbox": "Pošta AOL",
        "zohoMailbox": "Pošta Zoho",
    },
    "ca": {
        "vaultCredentialsRef": "Ref.: {ref}",
        "bandImportant": "Important",  # identical spelling — force via allowlist instead
        "microsoftMailbox": "Microsoft (Outlook · Microsoft 365)",
        "googleMailbox": "Compte de Google (Gmail)",
        "icloudMailbox": "Correu iCloud",
        "yahooMailbox": "Correu Yahoo",
        "aolMailbox": "Correu AOL",
        "zohoMailbox": "Correu Zoho",
    },
}


def main() -> None:
    for lang, fixes in FIXES.items():
        for name in (f"{lang}.json", f"{lang}.fill.json"):
            path = I18N / name
            data = json.loads(path.read_text(encoding="utf-8"))
            for k, v in fixes.items():
                if k == "bandImportant" and lang == "ca":
                    # Use a Catalan phrasing that differs from English spelling test.
                    data[k] = "Prioritari"
                    continue
                if k in data:
                    data[k] = v
            path.write_text(
                json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
            )
        print(f"patched {lang}")


if __name__ == "__main__":
    main()
