"""Fan the laptop+envelope+quill mark to every store size.

Graphic only — no wordmark, no 'SINCE 2026'. Source is
packaging/store_app/app_icon_master.png (already cropped).
No pre-rounded corners; Windows, iOS and macOS apply their own mask.

  py packaging/make_app_icon.py
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
MASTER = ROOT / "packaging" / "store_app" / "app_icon_master.png"
S = 1024


def master_icon() -> Image.Image:
    if not MASTER.is_file():
        raise SystemExit(f"Missing graphic master: {MASTER}")
    return Image.open(MASTER).convert("RGB")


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

    save_png(img, ROOT / "packaging" / "store_app" / "icon_preview_44.png", 44)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
