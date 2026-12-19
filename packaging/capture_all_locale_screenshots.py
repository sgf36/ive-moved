"""Capture one Desktop screenshot per app locale (localized UI via IM_FORCE_LOCALE).

Requires a release build that reads IM_FORCE_LOCALE (see lib/main.dart).
Writes packaging/store_app/screenshots/{packKey}.png and a manifest.
"""

from __future__ import annotations

import ctypes
import json
import os
import subprocess
import time
from ctypes import wintypes
from pathlib import Path

from PIL import Image

ctypes.windll.shcore.SetProcessDpiAwareness(2)

user32 = ctypes.windll.user32
gdi32 = ctypes.windll.gdi32

ROOT = Path(__file__).resolve().parents[1]
EXE = ROOT / "build/windows/x64/runner/Release/ive_moved.exe"
OUT_DIR = Path(__file__).resolve().parent / "store_app" / "screenshots"
LISTINGS = Path(__file__).resolve().parent / "store_app" / "listings.json"
FIXTURE_DIR = Path(__file__).resolve().parent / "store_fixture"
FIXTURE_MOVES = FIXTURE_DIR / "moves.json"
PW_RENDERFULLCONTENT = 2


def assert_fixture_is_synthetic() -> None:
    """Refuse to capture against real profile data."""
    if not FIXTURE_MOVES.is_file():
        raise SystemExit(f"Missing synthetic fixture: {FIXTURE_MOVES}")
    data = json.loads(FIXTURE_MOVES.read_text(encoding="utf-8"))
    for move in data.get("moves") or []:
        for key in ("oldEmail", "newEmail"):
            email = str(move.get(key, "")).lower()
            if not email.endswith(".example"):
                raise SystemExit(
                    f"Fixture {key} must use a .example address, got {email!r}"
                )
        for acc in move.get("accounts") or []:
            user = str(acc.get("username", "")).lower()
            if user and not user.endswith(".example"):
                raise SystemExit(
                    f"Fixture account username must use .example, got {user!r}"
                )


class BITMAPINFOHEADER(ctypes.Structure):
    _fields_ = [
        ("biSize", wintypes.DWORD),
        ("biWidth", wintypes.LONG),
        ("biHeight", wintypes.LONG),
        ("biPlanes", wintypes.WORD),
        ("biBitCount", wintypes.WORD),
        ("biCompression", wintypes.DWORD),
        ("biSizeImage", wintypes.DWORD),
        ("biXPelsPerMeter", wintypes.LONG),
        ("biYPelsPerMeter", wintypes.LONG),
        ("biClrUsed", wintypes.DWORD),
        ("biClrImportant", wintypes.DWORD),
    ]


def window_size(hwnd: int) -> tuple[int, int]:
    rect = wintypes.RECT()
    user32.GetWindowRect(hwnd, ctypes.byref(rect))
    return rect.right - rect.left, rect.bottom - rect.top


def find_hwnd(pid: int | None = None) -> int:
    EnumWindowsProc = ctypes.WINFUNCTYPE(ctypes.c_bool, wintypes.HWND, wintypes.LPARAM)
    found: list[int] = []

    def foreach(hwnd, _lparam):
        if not user32.IsWindowVisible(hwnd):
            return True
        if pid is not None:
            proc_id = wintypes.DWORD()
            user32.GetWindowThreadProcessId(hwnd, ctypes.byref(proc_id))
            if proc_id.value != pid:
                return True
        cls = ctypes.create_unicode_buffer(256)
        user32.GetClassNameW(hwnd, cls, 256)
        if cls.value != "FLUTTER_RUNNER_WIN32_WINDOW":
            return True
        length = user32.GetWindowTextLengthW(hwnd)
        if not length:
            return True
        buf = ctypes.create_unicode_buffer(length + 1)
        user32.GetWindowTextW(hwnd, buf, length + 1)
        if "Moved" in buf.value:
            found.append(hwnd)
        return True

    user32.EnumWindows(EnumWindowsProc(foreach), 0)
    if not found:
        raise RuntimeError("I've Moved window not found")
    return found[0]


def wait_for_window(pid: int, timeout: float = 20.0) -> int:
    """Wait until this process's window is visible and large enough to capture."""
    deadline = time.time() + timeout
    last = "window not found"
    while time.time() < deadline:
        try:
            hwnd = find_hwnd(pid)
        except RuntimeError as exc:
            last = str(exc)
            time.sleep(0.2)
            continue
        w, h = window_size(hwnd)
        if w >= 1000 and h >= 700:
            time.sleep(0.8)
            w2, h2 = window_size(hwnd)
            if w2 >= 1000 and h2 >= 700:
                return hwnd
            last = f"window shrank to {w2}x{h2}"
        else:
            last = f"window still {w}x{h}"
        time.sleep(0.2)
    raise RuntimeError(f"window not ready: {last}")


def capture(hwnd: int, dest: Path) -> None:
    user32.SetForegroundWindow(hwnd)
    time.sleep(0.8)
    w, h = window_size(hwnd)
    if w < 1000 or h < 700:
        raise RuntimeError(f"window too small to capture: {w}x{h}")
    hdc = user32.GetWindowDC(hwnd)
    memdc = gdi32.CreateCompatibleDC(hdc)
    hbmp = gdi32.CreateCompatibleBitmap(hdc, w, h)
    gdi32.SelectObject(memdc, hbmp)
    if not user32.PrintWindow(hwnd, memdc, PW_RENDERFULLCONTENT):
        raise RuntimeError("PrintWindow failed")
    bmi = BITMAPINFOHEADER()
    bmi.biSize = ctypes.sizeof(BITMAPINFOHEADER)
    bmi.biWidth = w
    bmi.biHeight = -h
    bmi.biPlanes = 1
    bmi.biBitCount = 32
    buf = ctypes.create_string_buffer(w * h * 4)
    gdi32.GetDIBits(memdc, hbmp, 0, h, buf, ctypes.byref(bmi), 0)
    img = Image.frombuffer("RGB", (w, h), buf, "raw", "BGRX", 0, 1)
    if img.width < 1366 or img.height < 768:
        canvas = Image.new("RGB", (1366, 768), (18, 18, 18))
        scale = min(1366 / img.width, 768 / img.height)
        resized = img.resize(
            (max(1, int(img.width * scale)), max(1, int(img.height * scale))),
            Image.Resampling.LANCZOS,
        )
        canvas.paste(
            resized, ((1366 - resized.width) // 2, (768 - resized.height) // 2)
        )
        img = canvas
    dest.parent.mkdir(parents=True, exist_ok=True)
    img.save(dest, "PNG")
    gdi32.DeleteObject(hbmp)
    gdi32.DeleteDC(memdc)
    user32.ReleaseDC(hwnd, hdc)


def main() -> None:
    if not EXE.is_file():
        raise SystemExit(f"Build missing: {EXE}")
    assert_fixture_is_synthetic()
    data = json.loads(LISTINGS.read_text(encoding="utf-8"))
    listings = data["listings"]
    # Unique pack keys (en once even if only en-us in PC file)
    packs: dict[str, str] = {}
    for pc_code, entry in listings.items():
        packs[entry["packKey"]] = pc_code

    manifest = {}
    for pack, pc_code in sorted(packs.items()):
        out = OUT_DIR / f"{pack}.png"
        if out.is_file() and out.stat().st_size > 10_000:
            print(f"skip {pack} (exists)")
            manifest[pack] = {
                "file": str(out.relative_to(OUT_DIR.parent)),
                "partnerCenterLocale": pc_code,
                "bytes": out.stat().st_size,
            }
            continue
        print(f"capture {pack} ({pc_code})...")
        env = os.environ.copy()
        env["IM_FORCE_LOCALE"] = pack
        # Never open %APPDATA%\IveMoved — Store shots must stay synthetic.
        env["IM_STORE_DIR"] = str(FIXTURE_DIR)
        proc = subprocess.Popen([str(EXE)], cwd=str(EXE.parent), env=env)
        try:
            hwnd = wait_for_window(proc.pid)
            capture(hwnd, out)
            manifest[pack] = {
                "file": str(out.relative_to(OUT_DIR.parent)),
                "partnerCenterLocale": pc_code,
                "bytes": out.stat().st_size,
            }
            print(f"  saved {out.name} {out.stat().st_size}")
        finally:
            proc.terminate()
            try:
                proc.wait(timeout=5)
            except Exception:
                proc.kill()
        time.sleep(1)

    # Copy into MAS folder as well (same localized pixels).
    mas_dir = Path(__file__).resolve().parent / "mas" / "screenshots"
    mas_dir.mkdir(parents=True, exist_ok=True)
    mas_listings = json.loads(
        (Path(__file__).resolve().parent / "mas" / "listings.json").read_text(
            encoding="utf-8"
        )
    )["listings"]
    for mas_code, entry in mas_listings.items():
        pack = entry["packKey"]
        src = OUT_DIR / f"{pack}.png"
        if src.is_file():
            dest = mas_dir / f"{mas_code}.png"
            dest.write_bytes(src.read_bytes())

    (OUT_DIR / "manifest.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8"
    )
    print(f"Done: {len(manifest)} screenshots")


if __name__ == "__main__":
    main()
