"""Create the I've Moved Android upload keystore the Wren / Easy-Post way.

Writes the .jks next to the other upload keystores in
C:\\Users\\SpencerFields\\signing. Store password = key password, held in
Windows Credential Manager (never printed, never git).

  py packaging/play/setup_upload_keystore.py
"""

from __future__ import annotations

import os
import secrets
import subprocess
import sys
from pathlib import Path

import keyring

SIGNING = Path(r"C:\Users\SpencerFields\signing")
JKS = SIGNING / "IveMoved-Android-upload-keystore.jks"
README = SIGNING / "IveMoved-Android-upload-keystore.README.txt"
SERVICE = "ivemoved-android-upload-keystore"
ACCOUNT = "upload"
KEYTOOL = Path(r"C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe")
DNAME = "CN=Spencer Fields, O=Spencer Fields, L=Poole, ST=Dorset, C=GB"
REPO = Path(__file__).resolve().parents[2]
KEY_PROPERTIES = REPO / "android" / "key.properties"


def password() -> str:
    existing = keyring.get_password(SERVICE, ACCOUNT)
    if existing:
        return existing
    created = secrets.token_urlsafe(24)
    keyring.set_password(SERVICE, ACCOUNT, created)
    return created


def fingerprints(pw: str) -> tuple[str, str]:
    out = subprocess.check_output(
        [
            str(KEYTOOL),
            "-list",
            "-v",
            "-keystore",
            str(JKS),
            "-alias",
            ACCOUNT,
            "-storepass",
            pw,
        ],
        text=True,
        stderr=subprocess.STDOUT,
    )
    sha1 = sha256 = ""
    for line in out.splitlines():
        if line.strip().startswith("SHA1:"):
            sha1 = line.split(":", 1)[1].strip()
        if line.strip().startswith("SHA256:"):
            sha256 = line.split(":", 1)[1].strip()
    return sha1, sha256


def main() -> int:
    if not KEYTOOL.is_file():
        sys.exit(f"keytool missing: {KEYTOOL}")
    SIGNING.mkdir(parents=True, exist_ok=True)
    pw = password()
    created = False
    if not JKS.is_file():
        subprocess.check_call(
            [
                str(KEYTOOL),
                "-genkeypair",
                "-v",
                "-keystore",
                str(JKS),
                "-keyalg",
                "RSA",
                "-keysize",
                "2048",
                "-validity",
                "10000",
                "-alias",
                ACCOUNT,
                "-storepass",
                pw,
                "-keypass",
                pw,
                "-dname",
                DNAME,
            ]
        )
        created = True
    sha1, sha256 = fingerprints(pw)
    KEY_PROPERTIES.write_text(
        "\n".join(
            [
                f"storePassword={pw}",
                f"keyPassword={pw}",
                f"keyAlias={ACCOUNT}",
                f"storeFile={JKS.as_posix()}",
                "",
            ]
        ),
        encoding="utf-8",
    )
    README.write_text(
        "\n".join(
            [
                "I've Moved — Android UPLOAD keystore",
                f"File: {JKS}",
                f"Alias: {ACCOUNT}",
                f"Owner: {DNAME}",
                f"SHA-1:   {sha1}",
                f"SHA-256: {sha256}",
                "",
                "PASSWORD IS NOT WRITTEN HERE.",
                "Store password = key password, held in Windows Credential Manager:",
                f"    service  {SERVICE}",
                f"    account  {ACCOUNT}",
                "Read it with:",
                "    python -c \"import keyring; print(keyring.get_password("
                f"'{SERVICE}','{ACCOUNT}'))\"",
                "",
                "This is the UPLOAD key only. Google holds the app signing key",
                "through Play App Signing.",
                "",
                "sgf36/ive-moved is a PUBLIC repository. Never commit this file,",
                "android/key.properties, or the password.",
                "",
            ]
        ),
        encoding="utf-8",
    )
    print(f"{'created' if created else 'exists'} {JKS}")
    print(f"wrote {KEY_PROPERTIES} (gitignored)")
    print(f"SHA-1 {sha1}")
    print(f"SHA-256 {sha256}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
