"""Render a unique I've Moved app icon and fan it to every store size.

Dark paper ground, cream envelope, gold arrow leaving it. No Flutter mark.
No pre-rounded corners — Windows, iOS and macOS apply their own mask.

  py packaging/make_app_icon.py
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
PAPER = (9, 9, 11)
INK = (243, 240, 234)
GOLD = (198, 163, 106)
S = 1024
SS = 4
GRID = 100


def _p(v: float, scale: float) -> float:
    return v * scale


def thick_line(d: ImageDraw.ImageDraw, a, b, width: float, fill) -> None:
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    length = (dx * dx + dy * dy) ** 0.5 or 1
    nx, ny = -dy / length * width / 2, dx / length * width / 2
    d.polygon(
        [
            (ax + nx, ay + ny),
            (bx + nx, by + ny),
            (bx - nx, by - ny),
            (ax - nx, ay - ny),
        ],
        fill=fill,
    )
    r = width / 2
    d.ellipse((ax - r, ay - r, ax + r, ay + r), fill=fill)
    d.ellipse((bx - r, by - r, bx + r, by + r), fill=fill)


def draw_mark(d: ImageDraw.ImageDraw, scale: float) -> None:
    """I/M ligature. Gold I-serifs span the M legs so the silhouette is also an envelope."""
    p = lambda v: _p(v, scale)
    w = p(7.2)
    thick_line(d, (p(50), p(18)), (p(50), p(82)), w, INK)
    thick_line(d, (p(20), p(18)), (p(20), p(82)), w, INK)
    thick_line(d, (p(80), p(18)), (p(80), p(82)), w, INK)
    thick_line(d, (p(20), p(18)), (p(50), p(50)), w, INK)
    thick_line(d, (p(80), p(18)), (p(50), p(50)), w, INK)
    thick_line(d, (p(20), p(18)), (p(80), p(18)), w, GOLD)
    thick_line(d, (p(20), p(82)), (p(80), p(82)), w, GOLD)


def master_icon() -> Image.Image:
    img = Image.new("RGB", (S * SS, S * SS), PAPER)
    draw_mark(ImageDraw.Draw(img), S * SS / GRID)
    return img.resize((S, S), Image.LANCZOS)


def save_png(img: Image.Image, path: Path, size: int) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.resize((size, size), Image.LANCZOS).save(path, "PNG")
    print(f"  {path.relative_to(ROOT)}  {size}x{size}")


def save_ico(img: Image.Image, path: Path) -> None:
    sizes = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
    img.save(path, format="ICO", sizes=sizes)
    print(f"  {path.relative_to(ROOT)}  ico {sizes[-1][0]}")


def main() -> int:
    img = master_icon()
    win = ROOT / "windows" / "runner" / "resources"
    save_png(img, win / "app_icon.png", 1024)
    save_png(img, win / "store_logo_300.png", 300)
    save_ico(img, win / "app_icon.ico")
    save_png(img, ROOT / "packaging" / "store_app" / "store_logo_300.png", 300)
    save_png(img, ROOT / "packaging" / "store_addon" / "addon-icon-300.png", 300)

    mac = ROOT / "macos" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
    for size in (16, 32, 64, 128, 256, 512, 1024):
        save_png(img, mac / f"app_icon_{size}.png", size)

    ios = ROOT / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
    ios_files = {
        "Icon-App-20x20@1x.png": 20,
        "Icon-App-20x20@2x.png": 40,
        "Icon-App-20x20@3x.png": 60,
        "Icon-App-29x29@1x.png": 29,
        "Icon-App-29x29@2x.png": 58,
        "Icon-App-29x29@3x.png": 87,
        "Icon-App-40x40@1x.png": 40,
        "Icon-App-40x40@2x.png": 80,
        "Icon-App-40x40@3x.png": 120,
        "Icon-App-60x60@2x.png": 120,
        "Icon-App-60x60@3x.png": 180,
        "Icon-App-76x76@1x.png": 76,
        "Icon-App-76x76@2x.png": 152,
        "Icon-App-83.5x83.5@2x.png": 167,
        "Icon-App-1024x1024@1x.png": 1024,
    }
    for name, size in ios_files.items():
        save_png(img, ios / name, size)

    android = ROOT / "android" / "app" / "src" / "main" / "res"
    for folder, size in (
        ("mipmap-mdpi", 48),
        ("mipmap-hdpi", 72),
        ("mipmap-xhdpi", 96),
        ("mipmap-xxhdpi", 144),
        ("mipmap-xxxhdpi", 192),
    ):
        save_png(img, android / folder / "ic_launcher.png", size)

    preview = ROOT / "packaging" / "store_app" / "icon_preview_44.png"
    save_png(img, preview, 44)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
