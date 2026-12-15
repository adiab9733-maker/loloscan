"""Generates every LoloScan brand asset from one geometric definition.

Run from the repo root:  python3 tools/brand/generate.py
Needs: cairosvg, fonttools, Pillow. Wordmarks are converted to outlines so the
SVGs render identically everywhere without the fonts installed.
"""

import json
import os
import shutil
from io import BytesIO
from pathlib import Path

import cairosvg
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "branding"
APP = ROOT / "app"
FONTS = APP / "assets" / "fonts"

DARK_TEAL = "#102D2B"
EMERALD = "#0D9488"
MINT = "#56E4C1"
LIGHT_BG = "#F5F9F8"
DARK_BG = "#0B1716"
WHITE = "#FFFFFF"


# --------------------------------------------------------------------- mark
def mark(mono: str | None = None) -> str:
    """The symbol on a 1024 grid: document, scan corners, beam, 'lo lo' lines.

    `mono` draws everything in one colour (Android themed icons)."""
    paper = mono or WHITE
    scanned = mono or "#E3FAF3"
    ink = mono or DARK_TEAL
    corner = mono or MINT
    beam = mono or MINT
    fold = mono or "#C9EDE3"
    o = "" if mono else ' opacity="0.35"'
    parts = [
        # Document body: white above the beam, mint-tinted below (already scanned).
        '<clipPath id="doc"><path d="M368 262 H602 L692 352 V726 a36 36 0 0 1 -36 36 H368 a36 36 0 0 1 -36 -36 V298 a36 36 0 0 1 36 -36 Z"/></clipPath>',
        (f'<g clip-path="url(#doc)"><rect x="332" y="262" width="360" height="300" fill="{paper}"/>'
         f'<rect x="332" y="562" width="360" height="200" fill="{scanned}"/></g>') if not mono else
        (f'<path d="M368 262 H602 L692 352 V726 a36 36 0 0 1 -36 36 H368 a36 36 0 0 1 -36 -36 V298 a36 36 0 0 1 36 -36 Z" '
         f'fill="none" stroke="{mono}" stroke-width="24" stroke-linejoin="round"/>'),
        f'<path d="M602 262 V322 a30 30 0 0 0 30 30 H692 Z" fill="{fold}"/>',
        # "l o" / "l o": text lines that read as LOLO.
        f'<rect x="367" y="372" width="34" height="96" rx="17" fill="{ink}"/>',
        f'<circle cx="461" cy="436" r="32" fill="none" stroke="{ink}" stroke-width="26"/>',
        f'<rect x="519" y="372" width="34" height="96" rx="17" fill="{ink}"/>',
        f'<circle cx="613" cy="436" r="32" fill="none" stroke="{ink}" stroke-width="26"/>',
        f'<rect x="380" y="612" width="236" height="24" rx="12" fill="{ink}"{o}/>',
        f'<rect x="380" y="672" width="170" height="24" rx="12" fill="{ink}"{o}/>',
    ]
    if not mono:
        parts.append(
            '<linearGradient id="beam" x1="0" x2="1" y1="0" y2="0">'
            f'<stop offset="0" stop-color="{beam}" stop-opacity="0"/><stop offset="0.5" stop-color="{beam}"/>'
            f'<stop offset="1" stop-color="{beam}" stop-opacity="0"/></linearGradient>'
        )
        parts.append('<rect x="286" y="530" width="452" height="64" rx="32" fill="url(#beam)" opacity="0.25"/>')
        parts.append('<rect x="286" y="553" width="452" height="18" rx="9" fill="url(#beam)"/>')
    else:
        parts.append(f'<rect x="300" y="553" width="424" height="18" rx="9" fill="{beam}"/>')
    # Smart scanning corner brackets.
    s = f'fill="none" stroke="{corner}" stroke-width="34" stroke-linecap="round" stroke-linejoin="round"'
    for d in ("M262 322 V242 a50 50 0 0 1 50 -50 H392", "M632 192 H712 a50 50 0 0 1 50 50 V322",
              "M762 702 V782 a50 50 0 0 1 -50 50 H632", "M392 832 H312 a50 50 0 0 1 -50 -50 V702"):
        parts.append(f'<path d="{d}" {s}/>')
    return "\n".join(parts)


def background(rounded: bool) -> str:
    r = ' rx="224"' if rounded else ""
    return (
        '<radialGradient id="bg" cx="0.3" cy="0.2" r="1.1">'
        f'<stop offset="0" stop-color="#17423F"/><stop offset="0.55" stop-color="{DARK_TEAL}"/>'
        f'<stop offset="1" stop-color="{DARK_BG}"/></radialGradient>'
        f'<rect width="1024" height="1024"{r} fill="url(#bg)"/>'
    )


def svg(body: str, w: int = 1024, h: int = 1024, vb: str | None = None) -> str:
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" '
            f'viewBox="{vb or f"0 0 {w} {h}"}">\n{body}\n</svg>\n')


def scaled(body: str, scale: float) -> str:
    """Scales content about the canvas centre (adaptive-icon safe zone)."""
    t = 512 * (1 - scale)
    return f'<g transform="translate({t} {t}) scale({scale})">{body}</g>'


# ----------------------------------------------------------------- wordmark
def text_path(text: str, font_file: Path, size: float, x: float, baseline: float, fill: str) -> tuple[str, float]:
    font = TTFont(font_file)
    gs = font.getGlyphSet()
    cmap = font.getBestCmap()
    upm = font["head"].unitsPerEm
    k = size / upm
    pen = SVGPathPen(gs)
    cursor = 0.0
    for ch in text:
        g = cmap[ord(ch)]
        gs[g].draw(TransformPen(pen, (k, 0, 0, -k, x + cursor, baseline)))
        cursor += gs[g].width * k
    return f'<path d="{pen.getCommands()}" fill="{fill}"/>', cursor


def wordmark(x: float, baseline: float, size: float, dark_ui: bool) -> tuple[str, float]:
    lolo_color = WHITE if dark_ui else DARK_TEAL
    p1, w1 = text_path("Lolo", FONTS / "Manrope-800.ttf", size, x, baseline, lolo_color)
    p2, w2 = text_path("Scan", FONTS / "Manrope-800.ttf", size, x + w1, baseline, MINT if dark_ui else EMERALD)
    return p1 + p2, w1 + w2


def tagline(x: float, baseline: float, size: float, dark_ui: bool) -> tuple[str, float]:
    return text_path("Scan Smart. Live Paperless.", FONTS / "Manrope-600.ttf", size, x, baseline,
                     "#9CC9C0" if dark_ui else "#4A6B67")


# ------------------------------------------------------------------- output
def png(svg_text: str, size: int, path: Path, flatten: str | None = None) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    data = cairosvg.svg2png(bytestring=svg_text.encode(), output_width=size, output_height=size)
    img = Image.open(BytesIO(data)).convert("RGBA")
    if flatten:
        bg = Image.new("RGBA", img.size, flatten)
        bg.alpha_composite(img)
        img = bg.convert("RGB")
    img.save(path, optimize=True)


def write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


def main() -> None:
    if OUT.exists():
        shutil.rmtree(OUT)
    full = svg(background(True) + mark())
    square = svg(background(False) + mark())
    write(OUT / "svg/loloscan-icon.svg", full)
    write(OUT / "svg/loloscan-mark.svg", svg(mark()))
    write(OUT / "svg/loloscan-mark-mono.svg", svg(mark(mono=DARK_TEAL)))

    # Logos (light = for light backgrounds, dark = for dark backgrounds).
    for variant, dark_ui in (("light", False), ("dark", True)):
        badge = f'<g transform="scale(0.25)">{background(True)}{mark()}</g>'
        words, ww = wordmark(300, 178, 150, dark_ui)
        tag, tw = tagline(304, 236, 40, dark_ui)
        width = int(300 + max(ww, tw) + 40)
        write(OUT / f"svg/loloscan-logo-horizontal-{variant}.svg", svg(badge + words + tag, width, 256))
        vw = 900
        words_v, wwv = wordmark(0, 0, 150, dark_ui)
        tag_v, twv = tagline(0, 0, 40, dark_ui)
        body = (f'<g transform="translate({(vw - 400) / 2} 0) scale(0.390625)">{background(True)}{mark()}</g>'
                f'<g transform="translate({(vw - wwv) / 2} 560)">{words_v}</g>'
                f'<g transform="translate({(vw - twv) / 2} 630)">{tag_v}</g>')
        write(OUT / f"svg/loloscan-logo-vertical-{variant}.svg", svg(body, vw, 680))

    # Master + store icons.
    png(full, 1024, OUT / "png/loloscan-icon-1024.png")
    png(square, 1024, OUT / "png/loloscan-icon-1024-square.png", flatten=DARK_BG)
    png(square, 512, OUT / "png/play-store-icon-512.png", flatten=DARK_BG)
    png(svg(mark()), 1024, OUT / "png/loloscan-mark-transparent-1024.png")
    for f in (OUT / "svg").glob("loloscan-logo-*.svg"):
        data = cairosvg.svg2png(url=str(f), scale=2)
        (OUT / "png" / f.with_suffix(".png").name).write_bytes(data)

    # Android: legacy + adaptive (foreground in the 66/108 safe zone) + monochrome.
    res = APP / "android/app/src/main/res"
    dens = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}
    for d, k in dens.items():
        png(full, int(48 * k), res / f"mipmap-{d}/ic_launcher.png")
        png(svg(scaled(mark(), 0.74)), int(108 * k), res / f"mipmap-{d}/ic_launcher_foreground.png")
        png(svg(scaled(mark(mono=WHITE), 0.74)), int(108 * k), res / f"mipmap-{d}/ic_launcher_monochrome.png")
        png(svg(scaled(mark(), 0.5)), int(160 * k), res / f"drawable-{d}/splash_mark.png")
    write(res / "mipmap-anydpi-v26/ic_launcher.xml", """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
""")

    # iOS: every size listed in the asset catalog, no alpha channel.
    icons = APP / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    contents = json.loads((icons / "Contents.json").read_text())
    for im in contents["images"]:
        pt = float(im["size"].split("x")[0])
        scale = int(im["scale"].rstrip("x"))
        png(square, int(round(pt * scale)), icons / im["filename"], flatten=DARK_BG)
    launch = APP / "ios/Runner/Assets.xcassets/LaunchImage.imageset"
    for name, k in (("LaunchImage.png", 1), ("LaunchImage@2x.png", 2), ("LaunchImage@3x.png", 3)):
        png(svg(mark()), int(160 * k), launch / name)

    print("Generated", sum(1 for _ in OUT.rglob("*.*")), "files in branding/ plus app icons")


if __name__ == "__main__":
    os.chdir(ROOT)
    main()
