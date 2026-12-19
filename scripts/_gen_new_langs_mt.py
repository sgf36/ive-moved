"""Generate complete packs for new Material locales via translate.googleapis.com.

Writes {lang}.fill.json then merges to {lang}.json (KEEP product names English).
"""
from __future__ import annotations

import json
import re
import time
import urllib.parse
import urllib.request
from pathlib import Path

from _write_fill_helpers import BRAND, BRAND_CURLY, EN, KEEP, expected_keys, write_fill
from merge_i18n import merge

ROOT = Path(__file__).resolve().parents[1]
I18N = ROOT / "scripts" / "i18n"

# Our pack code -> Google tl=
LANG_MAP = {
    "da": "da",
    "fi": "fi",
    "cs": "cs",
    "hu": "hu",
    "ro": "ro",
    "el": "el",
    "tr": "tr",
    "uk": "uk",
    "th": "th",
    "vi": "vi",
    "id": "id",
    "hi": "hi",
    "sk": "sk",
    "bg": "bg",
    "hr": "hr",
    "lt": "lt",
    "ms": "ms",
    "fa": "fa",
    "et": "et",
    "lv": "lv",
    "sl": "sl",
    "ca": "ca",
    "ur": "ur",
    "bn": "bn",
    # Filipino / Tagalog — Google Translate uses tl
    "fil": "tl",
    "af": "af",
    "sq": "sq",
    "sw": "sw",
    "gl": "gl",  # Galician
    "eu": "eu",
    "is": "is",
    "cy": "cy",
    "ne": "ne",
    "ta": "ta",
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

# Keys that must stay identical to English (beyond vault KEEP names).
STAY_ENGLISH = {
    "csvHint",
    "vaultLinkCsvShort",
    "vaultLinkDetailAccount",
    "vaultLinkDetailBwSession",
    "fastmailMailbox",
    "gmxMailbox",
}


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
        # MT sometimes drops a trailing ZZ (ZZPH1ZZ → ZZPH1).
        if token.startswith("ZZPH") and token.endswith("ZZ"):
            stub = token[:-2]
            out = re.sub(re.escape(stub) + r"(?:ZZ)?", value, out, flags=re.I)
        if token.startswith("ZZTK") and token.endswith("ZZ"):
            stub = token[:-2]
            out = re.sub(re.escape(stub) + r"(?:ZZ)?", value, out, flags=re.I)
    # Strip any leftover protect tokens.
    out = re.sub(r"ZZ(?:PH|TK)\d+ZZ?", "", out)
    out = out.replace(BRAND_CURLY, BRAND)
    return out


def fix_placeholders(src: str, dst: str) -> str:
    dst = re.sub(r"ZZ(?:PH|TK)\d+ZZ?", "", dst)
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
    # If MT dropped a trailing placeholder, append missing ones in order.
    missing = [ph for ph in en_ph if ph not in PH_RE.findall(dst)]
    if missing and len(PH_RE.findall(dst)) + len(missing) == len(en_ph):
        dst = dst.rstrip(" .") + "".join(missing)
        if src.rstrip().endswith("."):
            dst = dst.rstrip(".") + "."
        if PH_RE.findall(src) == PH_RE.findall(dst) or sorted(
            PH_RE.findall(src)
        ) == sorted(PH_RE.findall(dst)):
            return dst
    raise SystemExit(f"placeholder loss:\nSRC {src!r}\nDST {dst!r}")


def gtx_translate(text: str, tl: str) -> str:
    q = urllib.parse.urlencode(
        {"client": "gtx", "sl": "en", "tl": tl, "dt": "t", "q": text}
    )
    url = "https://translate.googleapis.com/translate_a/single?" + q
    last_err: Exception | None = None
    for attempt in range(8):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "I'veMoved-i18n/1.0"})
            with urllib.request.urlopen(req, timeout=30) as r:
                data = json.loads(r.read().decode())
            return "".join(part[0] for part in data[0] if part and part[0])
        except Exception as e:  # noqa: BLE001
            last_err = e
            time.sleep(1.5 * (attempt + 1))
    raise SystemExit(f"gtx failed for {tl}: {last_err}")


def translate_batch(tl: str, texts: list[str]) -> list[str]:
    protected_list: list[str] = []
    maps: list[dict[str, str]] = []
    for t in texts:
        if t == "title,url,username,password":
            protected_list.append(t)
            maps.append({})
            continue
        p, m = protect(t)
        protected_list.append(p)
        maps.append(m)

    results = [""] * len(texts)
    i = 0
    while i < len(protected_list):
        chunk_idx: list[int] = []
        chunk_parts: list[str] = []
        size = 0
        while i < len(protected_list):
            part = protected_list[i]
            add = len(part) + len(SEP)
            if chunk_parts and size + add > 3800:
                break
            chunk_idx.append(i)
            chunk_parts.append(part)
            size += add
            i += 1
        blob = SEP.join(chunk_parts)
        translated = gtx_translate(blob, tl)
        pieces = translated.split(SEP)
        if len(pieces) != len(chunk_parts):
            pieces = re.split(r"\s*<<<>>>\s*", translated)
        if len(pieces) != len(chunk_parts):
            print(f"  batch split failed ({len(pieces)}/{len(chunk_parts)}); one-by-one")
            for j in chunk_idx:
                raw = protected_list[j]
                if raw == "title,url,username,password":
                    results[j] = raw
                    continue
                one = gtx_translate(raw, tl)
                results[j] = fix_placeholders(texts[j], unprotect(one, maps[j]))
                time.sleep(0.2)
            continue
        for local_n, j in enumerate(chunk_idx):
            if texts[j] == "title,url,username,password":
                results[j] = texts[j]
            else:
                results[j] = fix_placeholders(
                    texts[j], unprotect(pieces[local_n], maps[j])
                )
        time.sleep(0.35)
    return results


def gen_lang(lang: str) -> None:
    tl = LANG_MAP[lang]
    keys = expected_keys()
    need_keys: list[str] = []
    need_texts: list[str] = []
    fill: dict[str, str] = {}
    for k in keys:
        en_v = EN[k]
        if k in STAY_ENGLISH:
            fill[k] = en_v
            continue
        need_keys.append(k)
        need_texts.append(en_v)
    print(f"=== {lang} ({tl}): MT {len(need_keys)}, stay-en {len(fill)} ===")
    translated = translate_batch(tl, need_texts)
    for k, v in zip(need_keys, translated):
        # Force brand back if English had it
        en_v = EN[k]
        if (BRAND in en_v or BRAND_CURLY in en_v) and BRAND not in v and BRAND_CURLY not in v:
            v = v + f" ({BRAND})" if BRAND not in v else v
            # Prefer injecting brand token restoration — if still missing, fail loudly later
        fill[k] = v.replace(BRAND_CURLY, BRAND)
    write_fill(lang, fill)
    merge(lang)


def main() -> None:
    import sys

    langs = sys.argv[1:] or list(LANG_MAP)
    for lang in langs:
        if lang not in LANG_MAP:
            raise SystemExit(f"unknown lang {lang}")
        dest = I18N / f"{lang}.json"
        if dest.exists():
            data = json.loads(dest.read_text(encoding="utf-8"))
            if set(data) == set(EN):
                # Still check for English leftovers outside stay/keep
                leftovers = [
                    k
                    for k, v in data.items()
                    if k not in KEEP
                    and k not in STAY_ENGLISH
                    and v == EN[k]
                ]
                if not leftovers:
                    print(f"skip {lang}: complete, no leftovers")
                    continue
                print(f"re-do {lang}: {len(leftovers)} English leftovers")
        gen_lang(lang)


if __name__ == "__main__":
    main()
