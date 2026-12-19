"""Capture only missing pack screenshots against the synthetic fixture."""

from __future__ import annotations

import importlib.util
import json
import os
import subprocess
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(__file__).resolve().parent / "store_app" / "screenshots"
LISTINGS = Path(__file__).resolve().parent / "store_app" / "listings.json"
MAS_LISTINGS = Path(__file__).resolve().parent / "mas" / "listings.json"
MAS_DIR = Path(__file__).resolve().parent / "mas" / "screenshots"
FIXTURE_DIR = Path(__file__).resolve().parent / "store_fixture"
EXE = ROOT / "build/windows/x64/runner/Release/ive_moved.exe"

spec = importlib.util.spec_from_file_location(
    "cap", Path(__file__).resolve().parent / "capture_all_locale_screenshots.py"
)
mod = importlib.util.module_from_spec(spec)
assert spec.loader is not None
spec.loader.exec_module(mod)


def main() -> None:
    mod.assert_fixture_is_synthetic()
    data = json.loads(LISTINGS.read_text(encoding="utf-8"))
    packs: dict[str, str] = {}
    for pc, entry in data["listings"].items():
        packs[entry["packKey"]] = pc

    missing = [p for p in sorted(packs) if not (OUT / f"{p}.png").is_file()]
    print(f"missing {len(missing)}: {missing}")
    for pack in missing:
        out = OUT / f"{pack}.png"
        print(f"capture {pack}...")
        env = os.environ.copy()
        env["IM_FORCE_LOCALE"] = pack
        env["IM_STORE_DIR"] = str(FIXTURE_DIR)
        proc = subprocess.Popen([str(EXE)], cwd=str(EXE.parent), env=env)
        try:
            hwnd = None
            for _ in range(50):
                time.sleep(0.4)
                try:
                    hwnd = mod.find_hwnd()
                    break
                except RuntimeError:
                    continue
            if hwnd is None:
                raise RuntimeError(f"window not found for {pack}")
            time.sleep(1.2)
            mod.capture(hwnd, out)
            print(f"  saved {out.name} {out.stat().st_size}")
        finally:
            proc.terminate()
            try:
                proc.wait(timeout=5)
            except Exception:
                proc.kill()
        time.sleep(0.8)

    MAS_DIR.mkdir(parents=True, exist_ok=True)
    mas = json.loads(MAS_LISTINGS.read_text(encoding="utf-8"))["listings"]
    for mas_code, entry in mas.items():
        src = OUT / f"{entry['packKey']}.png"
        if src.is_file():
            (MAS_DIR / f"{mas_code}.png").write_bytes(src.read_bytes())

    manifest = {}
    for pack, pc in packs.items():
        path = OUT / f"{pack}.png"
        if path.is_file():
            manifest[pack] = {
                "file": f"screenshots/{pack}.png",
                "partnerCenterLocale": pc,
                "bytes": path.stat().st_size,
            }
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "manifest.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8"
    )
    print(
        f"Done: {len(manifest)} screenshots, "
        f"MAS copies={len(list(MAS_DIR.glob('*.png')))}"
    )


if __name__ == "__main__":
    main()
