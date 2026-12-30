#!/usr/bin/env python3
"""Draws the Copper mouse-cursor themes and writes them as XCursor themes.

    make_cursors.py OUTPUT_DIR [Cream Ember Glass Orbit]

Every cursor is drawn as vectors on a 32 x 32 board where one unit is one pixel
at the nominal size 24, so whole numbers are crisp at 24px. The shapes are
shared; a Style says how they are painted and how round, thick or open they are.
Needs pycairo and Pillow (only for blurring the shadow).
"""
import math
import os
import struct
import sys
from dataclasses import dataclass, field, replace
from typing import Callable

import cairo
from PIL import Image, ImageFilter

SIZES = (24, 32, 48, 64, 96)
BOARD = 32          # board units; 24 of them are the nominal size
MID = 16            # centre of the board
FRAMES, DELAY = 30, 33   # one turn of the busy cursors: 1 second
TAU = 2 * math.pi

CREAM, COPPER, DARK = "#fdeee0", "#dc7c3f", "#17100c"


# ---- colours and paths ------------------------------------------------------

def rgba(colour, alpha=1.0):
    if isinstance(colour, tuple):
        colour, alpha = colour
    return tuple(int(colour[i:i + 2], 16) / 255 for i in (1, 3, 5)) + (alpha,)


def paint(ctx, colour):
    """A colour, a (colour, alpha) pair, or a list of them from top left to bottom right."""
    if isinstance(colour, list):
        g = cairo.LinearGradient(6, 5, 22, 26)
        for i, c in enumerate(colour):
            g.add_color_stop_rgba(i / (len(colour) - 1), *rgba(c))
        ctx.set_source(g)
    else:
        ctx.set_source_rgba(*rgba(colour))


def poly(points, radius=0.0, cut=False, closed=True):
    """Polygon with rounded (or cut) corners; radius is one number or one per corner."""
    n = len(points)
    radii = radius if isinstance(radius, (list, tuple)) else [radius] * n

    def path(ctx):
        for i, (x, y) in enumerate(points):
            if not closed and i in (0, n - 1):
                (ctx.move_to if i == 0 else ctx.line_to)(x, y)
                continue
            ends = []
            for px, py in (points[i - 1], points[(i + 1) % n]):
                d = math.hypot(px - x, py - y)
                k = min(radii[i], d / 2) / d
                ends.append((x + (px - x) * k, y + (py - y) * k))
            (ax, ay), (bx, by) = ends
            (ctx.move_to if i == 0 else ctx.line_to)(ax, ay)
            if cut:
                ctx.line_to(bx, by)
            else:
                ctx.curve_to(ax + (x - ax) * .6, ay + (y - ay) * .6,
                             bx + (x - bx) * .6, by + (y - by) * .6, bx, by)
        if closed:
            ctx.close_path()
    return path


def box(x0, y0, x1, y1, radius=0.0, cut=False):
    return poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], radius, cut)


def line(*points):
    return poly(list(points), closed=False)


def arc(x, y, r, a0=0.0, a1=TAU):
    def path(ctx):
        ctx.new_sub_path()
        ctx.arc(x, y, r, a0, a1)
        if a1 - a0 >= TAU:
            ctx.close_path()
    return path


def turned(path, angle, x=MID, y=MID, scale=1.0, to=None):
    """The path turned around (x, y), scaled, and moved so that point lands on `to`."""
    tx, ty = to or (x, y)

    def out(ctx):
        ctx.save()
        ctx.translate(tx, ty)
        ctx.rotate(angle)
        ctx.scale(scale, scale)
        ctx.translate(-x, -y)
        path(ctx)
        ctx.restore()
    return out


# ---- layers -----------------------------------------------------------------

@dataclass
class Layer:
    """Shapes merged into one silhouette: halo and edge around it, then the fill."""
    solids: list = field(default_factory=list)    # filled paths
    strokes: list = field(default_factory=list)   # (path, width)
    fill: object = CREAM
    edge: object = DARK
    edge_w: float = 1.0
    halo: object = None
    halo_w: float = 0.0
    details: list = field(default_factory=list)   # (path, width or None to fill, colour)
    sharp: bool = False
    under: object = None    # called with the context while clipped to the fill

    def _mask(self, ctx, grow):
        ctx.set_line_join(cairo.LINE_JOIN_MITER if self.sharp else cairo.LINE_JOIN_ROUND)
        ctx.set_line_cap(cairo.LINE_CAP_SQUARE if self.sharp else cairo.LINE_CAP_ROUND)
        ctx.set_miter_limit(6)
        ctx.push_group_with_content(cairo.CONTENT_ALPHA)
        ctx.set_source_rgba(0, 0, 0, 1)
        for p in self.solids:
            ctx.new_path()
            p(ctx)
            ctx.fill_preserve()
            if grow:
                ctx.set_line_width(2 * grow)
                ctx.stroke()
        for p, w in self.strokes:
            ctx.new_path()
            p(ctx)
            ctx.set_line_width(w + 2 * grow)
            ctx.stroke()
        return ctx.pop_group()

    def draw(self, ctx):
        ctx.push_group()
        for colour, grow in ((self.halo, self.edge_w + self.halo_w), (self.edge, self.edge_w)):
            if colour and grow:
                mask = self._mask(ctx, grow)
                paint(ctx, colour)
                ctx.mask(mask)
        body = self._mask(ctx, 0)
        # Replace what is below rather than cover it, so a see-through fill stays clean.
        ctx.set_operator(cairo.OPERATOR_DEST_OUT)
        ctx.set_source_rgba(0, 0, 0, 1)
        ctx.mask(body)
        ctx.set_operator(cairo.OPERATOR_ADD)
        paint(ctx, self.fill)
        ctx.mask(body)
        ctx.set_operator(cairo.OPERATOR_OVER)
        if self.under:
            ctx.push_group()
            self.under(ctx)
            over = ctx.pop_group()
            ctx.push_group()
            ctx.set_source(over)
            ctx.mask(body)
            ctx.pop_group_to_source()
            ctx.paint()
        ctx.set_line_join(cairo.LINE_JOIN_ROUND)
        ctx.set_line_cap(cairo.LINE_CAP_ROUND)
        for p, w, colour in self.details:
            ctx.new_path()
            p(ctx)
            paint(ctx, colour)
            if w is None:
                ctx.fill()
            else:
                ctx.set_line_width(w)
                ctx.stroke()
        ctx.pop_group_to_source()
        ctx.paint()


# ---- styles -----------------------------------------------------------------

@dataclass
class Style:
    name: str
    comment: str
    fill: object                 # large shapes: arrow, hands
    edge: object
    edge_w: float
    arrow: Callable              # style -> layers, tip at about (5, 4)
    spinner: Callable            # style, x, y, scale, t -> layers
    head: Callable               # style -> (solids, strokes) of a head pointing right from MID
    halo: object = None
    halo_w: float = 0.0
    line_fill: object = CREAM    # thin shapes: text beam, crosshair, rings
    line_edge: object = DARK
    line_edge_w: float = 1.0
    line_halo: object = None
    line_halo_w: float = 0.0
    line_w: float = 2.0
    shaft_w: float = 2.0         # between two resize heads; 0 puts a dot there
    stop: object = "#e2553a"
    badge: object = COPPER       # small disc beside the arrow
    badge_mark: object = CREAM
    badge_edge: object = DARK
    accent: object = COPPER
    sharp: bool = False
    finger_r: float = 1.5
    # finger left, right, top when pointing, top when open, top when closed
    fingers: tuple = ((10, 13, 5, 7, 12), (14, 17, 11, 5, 11), (18, 21, 12, 6, 12), (22, 24, 13, 9, 13))
    pointing: tuple = ()         # other fingers for the pointing hand
    palm_dot: bool = False
    shadow: float = .38

    def big(self, solids=(), strokes=(), **kw):
        a = dict(fill=self.fill, edge=self.edge, edge_w=self.edge_w, halo=self.halo,
                 halo_w=self.halo_w, sharp=self.sharp)
        return Layer(list(solids), list(strokes), **{**a, **kw})

    def thin(self, solids=(), strokes=(), **kw):
        a = dict(fill=self.line_fill, edge=self.line_edge, edge_w=self.line_edge_w,
                 halo=self.line_halo, halo_w=self.line_halo_w, sharp=self.sharp)
        return Layer(list(solids), list(strokes), **{**a, **kw})


# Cream: the classic arrow with a tail, everything rounded.
def cream_arrow(s):
    pts = [(5, 4), (5, 20.4), (8.9, 17), (11.5, 22.8), (14.5, 21.5), (12, 15.8), (17.2, 15.5)]
    return [s.big([poly(pts, [.5, 1.6, .5, 1.3, 1.3, .5, 1.6])])]


def cream_spinner(s, x, y, k, t):
    a = TAU * t - TAU / 4
    r, w = 8 * k, 3.2 * max(k, .62)
    return [s.thin([], [(arc(x, y, r), w)],
                   details=[(arc(x, y, r, a, a + TAU * .3), w * .99, s.accent)])]


def cream_head(s, k=1):
    return [poly([(27, 16), (27 - 5.4 * k, 16 - 4.6 * k), (27 - 5.4 * k, 16 + 4.6 * k)], 1.2 * k)], []


# Ember: a plump arrow head without a tail, solid copper with a light rim.
def ember_arrow(s):
    pts = [(5, 4), (22.4, 10.2), (13.4, 13.4), (10.6, 22)]
    return [s.big([poly(pts, [1.7, 3.0, 1.6, 3.0])])]


def ember_spinner(s, x, y, k, t):
    if k < .7:      # beads turn to mush this small: a disc with a turning arc instead
        a = TAU * t - TAU / 4
        return [s.thin([arc(x, y, 5)], fill="#fff4e8", edge_w=0, halo_w=1),
                Layer([], [(arc(x, y, 3.2, a, a + TAU * .68), 1.9)], fill="#c05f2c", edge_w=0)]
    beads, n = [], 8
    for i in range(n):
        age = (t - i / n) % 1
        # Grows quickly at the front and shrinks slowly behind, without a jump.
        size = (1 - age / .88) if age < .88 else (age - .88) / .12
        a = TAU * i / n - TAU / 4
        beads.append(arc(x + 8.2 * k * math.cos(a), y + 8.2 * k * math.sin(a), (1.0 + 1.7 * size) * k))
    return [s.big(beads, edge_w=s.edge_w * k)]


def ember_head(s, k=1):
    return [poly([(28, 16), (28 - 7 * k, 16 - 6 * k), (28 - 7 * k, 16 + 6 * k)], 2.2 * k)], []


# Glass: sharp folded dart, dark see-through body with a copper edge.
def glass_arrow(s):
    pts = [(5, 4), (5, 21.5), (9.8, 16.6), (17.6, 16.4)]

    def fold(ctx):
        ctx.move_to(5, 4)
        ctx.line_to(9.8, 16.6)
        ctx.line_to(5, 21.5)
        ctx.close_path()
        ctx.set_source_rgba(*rgba("#8a4c26", .85))
        ctx.fill()
    return [s.big([poly(pts)], under=fold)]


def glass_spinner(s, x, y, k, t):
    corner = [(x + 8.6 * k * math.cos(TAU * (i + .5) / 8), y + 8.6 * k * math.sin(TAU * (i + .5) / 8))
              for i in range(8)]
    w = 3.4 * max(k, .62)

    def sweep(ctx):
        # From the dark tail to the bright front; each wedge overlaps the one before.
        n, dim, lit = 90, rgba("#3a261a"), rgba("#f9b27c")
        for i in range(n):
            a = TAU * (t + (i / n - 1) * .8) - TAU / 4
            ctx.move_to(x, y)
            ctx.arc(x, y, 14, a, a + TAU * .8 / n * (1 if i == n - 1 else 3))
            ctx.close_path()
            ctx.set_source_rgb(*(d + (b - d) * (i / n) ** 1.2 for d, b in zip(dim[:3], lit)))
            ctx.fill()
    return [s.thin([], [(poly(corner), w)], fill="#3a261a", under=sweep, edge_w=1)]


def glass_head(s, k=1):
    return [poly([(27.4, 16), (27.4 - 6.4 * k, 16 - 5 * k), (27.4 - 6.4 * k, 16 + 5 * k)])], []


# Orbit: open strokes and a small copper planet.
def orbit_arrow(s):
    # Tilted around its tip, clockwise.
    x, y, tilt = 5.6, 4.6, math.radians(20)
    return [s.thin([], [(turned(poly([(11.2, 19.2), (x, y), (20.2, 10.2)], .8, closed=False), tilt, x, y), 2.4)]),
            s.thin([turned(arc(14.4, 13.4, 2.1), tilt, x, y)], fill=s.accent)]


def orbit_spinner(s, x, y, k, t):
    a = TAU * t - TAU / 4
    r = 8 * k
    return [s.thin([], [(arc(x, y, r), 1.8 * max(k, .7))]),
            s.thin([arc(x + r * math.cos(a), y + r * math.sin(a), 3.1 * max(k, .65))], fill=s.accent)]


def orbit_head(s, k=1):
    return [], [(line((27 - 4.8 * k, 16 - 3.9 * k), (27, 16), (27 - 4.8 * k, 16 + 3.9 * k)), 2.2)]


STYLES = [
    Style("Cream", "Soft rounded arrow in warm cream with a dark edge",
          CREAM, DARK, 1.0, cream_arrow, cream_spinner, cream_head),
    Style("Ember", "Plump copper arrow head with a light rim",
          ["#f0a066", COPPER, "#b9592a"], "#fff4e8", 1.1, ember_arrow, ember_spinner, ember_head,
          halo=("#3a1c0c", .7), halo_w=.9,
          line_fill=COPPER, line_edge="#fff4e8", line_halo=("#3a1c0c", .7), line_halo_w=.9,
          line_w=2, shaft_w=3.4, stop="#c8402a", badge="#8a3f1b", badge_edge="#fff4e8",
          finger_r=2,
          fingers=((9, 13, 5, 7, 11), (14.2, 18.2, 11, 5, 10.6), (19.4, 23.4, 12.4, 7.4, 12)),
          shadow=.34),
    Style("Glass", "Sharp dark glass dart with a copper edge",
          [("#33241c", .94), ("#120c09", .94)], ["#f6a76e", "#d8763a"], 1.1,
          glass_arrow, glass_spinner, glass_head,
          halo=("#0b0908", .3), halo_w=.9,
          line_fill="#ef9458", line_edge="#17100c", line_w=2, shaft_w=2, sharp=True,
          stop="#ef6a45", badge="#17100c", badge_mark="#f6a76e", badge_edge="#e58a4e",
          finger_r=1.1, accent="#ef9458"),
    Style("Orbit", "Open strokes with a small copper planet",
          ("#1b1613", .9), CREAM, 1.5, orbit_arrow, orbit_spinner, orbit_head,
          halo=DARK, halo_w=1, shaft_w=0, finger_r=2,
          fingers=((9.5, 12.5, 0, 7.5, 11.5), (14, 17.5, 0, 5.5, 11), (19, 22.5, 0, 7.5, 12)),
          pointing=((9.5, 12.5, 5.5), (14, 22.5, 12.5)), palm_dot=True),
]


# ---- the cursors: each returns layers; hotspot rules are in CURSORS ---------

def arrow(s, t=0):
    return s.arrow(s)


def hand(s, pose):
    """Fingers standing on a palm. pose: 2 pointing, 3 open, 4 closed."""
    low = 17.5
    fingers = s.pointing if pose == 2 and s.pointing else s.fingers
    solids = [box(f[0], f[pose], f[1], 21, min(s.finger_r, (f[1] - f[0]) / 2), s.sharp) for f in fingers]
    left, right = fingers[0][0], fingers[-1][1]
    solids.append(poly([(left, low), (right, low), (right, 22), (right - 2.2, 26), (left + 2.6, 26), (left, 22.4)],
                       [0, 0, 2.5, 1.2, 1.2, 2.5], s.sharp))
    w = 3.2
    thumb = {2: line((left - 2.7, 16.4), (left + 2.2, 22.2)),
             3: line((left - 3.2, 15.6), (left + 2.2, 22.2)),
             4: line((left - .9, 16.8), (left + 2.2, 21.4))}[pose]
    layer = s.big(solids, [(thumb, w)])
    if s.palm_dot:
        layer.details = [(arc((left + right) / 2 + .4, 20.4, 1.9), None, s.accent)]
    return [layer]


def beam(s, angle=0):
    x, top, bottom, w = MID, 7, 25, s.line_w
    if s.sharp:
        serifs = [line((x - 3, top), (x + 3, top)), line((x - 3, bottom), (x + 3, bottom))]
    else:
        serifs = [poly([(x - 3.4, y), (x, y), (x, y + d)], 2.2, closed=False)
                  for y, d in ((top, 4), (bottom, -4))]
        serifs += [poly([(x + 3.4, y), (x, y), (x, y + d)], 2.2, closed=False)
                   for y, d in ((top, 4), (bottom, -4))]
    strokes = [(line((x, top + 1), (x, bottom - 1)), w)] + [(p, w * .8) for p in serifs]
    return [s.thin([], [(turned(p, angle), k) for p, k in strokes])]


def heads(s, angles, shaft, dot=True, k=1):
    """Arrow heads around the middle, joined by shafts or, when open, by a dot."""
    solids, strokes = [], []
    for a in angles:
        sol, stk = s.head(s, k)
        solids += [turned(p, a) for p in sol]
        strokes += [(turned(p, a), w) for p, w in stk]
        if shaft and s.shaft_w:
            strokes.append((turned(line((MID, MID), (23, MID)), a), s.shaft_w))
    out = [s.big(solids, strokes) if solids else s.thin([], strokes)]
    if dot and not (shaft and s.shaft_w):
        out.append(s.thin([arc(MID, MID, 2.1)], fill=s.accent, sharp=False))
    return out


def resize(s, degrees):
    a = math.radians(degrees)
    return heads(s, (a, a + math.pi), True)


def split(s, degrees):
    a = math.radians(degrees)
    bar = turned(line((MID, 9), (MID, 23)), a)
    return heads(s, (a, a + math.pi), False, dot=False) + [s.thin([], [(bar, 2)])]


def four(s, shaft):
    return heads(s, [i * TAU / 4 for i in range(4)], shaft, k=.66 if s.sharp else .72)


PIXEL = (MID + .5, MID + .5)    # the middle of a pixel, for lines one unit thick


def crosshair(s):
    c = PIXEL[0]
    arms = [turned(line((c + 3.5, c), (c + 10, c)), i * TAU / 4, c, c) for i in range(4)]
    return [s.thin([], [(p, 1) for p in arms], sharp=True),
            s.thin([box(c - .5, c - .5, c + .5, c + .5)], fill=s.accent, sharp=True)]


def cell(s):
    return [s.big([], [(line((MID, 9.5), (MID, 22.5)), 4), (line((9.5, MID), (22.5, MID)), 4)])]


def ex(s):
    return [s.big([], [(line((9.5, 9.5), (22.5, 22.5)), 3.4), (line((22.5, 9.5), (9.5, 22.5)), 3.4)])]


def stop(s, x=MID, y=MID, r=8.6, w=3.0, back=None):
    d = r * math.sqrt(.5)
    strokes = [(arc(x, y, r), w), (line((x - d, y - d), (x + d, y + d)), w * .95)]
    ring = s.thin([], strokes, fill=s.stop, sharp=False)
    if back:        # a plain disc behind, where the holes would be too small to read
        return [s.thin([arc(x, y, r + w / 2)], fill=back, sharp=False), replace(ring, edge_w=0, halo_w=0)]
    return [ring]


def lens(s, plus):
    x = y = 13.5
    inner = DARK if s.sharp or s.palm_dot else CREAM
    rim = s.thin([arc(x, y, 8.2)], [(line((19.4, 19.4), (24.6, 24.6)), 3.4)], sharp=False)
    glass = Layer([arc(x, y, 5.6)], fill=(inner, .85), edge=s.line_edge, edge_w=.8 if inner == CREAM else 0)
    glass.details = [(line((x - 2.8, y), (x + 2.8, y)), 1.8, s.accent)]
    if plus:
        glass.details.append((line((x, y - 2.8), (x, y + 2.8)), 1.8, s.accent))
    return [rim, glass]


BX, BY = 22.5, 22.5     # where the small marks beside the arrow sit


def badge(s, *marks):
    disc = Layer([arc(BX, BY, 4.8)], fill=s.badge, edge=s.badge_edge, edge_w=1,
                  halo=s.line_halo, halo_w=s.line_halo_w)
    disc.details = [(p, w, s.badge_mark) for p, w in marks]
    return arrow(s) + [disc]


def copy(s):
    return badge(s, (line((BX - 2.4, BY), (BX + 2.4, BY)), 1.6), (line((BX, BY - 2.4), (BX, BY + 2.4)), 1.6))


def alias(s):
    return badge(s, (poly([(BX - 2.2, BY + 2.4), (BX - 2.2, BY - .6), (BX + 1.8, BY - .6)], 1.6, closed=False), 1.4),
                 (poly([(BX + .4, BY - 2.6), (BX + 2.5, BY - .6), (BX + .4, BY + 1.4)], closed=False), 1.4))


def context_menu(s):
    x, y = BX - 4, BY - 4.5
    sheet = Layer([box(x, y, x + 8.5, y + 10, 0 if s.sharp else 1.6)], fill=s.badge, edge=s.badge_edge, edge_w=1,
                  halo=s.line_halo, halo_w=s.line_halo_w)
    sheet.details = [(line((x + 2, y + d), (x + 6.5, y + d)), 1.1, s.badge_mark) for d in (2.5, 5, 7.5)]
    return arrow(s) + [sheet]


def help_(s):
    x, y = BX, BY - 1.6

    def hook(ctx):
        ctx.new_sub_path()
        ctx.arc(x, y - 1.4, 2.7, math.radians(175), math.radians(395))
        ctx.curve_to(x + 1.4, y + 1.3, x, y + 1.6, x, y + 3.2)
    return arrow(s) + [s.thin([arc(x, y + 6.4, 1.25)], [(hook, 2.1)], fill=s.badge if s.name == "Ember" else s.accent,
                              sharp=False)]


def no_drop(s):
    return arrow(s) + stop(s, BX, BY, 4.2, 1.9, back=CREAM if not s.sharp else DARK)


# name: (drawing(style, t), animated, hotspot)
# "tip" = the outermost visible pixel at the top left, "top" = the finger tip,
# or a point on the board.
CENTRE = (MID, MID)
CURSORS = {
    "default": (arrow, False, "tip"),
    "pointer": (lambda s, t: hand(s, 2), False, "top"),
    "text": (lambda s, t: beam(s), False, CENTRE),
    "vertical-text": (lambda s, t: beam(s, TAU / 4), False, CENTRE),
    "grab": (lambda s, t: hand(s, 3), False, (MID + 1, 15)),
    "grabbing": (lambda s, t: hand(s, 4), False, (MID + 1, 15)),
    "crosshair": (lambda s, t: crosshair(s), False, PIXEL),
    "cell": (lambda s, t: cell(s), False, CENTRE),
    "move": (lambda s, t: four(s, True), False, CENTRE),
    "all-scroll": (lambda s, t: four(s, False), False, CENTRE),
    "not-allowed": (lambda s, t: stop(s, back=CREAM if s.name == "Ember" else None), False, CENTRE),
    "no-drop": (lambda s, t: no_drop(s), False, "tip"),
    "help": (lambda s, t: help_(s), False, "tip"),
    "copy": (lambda s, t: copy(s), False, "tip"),
    "alias": (lambda s, t: alias(s), False, "tip"),
    "context-menu": (lambda s, t: context_menu(s), False, "tip"),
    "wait": (lambda s, t: s.spinner(s, MID, MID, 1, t), True, CENTRE),
    "progress": (lambda s, t: arrow(s) + s.spinner(s, BX, BY, .52, t), True, "tip"),
    "ew-resize": (lambda s, t: resize(s, 0), False, CENTRE),
    "ns-resize": (lambda s, t: resize(s, 90), False, CENTRE),
    "nwse-resize": (lambda s, t: resize(s, 45), False, CENTRE),
    "nesw-resize": (lambda s, t: resize(s, -45), False, CENTRE),
    "col-resize": (lambda s, t: split(s, 0), False, CENTRE),
    "row-resize": (lambda s, t: split(s, 90), False, CENTRE),
    "zoom-in": (lambda s, t: lens(s, True), False, (13.5, 13.5)),
    "zoom-out": (lambda s, t: lens(s, False), False, (13.5, 13.5)),
    "X_cursor": (lambda s, t: ex(s), False, CENTRE),
}

# Other names for the same drawings: CSS, X11 core fonts, toolkits, and the
# hashes old X11 programs ask for.
ALIASES = {
    "default": "arrow left_ptr top_left_arrow dnd-move",
    "pointer": "hand hand2 pointing_hand 9d800788f1b08800ae810202380a0822 e29285e634086352946a0e7090d73106",
    "text": "xterm ibeam",
    "grab": "hand1 openhand 5aca4d189052212118709018842178c0",
    "grabbing": "closedhand dnd-none 208530c400c041818281048008011002",
    "crosshair": "cross cross_reverse diamond_cross tcross",
    "cell": "plus",
    "move": "fleur all-resize size_all",
    "not-allowed": "crossed_circle circle forbidden 03b6e0fcb3499374a867c041f52298f0",
    "no-drop": "dnd-no-drop",
    "help": "question_arrow whats_this left_ptr_help 5c6cd98b3f3ebcb1f9c7f1c204630408 "
            "d9ce0ab605698f320427677b458ad60b",
    "copy": "dnd-copy 1081e37283d90000800003c07f3ef6bf 6407b0e94181790501fd1e167b474872 "
            "b66166c04f8c3109214a4fbd64a50fc8",
    "alias": "link dnd-link 3085a0e285430894940527032f8b26df 640fb0e74195791501fd1ed57b41487f "
             "a2a266d0498c3104214a47bd64ab0fc8",
    "context-menu": "dnd-ask",
    "wait": "watch",
    "progress": "left_ptr_watch half-busy 00000000000000020006000e7e9ffc3f "
                "08e8e1c95fe2fc01f976f1e063a24ccd 3ecb610c1bf2410f44200f48c40d3599",
    "ew-resize": "e-resize w-resize left_side right_side sb_h_double_arrow h_double_arrow size_hor "
                 "028006030e0e7ebffc7f7070c0600140 14fef782d02440884392942c11205230",
    "ns-resize": "n-resize s-resize top_side bottom_side sb_v_double_arrow v_double_arrow double_arrow size_ver "
                 "00008160000006810000408080010102 2870a09082c103050810ffdffffe0204",
    "nwse-resize": "nw-resize se-resize top_left_corner bottom_right_corner bd_double_arrow size_fdiag "
                   "c7088f0f3e6c8088236ef8e1e3e70000",
    "nesw-resize": "ne-resize sw-resize top_right_corner bottom_left_corner fd_double_arrow size_bdiag "
                   "fcf1c3c7cd4491d801f1e1c78f100000",
    "col-resize": "split_h 043a9f68147c53184671403ffa811cc5",
    "row-resize": "split_v c07385c7190e701020ff7ffffd08103c",
    "zoom-in": "zoom_in f41c0e382c94c0958e07017e42b00462",
    "zoom-out": "zoom_out f41c0e382c97c0938e07017e42800402",
    "X_cursor": "x-cursor pirate",
}


# ---- rendering --------------------------------------------------------------

def surface(px, layers, scale, dx, dy):
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, px, px)
    ctx = cairo.Context(surf)
    ctx.set_antialias(cairo.ANTIALIAS_BEST)
    ctx.translate(dx, dy)
    ctx.scale(scale, scale)
    for layer in layers:
        layer.draw(ctx)
    surf.flush()
    return surf


def alpha_of(surf):
    return Image.frombuffer("L", (surf.get_width(), surf.get_height()), bytes(surf.get_data()[3::4]), "raw", "L", 0, 1)


def find_hotspot(alpha, rule):
    """The pixel of the visible tip, without the shadow."""
    w, h = alpha.size
    px = alpha.load()
    seen = [(x, y) for y in range(h) for x in range(w) if px[x, y] >= 128]
    if rule == "tip":
        return min(seen, key=lambda p: (p[0] + p[1], abs(p[0] - p[1])))
    top = min(y for _, y in seen)
    row = [x for x, y in seen if y == top]
    return (row[0] + row[-1]) // 2, top


def with_shadow(surf, strength, scale):
    px = surf.get_width()
    blur = alpha_of(surf).filter(ImageFilter.GaussianBlur(1.1 * scale))
    mask = cairo.ImageSurface(cairo.FORMAT_A8, px, px)
    stride, data, rows = mask.get_stride(), mask.get_data(), blur.tobytes()
    for y in range(px):
        data[y * stride:y * stride + px] = rows[y * px:(y + 1) * px]
    mask.mark_dirty()
    out = cairo.ImageSurface(cairo.FORMAT_ARGB32, px, px)
    ctx = cairo.Context(out)
    ctx.set_source_rgba(0, 0, 0, strength)
    ctx.mask_surface(mask, 0, round(scale))
    ctx.set_source_surface(surf)
    ctx.paint()
    out.flush()
    return out


def render(style, name, size):
    """All frames of one cursor at one size: [(width, height, xhot, yhot, delay, pixels)]."""
    draw, animated, rule = CURSORS[name]
    scale, px = size / 24, math.ceil(BOARD * size / 24)
    dx = dy = half = 0.0
    if not isinstance(rule, str):       # put the middle on whole pixels at every size
        half = .5 if rule is PIXEL and round(scale) % 2 else 0
        dx, dy = (round(c * scale - half) + half - c * scale for c in rule)
    frames, hot = [], None
    for i in range(FRAMES if animated else 1):
        surf = surface(px, draw(style, i / FRAMES), scale, dx, dy)
        if hot is None:
            hot = (find_hotspot(alpha_of(surf), rule) if isinstance(rule, str)
                   else tuple(int(round(c * scale - half) + half) for c in rule))
        frames.append(with_shadow(surf, style.shadow, scale))
    # Trim the empty border, the same for all frames, and keep the hotspot inside.
    boxes = [alpha_of(f).getbbox() for f in frames]
    x0, y0 = (min(min(b[k] for b in boxes), hot[k]) for k in (0, 1))
    x1, y1 = (max(max(b[k + 2] for b in boxes), hot[k] + 1) for k in (0, 1))
    out = []
    for f in frames:
        data, stride = bytes(f.get_data()), f.get_stride()
        pixels = b"".join(data[y * stride + 4 * x0:y * stride + 4 * x1] for y in range(y0, y1))
        out.append((x1 - x0, y1 - y0, hot[0] - x0, hot[1] - y0, DELAY if animated else 0, pixels))
    return out


# ---- files ------------------------------------------------------------------

def write_xcursor(path, images):
    """images: [(nominal size, width, height, xhot, yhot, delay, premultiplied BGRA pixels)]"""
    image_type = 0xfffd0002
    toc, body, pos = b"", b"", 16 + 12 * len(images)
    for size, w, h, xhot, yhot, delay, pixels in images:
        toc += struct.pack("<3I", image_type, size, pos)
        chunk = struct.pack("<9I", 36, image_type, size, 1, w, h, xhot, yhot, delay) + pixels
        body += chunk
        pos += len(chunk)
    with open(path, "wb") as f:
        f.write(b"Xcur" + struct.pack("<3I", 16, 0x10000, len(images)) + toc + body)


def write_theme(style, out):
    folder = os.path.join(out, f"Copper-{style.name}")
    cursors = os.path.join(folder, "cursors")
    os.makedirs(cursors, exist_ok=True)
    with open(os.path.join(folder, "index.theme"), "w") as f:
        f.write(f"[Icon Theme]\nName=Copper {style.name}\nComment={style.comment}\nInherits=Adwaita\n")
    for name in CURSORS:
        images = [(size, *frame) for size in SIZES for frame in render(style, name, size)]
        write_xcursor(os.path.join(cursors, name), images)
        for other in ALIASES.get(name, "").split():
            link = os.path.join(cursors, other)
            if os.path.lexists(link):
                os.remove(link)
            os.symlink(name, link)


def main():
    if len(sys.argv) < 2 or sys.argv[1].startswith("-"):
        sys.exit(__doc__)
    wanted = sys.argv[2:] or [s.name for s in STYLES]
    for name in wanted:
        style = next((s for s in STYLES if s.name == name), None)
        if not style:
            sys.exit(f"Unknown theme {name}. Known: {', '.join(s.name for s in STYLES)}")
        write_theme(style, sys.argv[1])
        print(f"Copper-{name}")


if __name__ == "__main__":
    main()
