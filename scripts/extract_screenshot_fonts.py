"""Extract TTF faces from OS TTC collections for the screenshot painter.

Flutter's FontLoader can miss glyphs when a family is only available as a
.ttc file. Store screenshots run in widget tests, which do not inherit OS
font fallback, so CJK / Indic text paints as boxes unless these faces load.
"""

from __future__ import annotations

import sys
from pathlib import Path

from fontTools.ttLib import TTCollection, TTFont

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "packaging" / ".screenshot-fonts"

# family file stem -> candidate source paths, first existing wins.
SOURCES: dict[str, list[Path]] = {
    "YuGothic-Regular": [
        Path(r"C:\Windows\Fonts\YuGothR.ttc"),
        Path("/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc"),
        Path("/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"),
        Path("/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc"),
    ],
    "YuGothic-Bold": [
        Path(r"C:\Windows\Fonts\YuGothB.ttc"),
        Path("/System/Library/Fonts/ヒラギノ角ゴシック W6.ttc"),
        Path("/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"),
        Path("/usr/share/fonts/noto-cjk/NotoSansCJK-Bold.ttc"),
    ],
    "MicrosoftYaHei-Regular": [
        Path(r"C:\Windows\Fonts\msyh.ttc"),
        Path(r"C:\Windows\Fonts\simhei.ttf"),
        Path("/System/Library/Fonts/PingFang.ttc"),
        Path("/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"),
        Path("/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc"),
    ],
    "MicrosoftYaHei-Bold": [
        Path(r"C:\Windows\Fonts\msyhbd.ttc"),
        Path("/System/Library/Fonts/PingFang.ttc"),
        Path("/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"),
    ],
    "MicrosoftJhengHei-Regular": [
        Path(r"C:\Windows\Fonts\msjh.ttc"),
        Path("/System/Library/Fonts/PingFang.ttc"),
        Path("/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"),
    ],
    "MalgunGothic-Regular": [
        Path(r"C:\Windows\Fonts\malgun.ttf"),
        Path("/System/Library/Fonts/AppleSDGothicNeo.ttc"),
        Path("/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"),
    ],
    "NirmalaUI-Regular": [
        Path(r"C:\Windows\Fonts\Nirmala.ttc"),
        Path("/usr/share/fonts/truetype/noto/NotoSansDevanagari-Regular.ttf"),
        Path("/System/Library/Fonts/Supplemental/Devanagari Sangam MN.ttc"),
    ],
}


def _save_first_face(source: Path, dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    suffix = source.suffix.lower()
    if suffix == ".ttc":
        collection = TTCollection(str(source))
        collection.fonts[0].save(str(dest))
        return
    font = TTFont(str(source))
    font.save(str(dest))


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    missing: list[str] = []
    wrote = 0
    for stem, candidates in SOURCES.items():
        dest = OUT / f"{stem}.ttf"
        source = next((path for path in candidates if path.is_file()), None)
        if source is None:
            missing.append(stem)
            continue
        _save_first_face(source, dest)
        wrote += 1
        print(f"{stem}: {source} -> {dest} ({dest.stat().st_size} bytes)")
    if wrote == 0:
        print("No screenshot fonts could be extracted.", file=sys.stderr)
        return 1
    if missing:
        print("Missing optional faces: " + ", ".join(missing))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
