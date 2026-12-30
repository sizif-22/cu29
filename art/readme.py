#!/usr/bin/env python3
"""Draws the pictures around the README: docs/banner.svg, docs/line.svg and docs/palette.svg.
Needs pycairo, Pillow and the font IBM Plex Sans. Letters become shapes, so the font is not needed to see them."""
import base64, io, pathlib, random
import cairo
from PIL import Image

HERE = pathlib.Path(__file__).resolve().parent.parent
OUT = HERE / "docs"
COPPER, WARM, CREAM, ICE, INK, DIM, GROUND = "#dc7c3f", "#e9a878", "#f7dcc0", "#8fc6ea", "#ece5df", "#aca199", "#0b0908"
# The dots of the clock on the desktop (shell/Dots.qml), and a C.
DOTS = {"C": "01110100011000010000100001000101110", "U": "10001100011000110001100011000101110",
        "2": "01110100010000100010001000100011111", "9": "01110100011000101111000010001001100"}


def words(text, x, y, size, color, weight=cairo.FONT_WEIGHT_NORMAL, face="IBM Plex Sans", anchor=0.0):
    c = cairo.Context(cairo.RecordingSurface(cairo.CONTENT_COLOR_ALPHA, None))
    c.select_font_face(face, cairo.FONT_SLANT_NORMAL, weight)
    c.set_font_size(size)
    c.move_to(x - anchor * c.text_extents(text).x_advance, y)
    c.text_path(text)
    d = []
    for kind, p in c.copy_path():
        d.append("MLCZ"[kind] + " ".join(f"{v:.1f}" for v in p))
    return f'<path fill="{color}" d="{"".join(d)}"/>'


def banner():
    W, H = 1280, 440
    wall = Image.open(HERE / "shell/wallpaper/astronaut.png").convert("RGB").crop((0, 100, 1920, 760))
    b = io.BytesIO()
    wall.save(b, "JPEG", quality=86)
    o = [f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 {W} {H}" role="img" aria-label="cu29, a copper desktop for niri and Quickshell">',
         f'<style>.d{{fill:{CREAM};animation:glint 7s ease-in-out infinite}}.n{{fill:{COPPER};animation:glow 7s ease-in-out infinite}}'
         f'@keyframes glint{{0%,10%,100%{{fill:{CREAM}}}5%{{fill:{ICE}}}}}@keyframes glow{{0%,10%,100%{{fill:{COPPER}}}5%{{fill:{CREAM}}}}}'
         '.s{animation:fall 5s linear infinite;opacity:0}@keyframes fall{0%{transform:translateY(0);opacity:0}12%{opacity:.95}70%{opacity:.6}100%{transform:translateY(120px);opacity:0}}'
         '@media (prefers-reduced-motion:reduce){.d,.n,.s{animation:none}}</style>',
         f'<defs><clipPath id="r"><rect width="{W}" height="{H}" rx="28"/></clipPath>'
         f'<linearGradient id="l"><stop offset="0" stop-color="{GROUND}" stop-opacity=".92"/><stop offset=".3" stop-color="{GROUND}" stop-opacity=".55"/><stop offset=".46" stop-color="{GROUND}" stop-opacity="0"/></linearGradient></defs>',
         f'<g clip-path="url(#r)"><rect width="{W}" height="{H}" fill="{GROUND}"/>',
         f'<image width="{W}" height="{H}" xlink:href="data:image/jpeg;base64,{base64.b64encode(b.getvalue()).decode()}"/>',
         f'<rect width="{W}" height="{H}" fill="url(#l)"/>']
    random.seed(29)
    for i in range(16):         # the light that drips from the hands
        o.append(f'<circle class="s" cx="{random.uniform(545, 640):.0f}" cy="{random.uniform(318, 350):.0f}" r="{random.uniform(1.1, 2.3):.1f}" fill="{random.choice((WARM, CREAM, COPPER, ICE))}" style="animation-delay:-{random.uniform(0, 5):.1f}s"/>')
    pitch, x0, y0, col = 12.4, 66, 134, 0
    for ch in "CU29":
        for i, bit in enumerate(DOTS[ch]):
            if bit == "1":
                x, y = col + i % 5, i // 5
                o.append(f'<circle class="{"n" if ch.isdigit() else "d"}" cx="{x0 + x * pitch:.1f}" cy="{y0 + y * pitch:.1f}" r="5" style="animation-delay:{(x + y * .5) * .055:.2f}s"/>')
        col += 6
    o += [words("A copper desktop", 60, 276, 27, INK, cairo.FONT_WEIGHT_BOLD), words("for niri and Quickshell", 60, 306, 20, DIM),
          '</g></svg>']
    (OUT / "banner.svg").write_text("\n".join(o) + "\n")


def line():
    """A row of dots that fades out to both sides, between two parts."""
    n, o = 61, ['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1280 28" role="presentation">']
    for i in range(n):
        k = 1 - abs(i - n // 2) / (n // 2 + 1)
        o.append(f'<circle cx="{640 + (i - n // 2) * 12.4:.1f}" cy="14" r="{1.4 + 2.6 * k:.1f}" fill="{ICE if i == n // 2 else COPPER}" opacity="{.12 + .88 * k ** 1.4:.2f}"/>')
    (OUT / "line.svg").write_text("\n".join(o) + "\n</svg>\n")


def palette():
    colors = [("Ground", GROUND), ("Card", "#241d19"), ("Bark", "#7a4121"), ("Copper", COPPER), ("Warm", WARM), ("Cream", CREAM), ("Ink", INK), ("Ice", ICE)]
    W, H, step = 1280, 190, 1280 / len(colors)
    o = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" role="img" aria-label="The colors: {", ".join(f"{n} {c}" for n, c in colors)}"><rect width="{W}" height="{H}" rx="28" fill="#120e0c"/>']
    for i, (n, c) in enumerate(colors):
        x = step * (i + .5)
        o += [f'<circle cx="{x:.0f}" cy="72" r="38" fill="{c}" stroke="{CREAM}" stroke-opacity=".16" stroke-width="1.5"/>',
              words(n, x, 142, 17, INK, cairo.FONT_WEIGHT_BOLD, anchor=.5), words(c, x, 164, 14, DIM, face="JetBrains Mono", anchor=.5)]
    (OUT / "palette.svg").write_text("\n".join(o) + "\n</svg>\n")


banner(); line(); palette()
