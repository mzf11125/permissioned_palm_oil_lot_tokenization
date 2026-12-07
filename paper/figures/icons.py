"""Original hand drawn style vector icons for the paper figures.

Every icon is drawn here from plain SVG primitives (no clipart, no raster).
Each function returns an SVG string drawn around the origin (0, 0), roughly
within +-16 pt horizontally and +-15 pt vertically. Use icon() to place one.
"""

import math
import random

INK = "#2b2b2b"
SW = 1.1  # one stroke width for every icon

# Palette: grayscale ink plus two muted accents.
OUT_CARD = "#fbf4e4"   # outside token tracking, very light warm
OUT_ACC = "#d9a64e"    # ochre
OUT_TXT = "#6b4710"
ON_CARD = "#abcfce"    # tracked on chain, clearly darker than OUT_CARD in grayscale
ON_ACC = "#2f7f84"     # deep teal
ON_TXT = "#14484b"
LIGHT = "#ffffff"


def _f(v):
    return f"{v:.2f}".rstrip("0").rstrip(".")


def wob(points, closed=True, fill="none", amp=0.35, seed=1, sw=SW, extra=""):
    """Polyline or polygon with a small deterministic hand drawn wobble."""
    rnd = random.Random(seed)
    pts = [(x + rnd.uniform(-amp, amp), y + rnd.uniform(-amp, amp)) for x, y in points]
    d = "M " + " L ".join(f"{_f(x)} {_f(y)}" for x, y in pts) + (" Z" if closed else "")
    return (f'<path d="{d}" fill="{fill}" stroke="{INK}" stroke-width="{sw}" '
            f'stroke-linejoin="round" stroke-linecap="round" {extra}/>')


def rrect_pts(x, y, w, h, r=4, step=6.0):
    """Dense points along a rounded rectangle outline (for wobbly cards)."""
    pts = []

    def line(x1, y1, x2, y2):
        n = max(1, int(math.hypot(x2 - x1, y2 - y1) / step))
        for i in range(n):
            t = i / n
            pts.append((x1 + (x2 - x1) * t, y1 + (y2 - y1) * t))

    def arc(cx, cy, a0):
        for i in range(4):
            a = math.radians(a0 + 90 * i / 4)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))

    line(x + r, y, x + w - r, y)
    arc(x + w - r, y + r, -90)
    line(x + w, y + r, x + w, y + h - r)
    arc(x + w - r, y + h - r, 0)
    line(x + w - r, y + h, x + r, y + h)
    arc(x + r, y + h - r, 90)
    line(x, y + h - r, x, y + r)
    arc(x + r, y + r, 180)
    return pts


def circ(cx, cy, r, fill="none", sw=SW):
    return (f'<circle cx="{_f(cx)}" cy="{_f(cy)}" r="{_f(r)}" fill="{fill}" '
            f'stroke="{INK}" stroke-width="{sw}"/>')


def line(x1, y1, x2, y2, sw=SW):
    return (f'<path d="M {_f(x1)} {_f(y1)} L {_f(x2)} {_f(y2)}" fill="none" stroke="{INK}" '
            f'stroke-width="{sw}" stroke-linecap="round"/>')


def path(d, fill="none", sw=SW):
    return (f'<path d="{d}" fill="{fill}" stroke="{INK}" stroke-width="{sw}" '
            f'stroke-linecap="round" stroke-linejoin="round"/>')


def rect(x, y, w, h, fill="none", seed=1):
    return wob([(x, y), (x + w, y), (x + w, y + h), (x, y + h)], True, fill, 0.3, seed)


def icon(svg, cx, cy, scale=1.0):
    return f'<g transform="translate({_f(cx)} {_f(cy)}) scale({scale})">{svg}</g>'


# ---------------------------------------------------------------- steps

def fruit_bunch(acc=OUT_ACC):
    s = []
    # leaves
    s.append(path("M 0 -6 Q -5 -15 -14 -12 Q -8 -8 0 -6 Z", "#cfd8a6"))
    s.append(path("M 0 -6 Q 0 -16 0 -14 Q 4 -12 0 -6 Z", "#cfd8a6"))
    s.append(path("M 0 -6 Q 5 -15 14 -12 Q 8 -8 0 -6 Z", "#cfd8a6"))
    # fruits
    for i, (x, y) in enumerate([(-6, -1), (1, -3), (7, 0), (-9, 5), (-3, 3), (4, 4),
                                (9, 7), (-5, 10), (1, 10)]):
        s.append(circ(x, y, 3.4, acc))
    s.append(line(0, 13, 0, 16))
    return "".join(s)


def basket(acc=OUT_ACC):
    s = []
    s.append(wob([(-12, 0), (12, 0), (8, 13), (-8, 13)], True, "#ecd3a0", seed=4))
    s.append(line(-10.5, 4.5, 10.5, 4.5, 0.8))
    s.append(line(-9.2, 9, 9.2, 9, 0.8))
    s.append(line(-4, 0, -3, 13, 0.8))
    s.append(line(4, 0, 3, 13, 0.8))
    for x, y in [(-6, -3.2), (0, -4.5), (6, -3)]:
        s.append(circ(x, y, 3.4, acc))
    s.append(line(-16, 2, -13, 2))  # tiny ramp feel
    s.append(line(-16, -6, -12, 1, 0.9))
    return "".join(s)


def mill(acc=OUT_ACC):
    s = []
    s.append(wob([(-14, 13), (-14, -8), (-7, -2), (-7, -8), (0, -2), (0, -8), (8, -2), (8, 13)],
                 True, "#f2e3c0", seed=7))
    s.append(rect(3, -12, 5, 10, "#e3cfa0", 8))
    s.append(circ(6, -14.5, 2, LIGHT, 0.9))
    s.append(circ(10, -15, 1.6, LIGHT, 0.9))
    s.append(path("M -9 13 L -9 6 Q -5.5 2.5 -2 6 L -2 13", LIGHT))
    s.append(path("M 14 3 Q 18.5 9 14 12 Q 9.5 9 14 3 Z", acc))
    return "".join(s)


def mint_tag(acc=ON_ACC):
    s = []
    s.append(wob([(-14, 0), (-7, -11), (11, -11), (11, 11), (-7, 11)], True, LIGHT, seed=11))
    s.append(circ(-6.5, 0, 1.8, ON_CARD, 0.9))
    for dx in (2.5, 7):
        s.append(line(dx, -6.5, dx - 0.8, 6.5, 1.0))
    for y in (-2.2, 2.2):
        s.append(line(-0.5, y, 9.5, y, 1.0))
    # small sparkle for "minted"
    s.append(path("M 12 -13 L 13 -10 L 16 -9 L 13 -8 L 12 -5 L 11 -8 L 8 -9 L 11 -10 Z", acc, 0.9))
    return "".join(s)


def tank(acc=ON_ACC):
    s = []
    s.append(path("M -12 -6 L -12 11 Q 0 16 12 11 L 12 -6", ON_CARD))
    s.append(f'<ellipse cx="0" cy="-6" rx="12" ry="4" fill="{LIGHT}" stroke="{INK}" '
             f'stroke-width="{SW}"/>')
    s.append(path("M -12 2 Q -6 -1 0 2 T 12 2", "none", 0.9))
    s.append(line(-12, 7, 12, 7, 0.8))
    s.append(wob([(14, -2), (17, -2), (17, 12), (14, 12)], True, "#e6e6e6", seed=3))
    s.append(path("M -4 -10 L -4 -14 L 4 -14", "none", 0.9))
    return "".join(s)


def truck_lock(acc=ON_ACC):
    s = []
    s.append(rect(-15, -3, 17, 12, LIGHT, 21))
    s.append(wob([(2, 1), (8, 1), (13, 5), (13, 9), (2, 9)], True, ON_CARD, seed=22))
    s.append(circ(-9, 11, 3, LIGHT))
    s.append(circ(8, 11, 3, LIGHT))
    # padlock
    s.append(path("M -9.5 -8 L -9.5 -11 Q -7 -14.5 -4.5 -11 L -4.5 -8", "none", 1.0))
    s.append(wob([(-11, -8), (-3, -8), (-3, -3), (-11, -3)], True, acc, seed=23, sw=1.0))
    # handover arrow
    s.append(path("M 5 -8 L 14 -8 M 11 -11 L 14 -8 L 11 -5", "none", 1.0))
    return "".join(s)


def _arrow(x1, y1, x2, y2, h=2.2):
    a = math.atan2(y2 - y1, x2 - x1)
    p1 = (x2 - h * math.cos(a - 0.5), y2 - h * math.sin(a - 0.5))
    p2 = (x2 - h * math.cos(a + 0.5), y2 - h * math.sin(a + 0.5))
    return path(f"M {_f(x1)} {_f(y1)} L {_f(x2)} {_f(y2)} M {_f(p1[0])} {_f(p1[1])} "
                f"L {_f(x2)} {_f(y2)} L {_f(p2[0])} {_f(p2[1])}", "none", 0.9)


def split_blocks(acc=ON_ACC):
    s = [rect(-15, -5.5, 11, 11, ON_CARD, 31)]
    for i, y in enumerate((-13, -3.5, 6)):
        s.append(rect(8, y, 8, 8, acc, 32 + i))
        s.append(_arrow(-3.5, 0, 6.5, y + 4))
    return "".join(s)


def merge_blocks(acc=ON_ACC):
    s = [rect(4, -5.5, 11, 11, acc, 41)]
    for i, y in enumerate((-13, -3.5, 6)):
        s.append(rect(-16, y, 8, 8, ON_CARD, 42 + i))
        s.append(_arrow(-7.5, y + 4, 2.5, 0))
    return "".join(s)


def snowflake(acc=ON_ACC):
    s = []
    for k in range(3):
        a = math.radians(90 + 60 * k)
        dx, dy = 13 * math.cos(a), 13 * math.sin(a)
        s.append(line(-dx, -dy, dx, dy, 1.2))
        for sgn in (1, -1):
            ex, ey = sgn * dx, sgn * dy
            bx, by = sgn * 8.5 * math.cos(a), sgn * 8.5 * math.sin(a)
            for t in (0.55, -0.55):
                b = a + (math.pi if sgn < 0 else 0) + t
                s.append(line(bx, by, bx + 4.2 * math.cos(b), by + 4.2 * math.sin(b), 1.0))
    s.append(circ(0, 0, 2.3, acc))
    return "".join(s)


def ship(acc=ON_ACC):
    s = []
    s.append(rect(-9, -4, 6, 7, acc, 51))
    s.append(rect(-3, -4, 6, 7, ON_CARD, 52))
    s.append(rect(-6, -10, 6, 6, LIGHT, 53))
    s.append(rect(5, -7, 7, 10, LIGHT, 54))
    s.append(rect(7, -11, 3, 4, "#cfcfcf", 55))
    s.append(wob([(-15, 3), (15, 3), (10, 11), (-11, 11)], True, "#e6e6e6", seed=56))
    s.append(path("M -16 14 Q -12 11.5 -8 14 T 0 14 T 8 14 T 16 14", "none", 1.0))
    return "".join(s)


def satellite(acc=ON_ACC):
    s = ['<g transform="rotate(-35)">']
    s.append(rect(-4, -4, 8, 8, LIGHT, 61))
    s.append(rect(-15, -2.8, 9.5, 5.6, "#cfe0e0", 62))
    s.append(rect(5.5, -2.8, 9.5, 5.6, "#cfe0e0", 63))
    s.append(line(-4, 0, -5.5, 0))
    s.append(line(4, 0, 5.5, 0))
    s.append(line(-10, -2.8, -10, 2.8, 0.7))
    s.append(line(10, -2.8, 10, 2.8, 0.7))
    s.append(path("M -2 4 Q 0 9 2 4", "none", 0.9))
    s.append('</g>')
    s.append(path("M -2 11 Q 2 13 6 10 M -4 14 Q 3 17 9 12", "none", 0.9))
    return "".join(s)


def stamp(acc=ON_ACC):
    s = [circ(0, -1, 9, LIGHT), circ(0, -1, 6.4, "none", 0.8)]
    s.append(path("M -3.6 -1 L -1 2 L 3.8 -4.2", "none", 1.4))
    s.append(path("M -9 12 Q -6 8 -3 12 T 3 12 T 9 12", "none", 0.9))
    return "".join(s)


def magnifier():
    return (circ(-3, -3, 7, "#dfeeee") + line(2, 2, 9, 9, 1.8))


# ------------------------------------------------- claim flow extras

def plot_polygon(fill="#e8d5a0", dots=True, seed=70):
    s = [wob([(-10, -5), (1, -9), (10, -3), (7, 7), (-8, 8)], True, fill, seed=seed)]
    if dots:
        for x, y in [(-4, -2), (2, -3), (5, 2), (-3, 3), (1, 3)]:
            s.append(circ(x, y, 0.9, INK, 0.5))
    return "".join(s)


def checklist():
    s = [wob([(-9, -11), (9, -11), (9, 11), (-9, 11)], True, LIGHT, seed=81)]
    for i, y in enumerate((-6, 0, 6)):
        s.append(path(f"M -6.5 {y} L -5 {y + 1.6} L -2.5 {y - 1.8}", "none", 1.0))
        s.append(line(0, y, 6.5, y, 1.0))
    return "".join(s)


def padlock(acc=ON_ACC):
    s = [path("M -6 -3 L -6 -8 Q 0 -16 6 -8 L 6 -3", "none", 1.4)]
    s.append(wob([(-9, -3), (9, -3), (9, 10), (-9, 10)], True, acc, seed=91))
    s.append(circ(0, 3, 1.7, LIGHT, 0.8))
    s.append(line(0, 4, 0, 7, 1.0))
    return "".join(s)


def envelope(acc=OUT_ACC):
    s = [wob([(-12, -8), (12, -8), (12, 8), (-12, 8)], True, LIGHT, seed=95)]
    s.append(path("M -12 -8 L 0 1 L 12 -8", "none", 1.0))
    s.append(circ(0, 3, 3.3, acc, 0.9))
    return "".join(s)
