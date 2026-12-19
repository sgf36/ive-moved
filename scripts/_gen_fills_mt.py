"""Generate {lang}.fill.json via MT with brand/placeholder/product protections."""
from __future__ import annotations

import json
import re
import time
from pathlib import Path

from deep_translator import GoogleTranslator

from _write_fill_helpers import BRAND, BRAND_CURLY, EN, KEEP, expected_keys, write_fill

ROOT = Path(__file__).resolve().parents[1]
I18N = ROOT / "scripts" / "i18n"

LANG_MAP = {
    "it": "it",
    "pt": "pt",
    "nl": "nl",
    "ja": "ja",
    "zh_Hans": "zh-CN",
    "zh_Hant": "zh-TW",
    "ar": "ar",
    "ko": "ko",
    "pl": "pl",
    "ru": "ru",
    "sv": "sv",
    "nb": "no",
    "he": "iw",
}

PROTECT_PHRASES = [
    BRAND,
    BRAND_CURLY,
    "1Password",
    "Bitwarden",
    "LastPass",
    "KeePassXC",
    "Dashlane",
    "Apple Passwords",
    "NordPass",
    "Proton Pass",
    "Keeper",
    "Chrome",
    "Edge",
    "Firefox",
    "Microsoft 365",
    "Microsoft Graph",
    "Outlook Desktop",
    "Outlook",
    "Gmail",
    "OAuth",
    "IMAP",
    "CSV",
    "CLI",
    "Graph",
    "BW_SESSION",
    "IM_KEEPASSXC_DB",
    "IM_KEEPASSXC_PASSWORD",
    "bw unlock --raw",
    "bw unlock",
    "lpass login",
    "np unlock",
    "pass-cli auth",
    "keeper login",
    "Approval required",
    "iCloud Mail",
    "Yahoo Mail",
    "AOL Mail",
    "Zoho Mail",
    "Fastmail",
    "GMX / Mail.com",
    "Mail.com",
    "GMX",
    ".kdbx",
    "credentials.csv",
    "title,url,username,password",
]
PROTECT_PHRASES_SORTED = sorted(set(PROTECT_PHRASES), key=len, reverse=True)
PH_RE = re.compile(r"\{[a-zA-Z_]+\}")
SEP = " <<<>>> "


def protect(text: str) -> tuple[str, dict[str, str]]:
    mapping: dict[str, str] = {}
    out = text
    for i, m in enumerate(PH_RE.findall(text)):
        token = f"ZZPH{i}ZZ"
        mapping[token] = m
        out = out.replace(m, token, 1)
    for i, phrase in enumerate(PROTECT_PHRASES_SORTED):
        if phrase not in out:
            continue
        token = f"ZZTK{i}ZZ"
        mapping[token] = phrase
        out = out.replace(phrase, token)
    return out, mapping


def unprotect(text: str, mapping: dict[str, str]) -> str:
    out = text
    for token, value in sorted(mapping.items(), key=lambda kv: len(kv[0]), reverse=True):
        loose = re.compile(re.escape(token).replace("ZZ", r"Z\s*Z"), re.I)
        out = loose.sub(value, out)
        out = out.replace(token, value)
    out = out.replace(BRAND_CURLY, BRAND)
    return out


def fix_placeholders(src: str, dst: str) -> str:
    if PH_RE.findall(src) == PH_RE.findall(dst):
        return dst
    for ph in PH_RE.findall(src):
        name = ph[1:-1]
        dst = re.sub(r"\{\s*" + re.escape(name) + r"\s*\}", ph, dst)
    if PH_RE.findall(src) == PH_RE.findall(dst):
        return dst
    en_ph = PH_RE.findall(src)
    got_ph = PH_RE.findall(dst)
    if len(en_ph) == len(got_ph):
        for a, b in zip(got_ph, en_ph):
            dst = dst.replace(a, b, 1)
        return dst
    raise SystemExit(f"placeholder loss:\nSRC {src!r}\nDST {dst!r}")


def translate_batch(translator: GoogleTranslator, texts: list[str]) -> list[str]:
    """Translate a list of unprotected English strings; returns restored strings."""
    protected_list = []
    maps = []
    for t in texts:
        if t == "title,url,username,password":
            protected_list.append(t)
            maps.append({})
            continue
        p, m = protect(t)
        protected_list.append(p)
        maps.append(m)

    # Batch into ~4000-char payloads separated by SEP
    results = [""] * len(texts)
    i = 0
    while i < len(protected_list):
        chunk_idx = []
        chunk_parts = []
        size = 0
        while i < len(protected_list):
            part = protected_list[i]
            add = len(part) + len(SEP)
            if chunk_parts and size + add > 4200:
                break
            chunk_idx.append(i)
            chunk_parts.append(part)
            size += add
            i += 1
        blob = SEP.join(chunk_parts)
        translated = None
        for attempt in range(6):
            try:
                translated = translator.translate(blob)
                break
            except Exception as e:
                time.sleep(1.2 * (attempt + 1))
                if attempt == 5:
                    raise SystemExit(f"MT failed: {e}") from e
        # If separator was mangled, fall back to one-by-one for this chunk
        pieces = translated.split(SEP) if translated is not None else []
        if len(pieces) != len(chunk_parts):
            # try alternate spacing
            pieces = re.split(r"\s*<<<>>>\s*", translated or "")
        if len(pieces) != len(chunk_parts):
            print(f"  batch split failed ({len(pieces)}/{len(chunk_parts)}); one-by-one")
            for j in chunk_idx:
                raw = protected_list[j]
                if raw == "title,url,username,password":
                    results[j] = raw
                    continue
                for attempt in range(6):
                    try:
                        one = translator.translate(raw)
                        break
                    except Exception:
                        time.sleep(1.2 * (attempt + 1))
                        one = raw
                results[j] = fix_placeholders(texts[j], unprotect(one, maps[j]))
                time.sleep(0.08)
            continue
        for local_n, j in enumerate(chunk_idx):
            if texts[j] == "title,url,username,password":
                results[j] = texts[j]
            else:
                results[j] = fix_placeholders(texts[j], unprotect(pieces[local_n], maps[j]))
        time.sleep(0.15)
    return results


def load_partial(lang: str) -> dict[str, str]:
    path = I18N / f"{lang}.partial.json"
    if not path.exists():
        return {}
    return json.loads(path.read_text(encoding="utf-8"))


def gen_lang(lang: str) -> None:
    code = LANG_MAP[lang]
    translator = GoogleTranslator(source="en", target=code)
    keys = expected_keys()
    partial = load_partial(lang)
    fill: dict[str, str] = {}
    need_keys: list[str] = []
    need_texts: list[str] = []

    # Prefer translating everything for fill completeness; reuse partial only when
    # it already has brand + placeholders correct (saves MT for short UI labels).
    for k in keys:
        en_v = EN[k]
        if k in partial:
            pv = partial[k]
            ok_ph = PH_RE.findall(en_v) == PH_RE.findall(pv)
            ok_brand = not (
                (BRAND in en_v or BRAND_CURLY in en_v)
                and BRAND not in pv
                and BRAND_CURLY not in pv
            )
            # Reuse short partials that look fine; still MT long bodies for consistency
            if ok_ph and ok_brand and len(en_v) < 80 and pv != en_v:
                fill[k] = pv.replace(BRAND_CURLY, BRAND)
                continue
        need_keys.append(k)
        need_texts.append(en_v)

    print(f"=== {lang} ({code}): reuse {len(fill)}, MT {len(need_keys)} ===")
    if need_texts:
        translated = translate_batch(translator, need_texts)
        for k, v in zip(need_keys, translated):
            fill[k] = v

    # European Portuguese light post-edits (Google pt leans BR)
    if lang == "pt":
        repl = {
            "você": "tu",  # too aggressive globally — skip
        }
        # Prefer European spelling for a few high-frequency words
        soft = [
            ("arquivo", "ficheiro"),
            ("Arquivo", "Ficheiro"),
            ("senha", "palavra-passe"),
            ("Senha", "Palavra-passe"),
            ("usuário", "utilizador"),
            ("Usuário", "Utilizador"),
            ("conexão", "ligação"),
            ("Conexão", "Ligação"),
            ("conectado", "ligado"),
            ("Conectado", "Ligado"),
            ("conectar", "ligar"),
            ("Conectar", "Ligar"),
            ("desconectar", "desligar"),
            ("Desconectar", "Desligar"),
            ("aplicativo", "aplicação"),
            ("Aplicativo", "Aplicação"),
            ("celular", "telemóvel"),
        ]
        for k, v in list(fill.items()):
            nv = v
            for a, b in soft:
                nv = nv.replace(a, b)
            fill[k] = nv

    write_fill(lang, fill)


def main() -> None:
    import sys

    langs = sys.argv[1:] or list(LANG_MAP)
    for lang in langs:
        if lang not in LANG_MAP:
            raise SystemExit(f"unknown lang {lang}")
        dest = I18N / f"{lang}.fill.json"
        if dest.exists():
            data = json.loads(dest.read_text(encoding="utf-8"))
            if set(data) == set(expected_keys()):
                print(f"skip {lang}: already complete ({len(data)})")
                continue
        gen_lang(lang)


if __name__ == "__main__":
    main()
