#!/usr/bin/env python3
"""Draw the addon logos: one rune stone, with JP and a symbol per addon.

    pip install cairosvg pillow
    python3 branding/make_logos.py

For each addon it writes branding/<addon>.svg, branding/<addon>.png (400x400,
the CurseForge project logo) and <addon>/icon.tga (64x64, shown in game).
"""
import io
from pathlib import Path

import cairosvg
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent

# addon: (glow colour, light core colour, symbol strokes)
ADDONS = {
    "JPlayBags": ("#ffb938", "#fff3cf", [  # a bag
        "M158 262 H242 L256 314 Q200 330 144 314 Z",
        "M178 260 C178 232 222 232 222 260",
        "M160 266 C172 296 228 296 240 266",
    ]),
    "JPlayBags_Upgrades": ("#5ee66b", "#e8ffe9", [  # an upgrade arrow
        "M200 318 V244", "M164 276 L200 240 L236 276",
    ]),
    "JPlayBars": ("#c58bff", "#f5eaff", [  # three action buttons
        "M132 262 H168 V298 H132 Z", "M182 262 H218 V298 H182 Z", "M232 262 H268 V298 H232 Z",
    ]),
    "JplayWowFStats": ("#57e6ff", "#e9fdff", [  # stat bars
        "M158 316 V288", "M200 316 V266", "M242 316 V242",
    ]),
}

JP = ["M112 138 H172 V230 C172 264 126 272 108 240", "M216 268 V138 L302 180 L216 222"]


def strokes(paths, colour, width):
    body = "".join(f'<path d="{d}"/>' for d in paths)
    return (f'<g fill="none" stroke="{colour}" stroke-width="{width}" '
            f'stroke-linecap="round" stroke-linejoin="round">{body}</g>')


def svg(glow, core, symbol, small):
    """small is the in-game icon: cropped tight, thicker lines, no halo."""
    view, size = ("40 34 320 334", 64) if small else ("0 0 400 400", 400)
    wide, thin = (30, 10) if small else (18, 5)
    back = "" if small else (
        f'<rect width="400" height="400" fill="#0b0d12"/>'
        f'<radialGradient id="g"><stop offset="0" stop-color="{glow}" stop-opacity="0.55"/>'
        f'<stop offset="1" stop-color="{glow}" stop-opacity="0"/></radialGradient>'
        f'<circle cx="200" cy="200" r="196" fill="url(#g)"/>')
    jp = "".join(
        f'<g transform="translate(200 160) scale(0.8) translate(-206 -203)">{strokes(JP, c, w / 0.8)}</g>'
        for c, w in ((glow, wide), (core, thin)))
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="{view}">'
        f'{back}'
        '<linearGradient id="s" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#6d7488"/>'
        '<stop offset="1" stop-color="#2a2f3f"/></linearGradient>'
        '<path d="M150 36 L262 40 L338 118 L352 250 L282 354 L142 362 L56 280 L48 136 Z" '
        'fill="url(#s)" stroke="#12151f" stroke-width="10" stroke-linejoin="round"/>'
        '<path d="M160 62 L252 66 L315 130 L327 241 L268 329 L151 336 L80 268 L73 145 Z" '
        'fill="#1d2231" stroke="#868ea6" stroke-width="4" stroke-linejoin="round"/>'
        f'{jp}{strokes(symbol, glow, wide * 0.8)}{strokes(symbol, core, thin)}</svg>')


def render(source, size):
    png = cairosvg.svg2png(bytestring=source.encode(), output_width=size, output_height=size)
    return Image.open(io.BytesIO(png)).convert("RGBA")


def main():
    for addon, (glow, core, symbol) in ADDONS.items():
        large = svg(glow, core, symbol, small=False)
        (ROOT / "branding" / f"{addon}.svg").write_text(large + "\n", encoding="utf-8")
        render(large, 400).save(ROOT / "branding" / f"{addon}.png")
        render(svg(glow, core, symbol, small=True), 64).save(ROOT / addon / "icon.tga")


if __name__ == "__main__":
    main()
