"""Publish the I've Moved site to the Bluehost cPanel host.

This is a real API client, not a browser workaround. It authenticates with a
cPanel API token, so it needs no logged-in session and no human at a keyboard.

    python deploy.py index.html
    python deploy.py --all
    python deploy.py index.html --dry-run

**The token is never written into any file here.** It lives in
the operating system credential store, under service `cpanel-easypost-site`,
account `spencgh6`. Set it once:

    python -c "import keyring; keyring.set_password('cpanel-easypost-site','spencgh6','<token>')"

or export `CPANEL_API_TOKEN`, which takes precedence and is the route CI would
use. Create or revoke tokens in cPanel under Security -> Manage API Tokens.

Every upload is verified by reading the file back and comparing it to what was
sent. Static files are read back over HTTPS, because the File Manager listing
shows what is on disk and not what the web server actually serves; those can
differ, and only the second one matters. Files the server *executes* are read
back over the API instead — see `_verify_over_api`.

PROVENANCE
----------
ADAPTED from EasyPost-Desktop-App/packaging/deploy_site.py, which is the proven
client for this host. Only the three paths differ -- source directory, remote
document root and public base. Everything else is kept verbatim on purpose:
the read-back verification and the three failure modes it defends against
(UAPI answering 200 on failure, the host serving no charset so a correct file
reads back as mojibake, and save_file_content shifting whitespace between tags)
are properties of the host, not of the site.

Nested names such as badges/x.svg, shots/x.png and es/index.html are published
into their directory, which is created first through the legacy API2 -- UAPI on
this host has no mkdir at all. --all walks the tree (locale folders, badges/,
shots/) and skips build machinery under i18n/ plus NEVER_PUBLISH names.

One token covers the whole hosting account, so the same credential reaches this
subdomain with nothing new to set up. Keyring service `cpanel-easypost-site`,
account `spencgh6`; CPANEL_API_TOKEN overrides. NEVER commit the token: it
grants full file-manager access to every domain on the account.
"""

from __future__ import annotations

import argparse
import os
import sys
from pathlib import Path

import requests

try:
    import keyring
except ImportError:  # keyring is in requirements.txt, but do not hard-fail
    keyring = None

SITE_DIR = Path(__file__).resolve().parent

HOST = "https://box5192.bluehost.com:2083"
REMOTE_DIR = "/home2/spencgh6/ivemoved.spencerfields.com"
CPANEL_USER = "spencgh6"
PUBLIC_BASE = "https://ivemoved.spencerfields.com"

KEYRING_SERVICE = "cpanel-easypost-site"

# Files that are not text. Anything missing from this set is read as UTF-8 and
# sent through save_file_content, a text API that converts charsets -- the first
# real release ZIP crashed the dry run on exactly that on 2026-09-11. This set
# decides only HOW a file travels; the guards below decide WHETHER it may.
# .docx is a ZIP container, so reading it as UTF-8 crashes the dry run (found
# 2026-10-10 publishing the sample CVs for Apple App Review).
BINARY_SUFFIXES = {".ico", ".png", ".jpg", ".jpeg", ".gif", ".webp", ".woff", ".woff2", ".pdf",
                   ".zip", ".dmg", ".msix", ".exe", ".pkg", ".docx", ".mp4"}
# .js is text — leave it out of BINARY_SUFFIXES so save_file_content is used.

# Suffixes the web server runs instead of serving verbatim. A GET on one of
# these returns the script's output, never its source, so the public URL cannot
# verify it. Anything not listed here is assumed to be served as written.
EXECUTED_SUFFIXES = {".php", ".php5", ".php7", ".php8", ".phtml", ".cgi", ".pl"}

# The site directory holds this script as well as the site, because there is no
# separate `site/` subdirectory to hide behind. Publishing the deployer serves
# it to the web as plain text: not a credential leak, since the token is never
# in the file, but it hands out the host name, the document root and the cPanel
# account for free.
NEVER_PUBLISH = {
    "deploy.py",
    "README.md",
    "indexnow-submit.ps1",
    # Machinery, like deploy.py. It lives here so whoever deploys can run it,
    # which is exactly why it must never be swept up by --all.
    "audit_site.py",
    "build_site.py",
    "_probe_stores.py",
    # The failing-case test for the launch-set check in audit_site.py, kept
    # beside the check it proves so the proof outlives a session scratchpad.
    "test_launch_set.py",
}

# Build inputs under site/i18n/ — never publish the translation workspace.
NEVER_PUBLISH_DIRS = {"i18n"}
NEVER_PUBLISH_PREFIXES = ("_",)

# THE LAUNCH HOLD. The download page, the artefacts under downloads/ and the
# update manifest go live together or not at all: a manifest with no ZIP sends
# every direct-download user to a 404 silently, and a ZIP with no page is an
# unlisted binary. The gate for all of them is written once, in download.html's
# hold comment, as what somebody must OBSERVE -- read it there, not here.
#
# Held names are refused on a real run and skipped by --all. --dry-run still
# evaluates them fully -- routing, checksum and unsigned-prefix guards -- so
# launch day is not the first time any of them is exercised.
#
# Launch is this one line.
LAUNCHED = True
LAUNCH_HOLD_FILES = {"download.html", "updates/windows.json"}
LAUNCH_HOLD_DIRS = {"downloads"}


def launch_held(name: str) -> bool:
    if LAUNCHED:
        return False
    posix = Path(name).as_posix()
    parts = Path(posix).parts
    return posix in LAUNCH_HOLD_FILES or (len(parts) > 1 and parts[0] in LAUNCH_HOLD_DIRS)

# An artefact whose name starts with this did not get signed. CI names it so
# deliberately and writes NO checksum beside it, so the missing hash is a
# signal rather than an oversight. Publishing one would hand a stranger an
# unsigned binary from a page that tells them the build is signed.
UNSIGNED_PREFIX = "UNSIGNED-DO-NOT-PUBLISH"

# Binaries a visitor is invited to run. Each must ship with its .sha256 beside
# it: a download page offering a checksum for one platform and not the other
# reads as an oversight on the platform that has none.
NEEDS_CHECKSUM = {".zip", ".dmg", ".msix", ".exe", ".pkg"}


def refuse_unpublishable(names):
    """Stop before upload, not after. Returns a list of reasons."""
    problems = []
    for name in names:
        # A nested name must be guarded on its basename, or
        # downloads/UNSIGNED-DO-NOT-PUBLISH-x.zip would sail past the prefix
        # check simply for living in a directory.
        if Path(name).name.startswith(UNSIGNED_PREFIX) or name.startswith(UNSIGNED_PREFIX):
            problems.append(f"{name}: signing did not run — this must never be published")
        if Path(name).suffix.lower() in NEEDS_CHECKSUM:
            if not (SITE_DIR / f"{name}.sha256").is_file():
                problems.append(f"{name}: no {name}.sha256 beside it — publish the checksum or neither")
    return problems


def ensure_remote_dir(token: str, name: str, dry_run: bool = False) -> str:
    """Create the remote directory a nested name needs, and return the dir path.

    UAPI's Fileman has no directory-creation function on this host -- mkdir,
    create_directory and create_dir are all "not found". API2's Fileman::mkdir
    does exist, which is why this one call does not go through UAPI. Creating a
    directory that already exists is the normal case on every run after the
    first, and API2 reports that as an error rather than a no-op, so "exists" is
    not a failure.
    """
    parent_rel = str(Path(name).parent).replace("\\", "/")
    if parent_rel in (".", ""):
        return REMOTE_DIR
    remote = f"{REMOTE_DIR}/{parent_rel}"
    if dry_run:
        print(f"  would ensure directory  {parent_rel}/")
        return remote
    parts = parent_rel.split("/")
    for depth in range(len(parts)):
        parent = "/".join([REMOTE_DIR] + parts[:depth])
        response = requests.get(
            f"{HOST}/json-api/cpanel",
            headers={"Authorization": f"cpanel {CPANEL_USER}:{token}"},
            params={
                "cpanel_jsonapi_user": CPANEL_USER,
                "cpanel_jsonapi_apiversion": "2",
                "cpanel_jsonapi_module": "Fileman",
                "cpanel_jsonapi_func": "mkdir",
                "path": parent,
                "name": parts[depth],
            },
            timeout=60,
        )
        response.raise_for_status()
        error = str((response.json().get("cpanelresult") or {}).get("error") or "")
        if error and "exist" not in error.lower():
            raise RuntimeError(f"mkdir {parts[depth]}: {error}")
    return remote


def load_token() -> str:
    token = os.environ.get("CPANEL_API_TOKEN")
    if token:
        return token.strip()
    if keyring is not None:
        token = keyring.get_password(KEYRING_SERVICE, CPANEL_USER)
        if token:
            return token.strip()
    sys.exit(
        "No cPanel API token. Set CPANEL_API_TOKEN, or store it under "
        f"keyring service '{KEYRING_SERVICE}' account '{CPANEL_USER}'. "
        "See this file's docstring."
    )


def uapi(token: str, module: str, function: str, **params):
    response = requests.post(
        f"{HOST}/execute/{module}/{function}",
        headers={"Authorization": f"cpanel {CPANEL_USER}:{token}"},
        data=params,
        timeout=120,
    )
    response.raise_for_status()
    payload = response.json()
    # UAPI answers 200 with status=0 on failure, so the HTTP code alone proves
    # nothing about whether the write happened.
    if not payload.get("status"):
        raise RuntimeError(f"{module}::{function} failed: {payload.get('errors')}")
    return payload.get("data")


def upload(token: str, name: str, dry_run: bool = False) -> bool:
    local = SITE_DIR / name
    if not local.is_file():
        print(f"  MISSING  {name} — not in site/")
        return False

    # Binary assets cannot go through save_file_content: that endpoint takes a
    # text body and performs a charset conversion, which mangles image bytes.
    # They go up as a multipart upload instead and are verified byte-for-byte.
    if Path(name).suffix.lower() in BINARY_SUFFIXES:
        return _upload_binary(token, name, local, dry_run)

    content = local.read_text(encoding="utf-8")
    if dry_run:
        print(f"  would send  {name}  ({len(content.encode()):,} bytes)")
        return True

    remote_dir = ensure_remote_dir(token, name)
    uapi(
        token,
        "Fileman",
        "save_file_content",
        dir=remote_dir,
        file=Path(name).name,
        content=content,
        from_charset="UTF-8",
        to_charset="UTF-8",
    )

    if Path(name).suffix.lower() in EXECUTED_SUFFIXES:
        ok, read_back = _verify_over_api(token, name, content)
    else:
        ok, read_back = _verify_over_https(name, content)

    # save_file_content collapses whitespace between tags. The page renders
    # identically, so compare with that normalised away rather than chasing a
    # byte count that is expected to shrink.
    # Plain ASCII: this runs in a cp1252 console, which cannot encode an arrow.
    print(f"  {'ok      ' if ok else 'MISMATCH'} {name}  "
          f"sent {len(content.encode()):,} -> {read_back}")
    return ok


def _upload_binary(token: str, name: str, local: Path, dry_run: bool) -> bool:
    """Send an image or font as bytes, then compare the served bytes exactly.

    save_file_content is a text API. Handing it a PNG produces a file that is
    the right length and the wrong content, and the failure only shows up as a
    broken image in a browser, so this path never touches it.
    """
    raw = local.read_bytes()
    if dry_run:
        print(f"  would send  {name}  ({len(raw):,} bytes, binary)")
        return True

    remote_dir = ensure_remote_dir(token, name)
    with local.open("rb") as fh:
        response = requests.post(
            f"{HOST}/execute/Fileman/upload_files",
            headers={"Authorization": f"cpanel {CPANEL_USER}:{token}"},
            data={"dir": remote_dir, "overwrite": 1},
            files={"file-1": (Path(name).name, fh, "application/octet-stream")},
            # Size-scaled: assumes no slower than 250 KB/s, never under 2 minutes.
            timeout=max(120, len(raw) // 250_000),
        )
    response.raise_for_status()
    payload = response.json()
    # upload_files reports per-file success separately from the envelope.
    for entry in (payload.get("data", {}) or {}).get("uploads", []) or []:
        if not entry.get("status"):
            print(f"  REJECTED {name} — {entry.get('reason')}")
            return False

    served = requests.get(
        f"{PUBLIC_BASE}/{name}",
        headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"},
        timeout=max(60, len(raw) // 250_000),
    )
    served.raise_for_status()
    ok = served.content == raw
    print(f"  {'ok      ' if ok else 'MISMATCH'} {name}  "
          f"sent {len(raw):,} -> served {len(served.content):,} (binary)")
    return ok


def _verify_over_https(name: str, content: str) -> tuple[bool, str]:
    """Read a static file back from the public URL, which is what visitors get."""
    # The host's mod_security answers 406 to the default python-requests agent,
    # so the read-back has to look like a browser or it fails on a live file.
    served = requests.get(
        f"{PUBLIC_BASE}/{name}",
        headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"},
        timeout=60,
    )
    served.raise_for_status()
    # The host returns `text/html` with no charset, so requests falls back to
    # ISO-8859-1 and every non-ASCII character decodes to mojibake. Comparing
    # that against the real file reports corruption that is not there. The
    # pages declare UTF-8 in a meta tag, so decode as UTF-8 and say so.
    served.encoding = "utf-8"
    return _equivalent(content, served.text), f"served {len(served.content):,}"


def _verify_over_api(token: str, name: str, content: str) -> tuple[bool, str]:
    """Read an executed file back through the API that wrote it.

    The public URL cannot check these. The server runs the file rather than
    serving it, so the response is whatever the script decided to emit, and a
    good deployment still fails the comparison: `contact.php` 302s to the home
    page on any request that is not a POST, and the host answered 409 outright
    to the read-back after its first deploy. Both describe the running script,
    not the bytes that were written, which are what this check is about.
    """
    stored = uapi(
        token,
        "Fileman",
        "get_file_content",
        dir=REMOTE_DIR,
        file=name,
        from_charset="UTF-8",
        to_charset="UTF-8",
    )["content"]
    return _equivalent(content, stored), f"stored {len(stored.encode()):,}"


def _equivalent(sent: str, remote: str) -> bool:
    # cPanel's save collapses and shifts whitespace between tags, and normalises
    # CRLF to LF, so the read-back is expected to differ slightly either way it
    # is fetched. Compare with all whitespace removed: that still catches a
    # truncated, stale or mis-encoded file, which is what this check exists for.
    return "".join(sent.split()) == "".join(remote.split())


def iter_publishable() -> list[str]:
    """Relative posix paths under site/ that --all may upload."""
    names: list[str] = []
    for path in SITE_DIR.rglob("*"):
        if not path.is_file():
            continue
        rel = path.relative_to(SITE_DIR).as_posix()
        parts = Path(rel).parts
        if parts[0] in NEVER_PUBLISH_DIRS:
            continue
        if Path(rel).name in NEVER_PUBLISH:
            continue
        if Path(rel).name.startswith("."):
            continue
        if any(part.startswith(NEVER_PUBLISH_PREFIXES) for part in parts):
            continue
        if launch_held(rel):
            continue
        names.append(rel)
    return sorted(names)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("files", nargs="*", help="file names inside site/ (may be nested)")
    parser.add_argument("--all", action="store_true", help="every publishable file under site/")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    names = iter_publishable() if args.all else [Path(n).as_posix() for n in args.files]
    if not names:
        parser.error("name at least one file, or pass --all")
    # A name given explicitly is refused too. The guard is about the file, not
    # about which flag reached it -- `python deploy.py deploy.py` published the
    # deployer to the live document root once, and a --all-only filter would
    # not have stopped it.
    refused = sorted({Path(n).name for n in names} & NEVER_PUBLISH)
    refused_dirs = sorted({n for n in names if Path(n).parts and Path(n).parts[0] in NEVER_PUBLISH_DIRS})
    if refused:
        parser.error(f"refusing to publish {refused}")
    if refused_dirs:
        parser.error(f"refusing to publish build inputs: {refused_dirs}")
    for problem in refuse_unpublishable(names):
        print(f"  REFUSED  {problem}")
    if refuse_unpublishable(names):
        parser.error("refusing to publish: see above")
    held = [n for n in names if launch_held(n)]
    if held and not args.dry_run:
        parser.error(f"held for launch, not published: {held} -- see LAUNCHED in deploy.py")
    if held:
        print(f"  HELD FOR LAUNCH -- dry run evaluates them anyway: {held}")

    token = load_token()
    print(f"{PUBLIC_BASE}  ({len(names)} file(s))")
    results = [upload(token, name, args.dry_run) for name in names]

    failed = results.count(False)
    print(f"\n{len(results) - failed} published, {failed} failed"
          f"{' (dry run — nothing sent)' if args.dry_run else ''}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
