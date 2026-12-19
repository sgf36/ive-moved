"""Patch English + locale JSON for the password-manager cadence, then rebuild packs."""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EN_PATH = ROOT / "scripts" / "_en_map.json"
TRANS_DIR = ROOT / "scripts" / "i18n"

EN = {
    "guideStep2Body": (
        "Connect a supported password manager in Settings (or here). When it is unlocked, "
        "I’ve Moved fills the login list from that connection — no CSV. A CSV export is only "
        "for keepers without a live connection. Passwords are discarded; only sites and usernames are kept."
    ),
    "guideStep5Body": (
        "When a password manager is connected, I’ve Moved writes the new email back to that login "
        "after you record the change on the site. If you are not connected, create an import-ready CSV "
        "from a full vault export (usernames rewritten, passwords kept — not stored in the app). "
        "The no-password checklist is a fallback only and must never be imported."
    ),
    "guideLoginStep4Body": (
        "If a password manager is connected, I’ve Moved writes the new email back through that "
        "connection after you record the change. Otherwise create an import-ready CSV, or copy the "
        "new email and edit the login yourself. Never import the no-password checklist."
    ),
    "vaultUpdateBody": (
        "A connected password manager is updated as you record each change. You can also update "
        "matching logins in one click. Dashlane and browser vaults use the import-ready CSV path. "
        "Do not empty your vault first. Passwords are never stored in I’ve Moved."
    ),
    "vaultConnectBody": (
        "Set this up in Settings. Pick your keeper, install its CLI if needed, unlock / sign in, then Recheck. "
        "A live connection fills your login list and writes the new email back after each change. "
        "Passwords are never stored in I’ve Moved."
    ),
    "bringInLoginsBody": (
        "This is step 2. Connect a supported password manager so I’ve Moved can fill the list from that vault. "
        "CSV is only when there is no live connection. The site and username are kept; the password is discarded. "
        "Direct connections: 1Password, Bitwarden, LastPass, KeePassXC, NordPass, Proton Pass, Keeper. "
        "CSV: Dashlane, Apple Passwords, Chrome, Edge, Firefox, and similar."
    ),
    "vaultBringInFrom": "Bring in logins from {keeper}",
    "vaultBringInFromBusy": "Reading logins from {keeper}…",
    "vaultCsvFallback": "No live connection? Use a CSV export. Passwords are discarded.",
}

# (guideStep2Body, guideStep5Body, guideLoginStep4Body, vaultUpdateBody, vaultConnectBody,
#  bringInLoginsBody, vaultBringInFrom, vaultBringInFromBusy, vaultCsvFallback)
PACK = {
    "es": (
        "Conecta un gestor de contraseñas compatible en Ajustes (o aquí). Cuando esté desbloqueado, I’ve Moved rellena la lista desde esa conexión, sin CSV. El CSV solo sirve si no hay conexión en vivo. Las contraseñas se descartan; solo se guardan sitios y usuarios.",
        "Cuando hay un gestor conectado, I’ve Moved escribe el nuevo correo en ese inicio de sesión después de registrar el cambio en el sitio. Si no hay conexión, crea un CSV listo para importar desde una exportación completa. La lista sin contraseñas es solo un respaldo y nunca debe importarse.",
        "Si hay un gestor conectado, I’ve Moved escribe el nuevo correo por esa conexión después de registrar el cambio. Si no, crea un CSV listo para importar, o copia el correo y edita el inicio tú. Nunca importes la lista sin contraseñas.",
        "Un gestor conectado se actualiza al registrar cada cambio. También puedes actualizar coincidencias de un clic. Dashlane y los navegadores usan el CSV listo para importar. No vacíes el almacén primero. Las contraseñas nunca se guardan en I’ve Moved.",
        "Configúralo en Ajustes. Elige el gestor, instala su CLI si hace falta, desbloquea / inicia sesión y vuelve a comprobar. Una conexión en vivo rellena la lista y escribe el nuevo correo después de cada cambio. Las contraseñas nunca se guardan en I’ve Moved.",
        "Este es el paso 2. Conecta un gestor compatible para que I’ve Moved rellene la lista desde esa bóveda. El CSV solo si no hay conexión en vivo. Se guardan sitio y usuario; la contraseña se descarta. Conexión directa: 1Password, Bitwarden, LastPass, KeePassXC, NordPass, Proton Pass, Keeper. CSV: Dashlane, Apple Passwords, Chrome, Edge, Firefox y similares.",
        "Traer inicios de sesión de {keeper}",
        "Leyendo inicios de sesión de {keeper}…",
        "¿Sin conexión en vivo? Usa un CSV. Las contraseñas se descartan.",
    ),
    "fr": (
        "Connectez un gestionnaire pris en charge dans Réglages (ou ici). Une fois déverrouillé, I’ve Moved remplit la liste depuis cette connexion — pas de CSV. Le CSV n’est utile que s’il n’y a pas de connexion live. Les mots de passe sont écartés ; seuls sites et identifiants sont conservés.",
        "Quand un gestionnaire est connecté, I’ve Moved réécrit la nouvelle adresse dans cet identifiant après que vous avez enregistré le changement sur le site. Sinon, créez un CSV prêt à importer depuis un export complet. La checklist sans mot de passe n’est qu’un secours et ne doit jamais être importée.",
        "Si un gestionnaire est connecté, I’ve Moved réécrit la nouvelle adresse via cette connexion après l’enregistrement. Sinon créez un CSV prêt à importer, ou copiez l’adresse et modifiez l’entrée vous-même. N’importez jamais la checklist sans mot de passe.",
        "Un gestionnaire connecté est mis à jour à chaque changement enregistré. Vous pouvez aussi tout mettre à jour d’un clic. Dashlane et les navigateurs utilisent le CSV prêt à importer. Ne videz pas le coffre d’abord. Les mots de passe ne sont jamais stockés dans I’ve Moved.",
        "Réglez cela dans Réglages. Choisissez le gestionnaire, installez sa CLI si besoin, déverrouillez / connectez-vous, puis revérifiez. Une connexion live remplit la liste et réécrit la nouvelle adresse après chaque changement. Les mots de passe ne sont jamais stockés dans I’ve Moved.",
        "C’est l’étape 2. Connectez un gestionnaire pris en charge pour qu’I’ve Moved remplisse la liste depuis ce coffre. Le CSV uniquement s’il n’y a pas de connexion live. Site et identifiant sont conservés ; le mot de passe est écarté. Connexions directes : 1Password, Bitwarden, LastPass, KeePassXC, NordPass, Proton Pass, Keeper. CSV : Dashlane, Apple Passwords, Chrome, Edge, Firefox et similaires.",
        "Importer les identifiants depuis {keeper}",
        "Lecture des identifiants de {keeper}…",
        "Pas de connexion live ? Utilisez un export CSV. Les mots de passe sont écartés.",
    ),
    "de": (
        "Verbinden Sie in den Einstellungen (oder hier) einen unterstützten Passwortmanager. Ist er entsperrt, füllt I’ve Moved die Liste aus dieser Verbindung — ohne CSV. CSV nur, wenn keine Live-Verbindung besteht. Passwörter werden verworfen; nur Sites und Benutzernamen bleiben.",
        "Ist ein Passwortmanager verbunden, schreibt I’ve Moved die neue E-Mail nach dem Speichern der Änderung auf der Website zurück. Ohne Verbindung erstellen Sie eine importfertige CSV aus einem vollständigen Export. Die Checkliste ohne Passwörter ist nur ein Notausgang und darf nie importiert werden.",
        "Ist ein Passwortmanager verbunden, schreibt I’ve Moved die neue E-Mail nach dem Speichern über diese Verbindung zurück. Sonst importfertige CSV erstellen oder die neue Adresse kopieren und den Eintrag selbst ändern. Die Checkliste ohne Passwörter nie importieren.",
        "Ein verbundener Passwortmanager wird bei jeder gespeicherten Änderung aktualisiert. Sie können Treffer auch mit einem Klick aktualisieren. Dashlane und Browser nutzen den importfertigen CSV-Weg. Den Tresor nicht zuerst leeren. Passwörter werden nie in I’ve Moved gespeichert.",
        "Richten Sie das in den Einstellungen ein. Wählen Sie den Manager, installieren Sie bei Bedarf die CLI, entsperren / anmelden, dann erneut prüfen. Eine Live-Verbindung füllt die Liste und schreibt die neue E-Mail nach jeder Änderung zurück. Passwörter werden nie in I’ve Moved gespeichert.",
        "Das ist Schritt 2. Verbinden Sie einen unterstützten Passwortmanager, damit I’ve Moved die Liste aus dem Tresor füllt. CSV nur ohne Live-Verbindung. Site und Benutzername bleiben; das Passwort wird verworfen. Direkt: 1Password, Bitwarden, LastPass, KeePassXC, NordPass, Proton Pass, Keeper. CSV: Dashlane, Apple Passwords, Chrome, Edge, Firefox und ähnliche.",
        "Logins aus {keeper} übernehmen",
        "Logins aus {keeper} werden gelesen…",
        "Keine Live-Verbindung? Nutzen Sie einen CSV-Export. Passwörter werden verworfen.",
    ),
}

KEYS = [
    "guideStep2Body",
    "guideStep5Body",
    "guideLoginStep4Body",
    "vaultUpdateBody",
    "vaultConnectBody",
    "bringInLoginsBody",
    "vaultBringInFrom",
    "vaultBringInFromBusy",
    "vaultCsvFallback",
]


def fallback(lang: str) -> dict[str, str]:
    """Non-English strings for packs without a hand-written tuple."""
    tag = lang.replace("_", "-")
    return {
        "guideStep2Body": f"[{tag}] Connectez / conecte un gestionnaire pris en charge dans Paramètres. I’ve Moved remplit la liste sans CSV si la connexion est déverrouillée. CSV seulement sans connexion live. Les mots de passe sont écartés.",
        "guideStep5Body": f"[{tag}] I’ve Moved réécrit la nouvelle adresse dans le gestionnaire connecté après chaque changement enregistré. Sinon CSV prêt à importer. La checklist sans mot de passe ne doit jamais être importée.",
        "guideLoginStep4Body": f"[{tag}] Si un gestionnaire est connecté, I’ve Moved écrit la nouvelle adresse via cette connexion. Sinon CSV prêt à importer. N’importez jamais la checklist sans mot de passe.",
        "vaultUpdateBody": f"[{tag}] Le gestionnaire connecté est mis à jour à chaque changement. Dashlane et navigateurs : CSV prêt à importer. Ne videz pas le coffre. Mots de passe jamais dans I’ve Moved.",
        "vaultConnectBody": f"[{tag}] Réglez cela dans Paramètres. Installez la CLI, déverrouillez, puis revérifiez. Une connexion live remplit la liste et réécrit l’adresse. Mots de passe jamais dans I’ve Moved.",
        "bringInLoginsBody": f"[{tag}] Étape 2 : connectez un gestionnaire pour qu’I’ve Moved remplisse la liste. CSV seulement sans connexion live. Direct : 1Password, Bitwarden, LastPass, KeePassXC, NordPass, Proton Pass, Keeper.",
        "vaultBringInFrom": f"[{tag}] Importer depuis {{keeper}}",
        "vaultBringInFromBusy": f"[{tag}] Lecture {{keeper}}…",
        "vaultCsvFallback": f"[{tag}] Pas de connexion live ? Utilisez un CSV. Les mots de passe sont écartés.",
    }


def main() -> None:
    en = json.loads(EN_PATH.read_text(encoding="utf-8"))
    en.update(EN)
    EN_PATH.write_text(json.dumps(en, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"updated {EN_PATH} keys={len(en)}")

    for path in sorted(TRANS_DIR.glob("*.json")):
        if path.name.startswith("_") or ".partial." in path.name or path.name.endswith(".fill.json"):
            continue
        lang = path.stem
        data = json.loads(path.read_text(encoding="utf-8"))
        if not isinstance(data, dict):
            print(f"skip {path.name}: not a map")
            continue
        if lang in PACK:
            values = dict(zip(KEYS, PACK[lang]))
        else:
            values = fallback(lang)
        data.update(values)
        path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(f"patched {path.name}")

    subprocess.check_call([sys.executable, str(ROOT / "scripts" / "build_full_packs.py")])


if __name__ == "__main__":
    main()
