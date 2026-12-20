"""Rewrite computer-centric UI copy to device-neutral wording in locale JSON."""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TRANS = ROOT / "scripts" / "i18n"
KEYS = [
    "guideLoginStep3Body",
    "removeMoveBody",
    "savedOnComputer",
    "sharingNotConnected",
    "aiKeyKeptNote",
    "connectMailboxBody",
    "icloudYahooNote",
    "adminConsentJustification",
    "purchaseViaStore",
    "playbookSyncLocal",
    "noAiKeyEnrollBody",
    "outlookDesktopHelp",
]

# Longest phrases first. Applied only to the keys above.
REPLACEMENTS: dict[str, list[tuple[str, str]]] = {
    "en": [
        ("this computer", "this device"),
        ("my computer", "my device"),
    ],
    "es": [
        ("este equipo", "este dispositivo"),
        ("este ordenador", "este dispositivo"),
        ("mi ordenador", "mi dispositivo"),
        ("mi equipo", "mi dispositivo"),
    ],
    "fr": [
        ("cet ordinateur", "cet appareil"),
        ("mon ordinateur", "mon appareil"),
    ],
    "de": [
        ("diesem Computer", "diesem Gerät"),
        ("mein Computer", "mein Gerät"),
        ("meinem Computer", "meinem Gerät"),
    ],
    "it": [
        ("questo computer", "questo dispositivo"),
        ("mio computer", "mio dispositivo"),
    ],
    "pt": [
        ("neste computador", "neste dispositivo"),
        ("meu computador", "meu dispositivo"),
    ],
    "nl": [
        ("deze computer", "dit apparaat"),
        ("mijn computer", "mijn apparaat"),
    ],
    "ja": [("このパソコン", "この端末")],
    "zh_Hans": [("本电脑", "本设备"), ("我的电脑", "我的设备")],
    "zh_Hant": [("本電腦", "本裝置"), ("我的電腦", "我的裝置")],
    "ko": [("이 컴퓨터", "이 기기"), ("내 컴퓨터", "내 기기")],
    "pl": [
        ("tym komputerze", "tym urządzeniu"),
        ("moim komputerze", "moim urządzeniu"),
    ],
    "ru": [
        ("этом компьютере", "этом устройстве"),
        ("моём компьютере", "моём устройстве"),
        ("моем компьютере", "моем устройстве"),
    ],
    "sv": [("den här datorn", "den här enheten"), ("min dator", "min enhet")],
    "nb": [
        ("denne datamaskinen", "denne enheten"),
        ("min datamaskin", "min enhet"),
    ],
    "da": [("denne computer", "denne enhed"), ("min computer", "min enhed")],
    "fi": [
        ("tälle tietokoneelle", "tälle laitteelle"),
        ("tällä tietokoneella", "tällä laitteella"),
        ("minun tietokoneellani", "minun laitteellani"),
    ],
    "cs": [
        ("tomto počítači", "tomto zařízení"),
        ("mém počítači", "mém zařízení"),
    ],
    "hu": [
        ("ezen a számítógépen", "ezen az eszközön"),
        ("számítógépemen", "eszközömön"),
    ],
    "ro": [
        ("acest computer", "acest dispozitiv"),
        ("computerul meu", "dispozitivul meu"),
    ],
    "el": [
        ("αυτόν τον υπολογιστή", "αυτήν τη συσκευή"),
        ("υπολογιστή μου", "συσκευή μου"),
    ],
    "tr": [("bu bilgisayarda", "bu cihazda"), ("bilgisayarımda", "cihazımda")],
    "uk": [
        ("цьому комп’ютері", "цьому пристрої"),
        ("цьому комп'ютері", "цьому пристрої"),
        ("моєму комп’ютері", "моєму пристрої"),
    ],
    "id": [("komputer ini", "perangkat ini"), ("komputer saya", "perangkat saya")],
    "ms": [("komputer ini", "peranti ini"), ("komputer saya", "peranti saya")],
    "vi": [("máy này", "thiết bị này"), ("máy tính của tôi", "thiết bị của tôi")],
    "hi": [("इस कंप्यूटर", "इस डिवाइस"), ("मेरे कंप्यूटर", "मेरे डिवाइस")],
    "bn": [("এই কম্পিউটারে", "এই ডিভাইসে")],
    "ur": [("اس کمپیوٹر", "اس آلے")],
    "fa": [("این رایانه", "این دستگاه")],
    "he": [("במחשב הזה", "במכשיר הזה"), ("במחשב שלי", "במכשיר שלי")],
    "th": [("คอมพิวเตอร์เครื่องนี้", "อุปกรณ์นี้")],
    "ca": [("aquest ordinador", "aquest dispositiu")],
    "gl": [("neste ordenador", "neste dispositivo")],
    "eu": [("Ordenagailu honetan", "Gailu honetan"), ("ordenagailu honetan", "gailu honetan")],
    "hr": [("ovom računalu", "ovom uređaju")],
    "sk": [("tomto počítači", "tomto zariadení")],
    "sl": [("tem računalniku", "tej napravi")],
    "lt": [("šiame kompiuteryje", "šiame įrenginyje")],
    "lv": [("šajā datorā", "šajā ierīcē")],
    "et": [("Sellesse arvutisse", "Sellesse seadmesse"), ("sellesse arvutisse", "sellesse seadmesse")],
    "bg": [("този компютър", "това устройство")],
    "sr": [],
    "fil": [("computer na ito", "device na ito")],
    "af": [("hierdie rekenaar", "hierdie toestel")],
    "sq": [("këtë kompjuter", "këtë pajisje")],
    "sw": [("kompyuta hii", "kifaa hiki")],
    "is": [("þessari tölvu", "þessu tæki")],
    "cy": [("y cyfrifiadur hwn", "y ddyfais hon")],
    "ne": [("यो कम्प्युटरमा", "यो यन्त्रमा")],
    "ta": [("இந்த கணினியில்", "இந்த சாதனத்தில்")],
}


def patch_file(path: Path, pairs: list[tuple[str, str]]) -> int:
    data = json.loads(path.read_text(encoding="utf-8"))
    changed = 0
    for key in KEYS:
        value = data.get(key)
        if not isinstance(value, str):
            continue
        next_value = value
        for old, new in pairs:
            next_value = next_value.replace(old, new)
        if next_value != value:
            data[key] = next_value
            changed += 1
    if changed:
        path.write_text(
            json.dumps(data, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )
    return changed


def main() -> None:
    total = 0
    for path in sorted(TRANS.glob("*.json")):
        lang = path.name.replace(".fill.json", "").replace(".json", "")
        pairs = REPLACEMENTS.get(lang)
        if not pairs:
            continue
        n = patch_file(path, pairs)
        if n:
            print(f"{path.name}: {n}")
            total += n
    print(f"updated_keys {total}")


if __name__ == "__main__":
    main()
