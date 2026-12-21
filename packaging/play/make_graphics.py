"""Build Play listing graphics and Android launcher icons from the master icon.

Play icon: 512×512 32-bit PNG with alpha.
Feature graphic: 1024×500 24-bit PNG, no alpha.
Adaptive foreground keeps the artwork inside the 72/108 safe zone.
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
MASTER = ROOT / "packaging" / "store_app" / "app_icon_master.png"
PLAY = Path(__file__).resolve().parent
GRAPHICS = PLAY / "graphics"
ANDROID_RES = ROOT / "android" / "app" / "src" / "main" / "res"

NAVY = (0, 34, 58)
CREAM = (243, 240, 234)
GOLD = (198, 163, 106)
INK = (9, 9, 11)

LAUNCHER = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}
FOREGROUND = {
    "mipmap-mdpi": 108,
    "mipmap-hdpi": 162,
    "mipmap-xhdpi": 216,
    "mipmap-xxhdpi": 324,
    "mipmap-xxxhdpi": 432,
}


def font(name: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(Path(r"C:\Windows\Fonts") / name), size)


def save_rgb(im: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    im.convert("RGB").save(path, "PNG")


def save_rgba(im: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    im.convert("RGBA").save(path, "PNG")


def play_icon(master: Image.Image) -> None:
    icon = master.convert("RGBA").resize((512, 512), Image.Resampling.LANCZOS)
    save_rgba(icon, GRAPHICS / "icon-512.png")


def launcher_icons(master: Image.Image) -> None:
    rgba = master.convert("RGBA")
    for folder, size in LAUNCHER.items():
        save_rgba(
            rgba.resize((size, size), Image.Resampling.LANCZOS),
            ANDROID_RES / folder / "ic_launcher.png",
        )
    for folder, size in FOREGROUND.items():
        canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        inset = int(size * 18 / 108)
        art = rgba.resize((size - 2 * inset, size - 2 * inset), Image.Resampling.LANCZOS)
        canvas.paste(art, (inset, inset), art)
        save_rgba(canvas, ANDROID_RES / folder / "ic_launcher_foreground.png")


def feature_graphic(shot: Path | None) -> None:
    canvas = Image.new("RGB", (1024, 500), NAVY)
    draw = ImageDraw.Draw(canvas)
    draw.rectangle((0, 0, 1024, 8), fill=GOLD)
    draw.rectangle((0, 492, 1024, 500), fill=GOLD)
    title = font("georgia.ttf", 54)
    italic = font("georgiai.ttf", 54)
    body = font("segoeui.ttf", 26)
    draw.text((72, 150), "I've", font=title, fill=CREAM)
    ive_w = draw.textlength("I've ", font=title)
    draw.text((72 + ive_w, 150), "Moved", font=italic, fill=CREAM)
    draw.text(
        (72, 230),
        "Leave an old email,",
        font=body,
        fill=GOLD,
    )
    draw.text(
        (72, 268),
        "one login at a time.",
        font=body,
        fill=GOLD,
    )
    if shot and shot.is_file():
        ui = Image.open(shot).convert("RGB")
        ui.thumbnail((430, 360), Image.Resampling.LANCZOS)
        x = 1024 - ui.width - 56
        y = (500 - ui.height) // 2
        canvas.paste(ui, (x, y))
    save_rgb(canvas, GRAPHICS / "feature-graphic-1024x500.png")


def flatten_screenshots() -> None:
    shots = PLAY / "screenshots"
    if not shots.exists():
        return
    for path in shots.rglob("*.png"):
        with Image.open(path) as im:
            save_rgb(im, path)


def main() -> None:
    master = Image.open(MASTER)
    play_icon(master)
    launcher_icons(master)
    ten = PLAY / "screenshots" / "ten-inch" / "en" / "run.png"
    feature_graphic(ten if ten.is_file() else None)
    flatten_screenshots()
    print("wrote Play graphics and Android launcher icons")


if __name__ == "__main__":
    main()
