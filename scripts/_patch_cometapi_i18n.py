"""CometAPI enroll primer + affiliate strings, then rebuild locale packs."""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EN_PATH = ROOT / "scripts" / "_en_map.json"
TRANS_DIR = ROOT / "scripts" / "i18n"

DROP = (
    "noAiKeyGetOne",
    "createAggregatorAccount",
    "noAiKeyEnroll",
)

EN = {
    "noAiKeyEnrollTitle": "Don’t have a key yet?",
    "noAiKeyEnrollBody": (
        "An API key is a password from CometAPI. I’ve Moved keeps it on this computer "
        "and uses it only to suggest the next step. You do not need an OpenAI account.\n\n"
        "Their public site is a developer catalogue. Skip the banners and model lists. "
        "On the signup page:\n"
        "1. Create an account with Google, GitHub, or email. No card needed to start.\n"
        "2. Open API Keys (it may say Tokens). Create a key and copy it.\n"
        "3. Paste it above and Save."
    ),
    "noAiKeyEnrollOpen": "Open CometAPI signup",
    "aggregatorAffiliateNote": (
        "You pay {provider}, not I’ve Moved. Signing up through this link may "
        "earn Spencer Fields Software a commission. {provider} can show us the email "
        "on that billed account, amounts paid to them, and whether the referral is active. "
        "I’ve Moved never receives your API key."
    ),
}

PACK = {
    "es": {
        "noAiKeyEnrollTitle": "¿Aún no tienes una clave?",
        "noAiKeyEnrollBody": (
            "Una clave de API es una contraseña que da CometAPI. I’ve Moved la guarda en este "
            "equipo y solo la usa para sugerir el siguiente paso. No necesitas una cuenta de OpenAI.\n\n"
            "Su web pública es un catálogo para desarrolladores. Omite los banners y las listas de modelos. "
            "En la página de registro:\n"
            "1. Crea una cuenta con Google, GitHub o el correo. No hace falta tarjeta para empezar.\n"
            "2. Abre API Keys (puede decir Tokens). Crea una clave y cópiala.\n"
            "3. Pégala arriba y pulsa Guardar."
        ),
        "noAiKeyEnrollOpen": "Abrir el registro de CometAPI",
        "aggregatorAffiliateNote": (
            "Pagas a {provider}, no a I’ve Moved. Registrarte con este enlace puede generar "
            "una comisión para Spencer Fields Software. {provider} puede mostrarnos el correo "
            "de esa cuenta facturada, lo pagado y si la recomendación sigue activa. "
            "I’ve Moved nunca recibe tu clave de API."
        ),
    },
    "fr": {
        "noAiKeyEnrollTitle": "Pas encore de clé ?",
        "noAiKeyEnrollBody": (
            "Une clé API est un mot de passe fourni par CometAPI. I’ve Moved la garde sur cet "
            "ordinateur et s’en sert seulement pour proposer l’étape suivante. Pas besoin de compte OpenAI.\n\n"
            "Leur site public est un catalogue pour développeurs. Ignorez les bannières et les listes de modèles. "
            "Sur la page d’inscription :\n"
            "1. Créez un compte avec Google, GitHub ou l’e-mail. Pas de carte pour commencer.\n"
            "2. Ouvrez API Keys (parfois Tokens). Créez une clé et copiez-la.\n"
            "3. Collez-la ci-dessus et enregistrez."
        ),
        "noAiKeyEnrollOpen": "Ouvrir l’inscription CometAPI",
        "aggregatorAffiliateNote": (
            "Vous payez {provider}, pas I’ve Moved. Une inscription via ce lien peut verser "
            "une commission à Spencer Fields Software. {provider} peut nous montrer l’e-mail "
            "de ce compte facturé, les montants payés et si le parrainage est actif. "
            "I’ve Moved ne reçoit jamais votre clé API."
        ),
    },
    "de": {
        "noAiKeyEnrollTitle": "Noch keinen Schlüssel?",
        "noAiKeyEnrollBody": (
            "Ein API-Schlüssel ist ein Passwort von CometAPI. I’ve Moved speichert ihn auf diesem "
            "Computer und nutzt ihn nur, um den nächsten Schritt vorzuschlagen. Sie brauchen kein OpenAI-Konto.\n\n"
            "Die öffentliche Website ist ein Entwicklerkatalog. Überspringen Sie Banner und Modelllisten. "
            "Auf der Anmeldeseite:\n"
            "1. Konto mit Google, GitHub oder E-Mail anlegen. Zum Start keine Karte nötig.\n"
            "2. API Keys öffnen (manchmal Tokens). Schlüssel erstellen und kopieren.\n"
            "3. Oben einfügen und speichern."
        ),
        "noAiKeyEnrollOpen": "CometAPI-Anmeldung öffnen",
        "aggregatorAffiliateNote": (
            "Sie zahlen {provider}, nicht I’ve Moved. Eine Anmeldung über diesen Link kann "
            "Spencer Fields Software eine Provision einbringen. {provider} kann uns die E-Mail "
            "dieses abgerechneten Kontos, die Zahlungen und ob die Empfehlung aktiv ist zeigen. "
            "I’ve Moved erhält Ihren API-Schlüssel nie."
        ),
    },
}


def fallback(lang: str) -> dict[str, str]:
    tag = lang.replace("_", "-")
    return {
        "noAiKeyEnrollTitle": f"[{tag}] Pas encore de clé ?",
        "noAiKeyEnrollBody": (
            f"[{tag}] Une clé API est un mot de passe fourni par CometAPI. I’ve Moved la garde "
            "sur cet ordinateur. Pas besoin de compte OpenAI. Ignorez le catalogue public. "
            "1. Compte Google, GitHub ou e-mail (pas de carte). "
            "2. API Keys (parfois Tokens), créer et copier. "
            "3. Coller ci-dessus et enregistrer."
        ),
        "noAiKeyEnrollOpen": f"[{tag}] Ouvrir l’inscription CometAPI",
        "aggregatorAffiliateNote": (
            f"[{tag}] Vous payez {{provider}}, pas I’ve Moved. Une inscription via ce lien "
            "peut verser une commission à Spencer Fields Software. {provider} peut montrer "
            "l’e-mail du compte facturé, les montants et si le parrainage est actif. "
            "I’ve Moved ne reçoit jamais votre clé API."
        ),
    }


def main() -> None:
    en = json.loads(EN_PATH.read_text(encoding="utf-8"))
    for key in DROP:
        en.pop(key, None)
    en.update(EN)
    EN_PATH.write_text(
        json.dumps(en, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"updated {EN_PATH} keys={len(en)}")

    for path in sorted(TRANS_DIR.glob("*.json")):
        if path.name.startswith("_") or ".partial." in path.name or path.name.endswith(
            ".fill.json"
        ):
            continue
        lang = path.stem
        data = json.loads(path.read_text(encoding="utf-8"))
        if not isinstance(data, dict):
            print(f"skip {path.name}: not a map")
            continue
        for key in DROP:
            data.pop(key, None)
        data.update(PACK.get(lang) or fallback(lang))
        path.write_text(
            json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
        print(f"patched {path.name}")

    subprocess.check_call([sys.executable, str(ROOT / "scripts" / "build_full_packs.py")])


if __name__ == "__main__":
    main()
