"""Capture several Store screenshots per locale (IM_FORCE_LOCALE + IM_SCREENSHOT_STAGE).

Stages: start, run, account, mailbox, purchase.
Writes packaging/store_app/screenshots/{pack}/{stage}.png
"""
from __future__ import annotations

import importlib.util
import os
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HELPER = Path(__file__).resolve().parent / "capture_all_locale_screenshots.py"
OUT_DIR = Path(__file__).resolve().parent / "store_app" / "screenshots"
MAS_DIR = Path(__file__).resolve().parent / "mas" / "screenshots"
LISTINGS = Path(__file__).resolve().parent / "store_app" / "listings.json"
MAS_LISTINGS = Path(__file__).resolve().parent / "mas" / "listings.json"
FIXTURE_DIR = Path(__file__).resolve().parent / "store_fixture"
EXE = ROOT / "build/windows/x64/runner/Release/ive_moved.exe"

STAGES = ("start", "setup", "run", "people", "account", "mailbox", "purchase")


def _load_helper():
    spec = importlib.util.spec_from_file_location("cap_all", HELPER)
    if spec is None or spec.loader is None:
        raise SystemExit(f"Cannot load {HELPER}")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def main() -> None:
    cap = _load_helper()
    if not EXE.is_file():
        raise SystemExit(f"Build missing: {EXE}")
    cap.assert_fixture_is_synthetic()
    import json

    listings = json.loads(LISTINGS.read_text(encoding="utf-8"))["listings"]
    packs: dict[str, str] = {}
    for pc_code, entry in listings.items():
        packs[entry["packKey"]] = pc_code

    only = sys.argv[1:]  # optional pack keys
    if only:
        packs = {k: v for k, v in packs.items() if k in only}
        if not packs:
            raise SystemExit(f"No matching packs in {only}")

    manifest: dict = {}
    failed: list[str] = []
    for pack, pc_code in sorted(packs.items()):
        pack_dir = OUT_DIR / pack
        pack_dir.mkdir(parents=True, exist_ok=True)
        pack_meta = {"partnerCenterLocale": pc_code, "stages": {}}
        for stage in STAGES:
            dest = pack_dir / f"{stage}.png"
            print(f"capture {pack}/{stage}...", flush=True)
            env = os.environ.copy()
            env["IM_FORCE_LOCALE"] = pack
            env["IM_SCREENSHOT_STAGE"] = stage
            env["IM_STORE_DIR"] = str(FIXTURE_DIR)
            proc = subprocess.Popen([str(EXE)], cwd=str(EXE.parent), env=env)
            try:
                hwnd = cap.wait_for_window(proc.pid)
                cap.capture(hwnd, dest)
                # Solid-color loading frames compress to a few KB; wait for UI.
                for _ in range(6):
                    if dest.stat().st_size >= 30_000:
                        break
                    time.sleep(0.6)
                    cap.capture(hwnd, dest)
                if dest.stat().st_size < 30_000:
                    raise RuntimeError(
                        f"capture still empty for {pack}/{stage}: "
                        f"{dest.stat().st_size} bytes"
                    )
                pack_meta["stages"][stage] = {
                    "file": str(dest.relative_to(OUT_DIR.parent)),
                    "bytes": dest.stat().st_size,
                }
                print(f"  saved {dest} {dest.stat().st_size}", flush=True)
            except Exception as exc:
                failed.append(f"{pack}/{stage}: {exc}")
                print(f"  FAIL {pack}/{stage}: {exc}", flush=True)
            finally:
                proc.terminate()
                try:
                    proc.wait(timeout=5)
                except Exception:
                    proc.kill()
            time.sleep(0.4)
        # Compatibility: listing scripts that still look for screenshots/{pack}.png
        run_shot = pack_dir / "run.png"
        if run_shot.is_file():
            (OUT_DIR / f"{pack}.png").write_bytes(run_shot.read_bytes())
        manifest[pack] = pack_meta
        (OUT_DIR / "manifest.json").write_text(
            json.dumps(manifest, indent=2) + "\n", encoding="utf-8"
        )

    mas_listings = json.loads(MAS_LISTINGS.read_text(encoding="utf-8"))["listings"]
    for mas_code, entry in mas_listings.items():
        pack = entry["packKey"]
        src_dir = OUT_DIR / pack
        if not src_dir.is_dir():
            continue
        dest_dir = MAS_DIR / mas_code
        dest_dir.mkdir(parents=True, exist_ok=True)
        for stage in STAGES:
            src = src_dir / f"{stage}.png"
            if src.is_file():
                (dest_dir / f"{stage}.png").write_bytes(src.read_bytes())
        run = src_dir / "run.png"
        if run.is_file():
            (MAS_DIR / f"{mas_code}.png").write_bytes(run.read_bytes())

    (OUT_DIR / "manifest.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8"
    )
    print(f"Done: {len(manifest)} locales × {len(STAGES)} stages")
    if failed:
        raise SystemExit("Failed captures:\n  " + "\n  ".join(failed))


if __name__ == "__main__":
    main()
