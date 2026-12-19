"""Several unique I've Moved marks for Spencer to choose from.

Writes 1024 masters and 44px tile proofs into packaging/logo_options/.
Does not touch windows/macos/ios/android icons until he picks.

  py packaging/logo_options.py
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "packaging" / "logo_options"
PAPER = (9, 9, 11)
INK = (243, 240, 234)
GOLD = (198, 163, 106)
MUTED = (154, 148, 140)
S = 1024
SS = 4
GRID = 100
GEORGIA = Path(r"C:\Windows\Fonts\georgia.ttf")
GEORGIA_I = Path(r"C:\Windows\Fonts\georgiai.ttf")


def p(v: float, scale: float) -> float:
    return v * scale


def canvas() -> tuple[Image.Image, ImageDraw.ImageDraw, float]:
    img = Image.new("RGB", (S * SS, S * SS), PAPER)
    return img, ImageDraw.Draw(img), S * SS / GRID


def finish(img: Image.Image, name: str) -> None:
    out = img.resize((S, S), Image.LANCZOS)
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / f"{name}.png"
    out.save(path, "PNG")
    out.resize((44, 44), Image.LANCZOS).save(OUT / f"{name}_44.png", "PNG")
    out.resize((300, 300), Image.LANCZOS).save(OUT / f"{name}_300.png", "PNG")
    print(f"  {path.relative_to(ROOT)}")


def thick_line(d: ImageDraw.ImageDraw, a, b, width: float, fill) -> None:
    """Stadium stroke between two points, in already-scaled coords."""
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


def option_im_ligature() -> None:
    """I/M ligature; gold I-serifs span into the M legs (envelope)."""
    img, d, sc = canvas()
    w = p(7.2, sc)
    # I stem
    thick_line(d, (p(50, sc), p(18, sc)), (p(50, sc), p(82, sc)), w, INK)
    # M outer legs, same top and baseline as the I so the serifs can meet them
    thick_line(d, (p(20, sc), p(18, sc)), (p(20, sc), p(82, sc)), w, INK)
    thick_line(d, (p(80, sc), p(18, sc)), (p(80, sc), p(82, sc)), w, INK)
    # M peaks meeting the I at mid-height — the I continues through them
    thick_line(d, (p(20, sc), p(18, sc)), (p(50, sc), p(50, sc)), w, INK)
    thick_line(d, (p(80, sc), p(18, sc)), (p(50, sc), p(50, sc)), w, INK)
    # Gold I-serifs run the full width of the M — envelope top and base
    thick_line(d, (p(20, sc), p(18, sc)), (p(80, sc), p(18, sc)), w, GOLD)
    thick_line(d, (p(20, sc), p(82, sc)), (p(80, sc), p(82, sc)), w, GOLD)
    finish(img, "01_im_ligature")


def option_im_fused() -> None:
    """Tighter: I's stem is also M's middle, no extra serif colour. One cream figure."""
    img, d, sc = canvas()
    w = p(8.5, sc)
    # Three verticals, the centre one is the I
    thick_line(d, (p(22, sc), p(18, sc)), (p(22, sc), p(82, sc)), w, INK)
    thick_line(d, (p(50, sc), p(18, sc)), (p(50, sc), p(82, sc)), w, INK)
    thick_line(d, (p(78, sc), p(18, sc)), (p(78, sc), p(82, sc)), w, INK)
    # Diagonals from the outer tops into the I, crossing it into an M
    thick_line(d, (p(22, sc), p(18, sc)), (p(50, sc), p(50, sc)), w, INK)
    thick_line(d, (p(78, sc), p(18, sc)), (p(50, sc), p(50, sc)), w, INK)
    finish(img, "02_im_fused")


def option_im_negative() -> None:
    """Cream slab; M cut out of it so the remaining centre bar is an I."""
    img, d, sc = canvas()
    # Rounded cream tablet
    pad = p(18, sc)
    d.rounded_rectangle(
        (pad, pad, p(82, sc), p(82, sc)),
        radius=p(6, sc),
        fill=INK,
    )
    # Cut M as three dark trenches, leaving an I in the middle
    cut = PAPER
    w = p(7, sc)
    thick_line(d, (p(32, sc), p(28, sc)), (p(32, sc), p(72, sc)), w, cut)
    thick_line(d, (p(68, sc), p(28, sc)), (p(68, sc), p(72, sc)), w, cut)
    thick_line(d, (p(32, sc), p(28, sc)), (p(50, sc), p(52, sc)), w, cut)
    thick_line(d, (p(68, sc), p(28, sc)), (p(50, sc), p(52, sc)), w, cut)
    finish(img, "03_im_cutout")


def option_envelope() -> None:
    img, d, sc = canvas()

    def q(v: float) -> float:
        return p(v, sc)

    d.polygon(
        [(q(18), q(46)), (q(72), q(46)), (q(72), q(82)), (q(18), q(82))],
        fill=INK,
    )
    d.polygon(
        [(q(22), q(52)), (q(68), q(52)), (q(68), q(78)), (q(22), q(78))],
        fill=PAPER,
    )
    d.polygon(
        [(q(18), q(46)), (q(45), q(66)), (q(72), q(46))],
        fill=INK,
    )
    d.polygon(
        [(q(24), q(48)), (q(45), q(62)), (q(66), q(48))],
        fill=PAPER,
    )
    d.polygon(
        [
            (q(48), q(22)),
            (q(72), q(22)),
            (q(72), q(14)),
            (q(90), q(28)),
            (q(72), q(42)),
            (q(72), q(34)),
            (q(48), q(34)),
        ],
        fill=GOLD,
    )
    finish(img, "04_envelope_arrow")


def option_wordmark() -> None:
    img, d, sc = canvas()
    ive = ImageFont.truetype(str(GEORGIA), int(p(16, sc)))
    moved = ImageFont.truetype(str(GEORGIA_I), int(p(16, sc)))
    # Draw onto a working layer so we can centre the pair
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    ive_box = ld.textbbox((0, 0), "I've", font=ive)
    moved_box = ld.textbbox((0, 0), "Moved", font=moved)
    w1, h1 = ive_box[2] - ive_box[0], ive_box[3] - ive_box[1]
    w2, h2 = moved_box[2] - moved_box[0], moved_box[3] - moved_box[1]
    width = max(w1, w2)
    gap = p(1.6, sc)
    total_h = h1 + gap + h2
    x1 = (img.size[0] - w1) / 2 - ive_box[0]
    x2 = (img.size[0] - w2) / 2 - moved_box[0]
    y1 = (img.size[1] - total_h) / 2 - ive_box[1]
    y2 = y1 + h1 + gap - moved_box[1] + ive_box[1]
    ld.text((x1, y1), "I've", font=ive, fill=INK + (255,))
    ld.text((x2, y2), "Moved", font=moved, fill=INK + (255,))
    img = Image.alpha_composite(img.convert("RGBA"), layer).convert("RGB")
    finish(img, "05_wordmark")


def option_im_badge() -> None:
    """Ligature inside a gold ring — reads as an app badge at tile size."""
    img, d, sc = canvas()
    cx, cy = p(50, sc), p(50, sc)
    outer = p(36, sc)
    inner = p(32, sc)
    d.ellipse((cx - outer, cy - outer, cx + outer, cy + outer), fill=GOLD)
    d.ellipse((cx - inner, cy - inner, cx + inner, cy + inner), fill=PAPER)
    w = p(5.4, sc)
    thick_line(d, (p(50, sc), p(28, sc)), (p(50, sc), p(72, sc)), w, INK)
    thick_line(d, (p(32, sc), p(30, sc)), (p(32, sc), p(72, sc)), w, INK)
    thick_line(d, (p(68, sc), p(30, sc)), (p(68, sc), p(72, sc)), w, INK)
    thick_line(d, (p(32, sc), p(30, sc)), (p(50, sc), p(50, sc)), w, INK)
    thick_line(d, (p(68, sc), p(30, sc)), (p(50, sc), p(50, sc)), w, INK)
    finish(img, "06_im_badge")


def main() -> int:
    option_im_ligature()
    if "--all" in __import__("sys").argv:
        option_im_fused()
        option_im_negative()
        option_envelope()
        option_wordmark()
        option_im_badge()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
