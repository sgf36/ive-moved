"""Flag any remaining Flutter default icons in source trees and packages.

A Flutter default tile is a bright white/cyan mark. The I've Moved mark is
dark paper (#09090B) with cream and gold. This is a package audit, not a
source-only glance.

  py packaging/audit_icons.py
"""

from __future__ import annotations

import zipfile
from io import BytesIO
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
FLUTTER = Path(r"C:\src\flutter\packages\flutter_tools\templates")
PAPER = (9, 9, 11)

# Flutter's default is a light rounded square with cyan/blue "F".
# Reject if the image is mostly bright and has a strong blue-cyan peak.
BRIGHT = 180
CYAN_B = 140
CYAN_G = 140


def load(path: Path) -> list[tuple[str, Image.Image]]:
    data = path.read_bytes()
    out: list[tuple[str, Image.Image]] = []
    if path.suffix.lower() == ".ico":
        img = Image.open(BytesIO(data))
        sizes = getattr(img, "n_frames", 1)
        for i in range(sizes):
            img.seek(i)
            frame = img.convert("RGBA")
            out.append((f"{path}#{frame.size[0]}", frame))
        return out
    if path.suffix.lower() == ".icns":
        img = Image.open(BytesIO(data))
        out.append((str(path), img.convert("RGBA")))
        return out
    img = Image.open(BytesIO(data)).convert("RGBA")
    out.append((str(path), img))
    return out


def looks_like_flutter(img: Image.Image) -> str | None:
    rgb = img.convert("RGB")
    # Sample a grid; small icons still have hundreds of pixels.
    w, h = rgb.size
    if w < 8 or h < 8:
        return None
    step = max(1, min(w, h) // 32)
    pixels = [
        rgb.getpixel((x, y))
        for y in range(0, h, step)
        for x in range(0, w, step)
    ]
    n = len(pixels) or 1
    avg = tuple(sum(c[i] for c in pixels) / n for i in range(3))
    bright = sum(1 for r, g, b in pixels if (r + g + b) / 3 >= BRIGHT) / n
    cyan = sum(1 for r, g, b in pixels if b >= CYAN_B and g >= CYAN_G and b > r + 20) / n
    # Flutter's default tile is a *light* rounded square. Dark navy / paper
    # marks with a cyan envelope are the I've Moved graphic, not Flutter.
    if (avg[0] + avg[1] + avg[2]) / 3 < 90:
        return None
    # Dark paper mark: average near PAPER, not bright.
    paperish = abs(avg[0] - PAPER[0]) < 40 and abs(avg[1] - PAPER[1]) < 40
    if cyan >= 0.08 and bright >= 0.25:
        return f"flutter-like cyan/bright avg={tuple(round(x) for x in avg)} bright={bright:.2f} cyan={cyan:.2f}"
    if bright >= 0.55 and avg[2] > avg[0] + 15:
        return f"bright-blue avg={tuple(round(x) for x in avg)} bright={bright:.2f}"
    if paperish or avg[0] + avg[1] + avg[2] < 220:
        return None
    # White rounded-square with any logo still fails 10.1.1.11 if it is the template.
    if bright >= 0.6 and avg[0] > 180 and avg[1] > 180:
        return f"default-light-tile avg={tuple(round(x) for x in avg)} bright={bright:.2f}"
    return None


def scan_files(paths: list[Path], label: str) -> list[str]:
    hits = []
    scanned = 0
    for path in paths:
        if not path.is_file():
            continue
        if path.suffix.lower() not in {".png", ".ico", ".icns", ".jpg", ".jpeg"}:
            continue
        scanned += 1
        try:
            frames = load(path)
        except Exception as e:
            hits.append(f"UNREAD {path}: {e}")
            continue
        for name, img in frames:
            why = looks_like_flutter(img)
            if why:
                hits.append(f"{name}  {img.size}  {why}")
    print(f"== {label}  scanned {scanned}  flags {len(hits)} ==")
    for h in hits:
        print("  FAIL", h)
    if not hits:
        print("  clean")
    return hits


def scan_zip(zip_path: Path, label: str) -> list[str]:
    hits = []
    scanned = 0
    if not zip_path.is_file():
        print(f"== {label}  MISSING {zip_path} ==")
        return [f"missing {zip_path}"]
    with zipfile.ZipFile(zip_path) as zf:
        for info in zf.infolist():
            name = info.filename
            lower = name.lower()
            if not lower.endswith((".png", ".ico", ".icns", ".jpg", ".jpeg")):
                continue
            scanned += 1
            try:
                img = Image.open(BytesIO(zf.read(info))).convert("RGBA")
            except Exception as e:
                hits.append(f"UNREAD {name}: {e}")
                continue
            why = looks_like_flutter(img)
            if why:
                hits.append(f"{name}  {img.size}  {why}")
    print(f"== {label}  scanned {scanned}  flags {len(hits)} ==")
    for h in hits:
        print("  FAIL", h)
    if not hits:
        print("  clean")
    return hits


def main() -> int:
    trees = {
        "windows resources": list((ROOT / "windows" / "runner" / "resources").glob("*")),
        "macos appiconset": list(
            (ROOT / "macos" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset").glob("*.png")
        ),
        "ios appiconset": list(
            (ROOT / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset").glob("*.png")
        ),
        "ios launch": list(
            (ROOT / "ios" / "Runner" / "Assets.xcassets" / "LaunchImage.imageset").glob("*.png")
        ),
        "android mipmap": list((ROOT / "android").rglob("ic_launcher*.png")),
        "store logos": [
            ROOT / "packaging" / "store_app" / "store_logo_300.png",
            ROOT / "packaging" / "store_addon" / "addon-icon-300.png",
            ROOT / "packaging" / "store_app" / "app_icon_master.png",
        ],
    }
    all_hits: list[str] = []
    for label, files in trees.items():
        all_hits.extend(scan_files(files, label))

    msix = ROOT / "packaging" / "store_app" / "IveMoved.msix"
    all_hits.extend(scan_zip(msix, "MSIX IveMoved.msix"))

    mas = ROOT / "packaging" / "mas" / "_pkg_check" / "IveMoved.pkg"
    if mas.is_file() and zipfile.is_zipfile(mas):
        all_hits.extend(scan_zip(mas, "MAS IveMoved.pkg"))
    elif mas.is_file():
        print("== MAS pkg  present but not a zip (xar); unpack separately ==")
    else:
        print("== MAS pkg  not on disk yet (download CI artifact or rebuild) ==")

    print()
    print(f"TOTAL FLAGS: {len(all_hits)}")
    return 1 if all_hits else 0


if __name__ == "__main__":
    raise SystemExit(main())
