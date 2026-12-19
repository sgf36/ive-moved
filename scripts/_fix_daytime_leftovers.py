"""Patch mailbox / short-label leftovers for eu/is/cy/ne/ta."""
from __future__ import annotations

import json
from pathlib import Path

I18N = Path(__file__).resolve().parent / "i18n"
EN = json.loads(
    (Path(__file__).resolve().parents[1] / "scripts" / "_en_map.json").read_text(
        encoding="utf-8"
    )
)
KEEP = {
    "vaultKeeperOnePassword",
    "vaultKeeperBitwarden",
    "vaultKeeperLastPass",
    "vaultKeeperKeePassXc",
    "vaultKeeperDashlane",
    "vaultKeeperApplePasswords",
    "vaultKeeperChrome",
    "vaultKeeperEdge",
    "vaultKeeperFirefox",
    "vaultKeeperNordPass",
    "vaultKeeperProtonPass",
    "vaultKeeperKeeper",
}
STAY = {
    "csvHint",
    "vaultLinkCsvShort",
    "vaultLinkDetailAccount",
    "vaultLinkDetailBwSession",
    "fastmailMailbox",
    "gmxMailbox",
    "host",
}

MAILBOX = {
    "eu": {
        "microsoftMailbox": "Microsoft (Outlook · Microsoft 365)",
        "googleMailbox": "Google kontua (Gmail)",
        "icloudMailbox": "iCloud posta",
        "yahooMailbox": "Yahoo posta",
        "aolMailbox": "AOL posta",
        "zohoMailbox": "Zoho posta",
    },
    "is": {
        "microsoftMailbox": "Microsoft (Outlook · Microsoft 365)",
        "googleMailbox": "Google-reikningur (Gmail)",
        "icloudMailbox": "iCloud póstur",
        "yahooMailbox": "Yahoo póstur",
        "aolMailbox": "AOL póstur",
        "zohoMailbox": "Zoho póstur",
    },
    "cy": {
        "microsoftMailbox": "Microsoft (Outlook · Microsoft 365)",
        "googleMailbox": "Cyfrif Google (Gmail)",
        "icloudMailbox": "Post iCloud",
        "yahooMailbox": "Post Yahoo",
        "aolMailbox": "Post AOL",
        "zohoMailbox": "Post Zoho",
    },
    "ne": {
        "microsoftMailbox": "Microsoft (Outlook · Microsoft 365)",
        "googleMailbox": "Google खाता (Gmail)",
        "icloudMailbox": "iCloud मेल",
        "yahooMailbox": "Yahoo मेल",
        "aolMailbox": "AOL मेल",
        "zohoMailbox": "Zoho मेल",
    },
    "ta": {
        "microsoftMailbox": "Microsoft (Outlook · Microsoft 365)",
        "googleMailbox": "Google கணக்கு (Gmail)",
        "icloudMailbox": "iCloud அஞ்சல்",
        "yahooMailbox": "Yahoo அஞ்சல்",
        "aolMailbox": "AOL அஞ்சல்",
        "zohoMailbox": "Zoho அஞ்சல்",
    },
}

EXTRA = {
    "eu": {
        "vaultCredentialsRef": "Erref.: {ref}",
        "path": "Bidea",
        "pagePath": "Orriaren bidea",
        "reading": "Irakurtzen",
        "mailbox": "Postontzia",
        "imapHost": "IMAP zerbitzaria",
        "apiKey": "API gakoa",
        "aiProvider": "Hornitzailea",
        "aiSettings": "AI laguntzailea",
        "appPassword": "Aplikazioaren pasahitza",
        "otherMailbox": "Beste IMAP",
        "vaultKeeperLabel": "Pasahitz kudeatzailea",
        "vaultCredentialsUsername": "Erabiltzaile-izena",
        "vaultCredentialsPassword": "Pasahitza",
    },
    "is": {
        "vaultCredentialsRef": "Tilv.: {ref}",
        "path": "Slóð",
        "pagePath": "Síðuslóð",
        "reading": "Les",
        "mailbox": "Pósthólf",
        "imapHost": "IMAP-þjónn",
        "apiKey": "API-lykill",
        "aiProvider": "Þjónustuaðili",
        "aiSettings": "Gervigreindaraðstoð",
        "appPassword": "App-lykilorð",
        "otherMailbox": "Annað IMAP",
        "vaultKeeperLabel": "Lykilorðastjóri",
        "vaultCredentialsUsername": "Notandanafn",
        "vaultCredentialsPassword": "Lykilorð",
    },
    "cy": {
        "vaultCredentialsRef": "Cyf.: {ref}",
        "path": "Llwybr",
        "pagePath": "Llwybr tudalen",
        "reading": "Yn darllen",
        "mailbox": "Blwch post",
        "imapHost": "Gweinydd IMAP",
        "apiKey": "Allwedd API",
        "aiProvider": "Darparwr",
        "aiSettings": "Cynorthwyydd AI",
        "appPassword": "Cyfrinair ap",
        "otherMailbox": "IMAP arall",
        "vaultKeeperLabel": "Rheolwr cyfrineiriau",
        "vaultCredentialsUsername": "Enw defnyddiwr",
        "vaultCredentialsPassword": "Cyfrinair",
    },
    "ne": {
        "vaultCredentialsRef": "सन्दर्भ: {ref}",
        "path": "पथ",
        "pagePath": "पृष्ठ पथ",
        "reading": "पढ्दै",
        "mailbox": "मेलबक्स",
        "imapHost": "IMAP सर्भर",
        "apiKey": "API कुञ्जी",
        "aiProvider": "प्रदायक",
        "aiSettings": "AI सहायक",
        "appPassword": "एप-विशिष्ट पासवर्ड",
        "otherMailbox": "अन्य IMAP",
        "vaultKeeperLabel": "पासवर्ड व्यवस्थापक",
        "vaultCredentialsUsername": "प्रयोगकर्ता नाम",
        "vaultCredentialsPassword": "पासवर्ड",
    },
    "ta": {
        "vaultCredentialsRef": "குறிப்பு: {ref}",
        "path": "பாதை",
        "pagePath": "பக்கப் பாதை",
        "reading": "படிக்கிறது",
        "mailbox": "அஞ்சல் பெட்டி",
        "imapHost": "IMAP சேவையகம்",
        "apiKey": "API விசை",
        "aiProvider": "வழங்குநர்",
        "aiSettings": "AI உதவியாளர்",
        "appPassword": "பயன்பாட்டு கடவுச்சொல்",
        "otherMailbox": "பிற IMAP",
        "vaultKeeperLabel": "கடவுச்சொல் மேலாளர்",
        "vaultCredentialsUsername": "பயனர்பெயர்",
        "vaultCredentialsPassword": "கடவுச்சொல்",
    },
}


def leftovers(lang: str, data: dict[str, str]) -> list[str]:
    return [
        k
        for k, v in data.items()
        if k not in KEEP and k not in STAY and v == EN.get(k)
    ]


def main() -> None:
    for lang in ("eu", "is", "cy", "ne", "ta"):
        fixes = {**MAILBOX.get(lang, {}), **EXTRA.get(lang, {})}
        for name in (f"{lang}.json", f"{lang}.fill.json"):
            path = I18N / name
            data = json.loads(path.read_text(encoding="utf-8"))
            left = leftovers(lang, data)
            for k in left:
                if k in fixes:
                    data[k] = fixes[k]
                elif k in MAILBOX.get(lang, {}):
                    data[k] = MAILBOX[lang][k]
            # Always apply mailbox + extras when present
            for k, v in fixes.items():
                if k in data and (data[k] == EN.get(k) or k in MAILBOX.get(lang, {})):
                    data[k] = v
            path.write_text(
                json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
            )
        data = json.loads((I18N / f"{lang}.json").read_text(encoding="utf-8"))
        left = leftovers(lang, data)
        print(f"{lang}: leftover after patch {len(left)} {left[:12]}")


if __name__ == "__main__":
    main()
