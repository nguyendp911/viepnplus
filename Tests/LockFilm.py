"""Draws the moving pictures of the lock screen widgets into fonts: the ten digits are ten pictures.
A timer text then turns one page every second, without the app. Everything is drawn here, nothing is downloaded."""
import math, sys
from pathlib import Path
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

TAU = 2 * math.pi


def area(points):
    return sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(points, points[1:] + points[:1])) / 2


def dot(x, y, r, n=20):
    return [(x + r * math.cos(TAU * i / n), y + r * math.sin(TAU * i / n)) for i in range(n)]


def rnd(i, j):
    v = math.sin(i * 12.9898 + j * 78.233) * 43758.5453
    return v - math.floor(v)


def bezier(a, b, c, d, n=14):
    return [tuple((1 - t) ** 3 * a[k] + 3 * (1 - t) ** 2 * t * b[k] + 3 * (1 - t) * t * t * c[k] + t ** 3 * d[k] for k in (0, 1)) for t in (i / n for i in range(n))]


def move(points, x, y, turn=0.0, sx=1.0, sy=1.0):
    c, s = math.cos(turn), math.sin(turn)
    return [(x + px * sx * c - py * sy * s, y + px * sx * s + py * sy * c) for px, py in points]


# Each film gives (shape, hole) pairs for a page. x runs from 0 to `wide`, y from 0 at the top to 1.
def flame(f):
    def tongue(high, wide, sway, foot):
        tip, low = (0.5 + sway, foot - high), foot
        right = bezier(tip, (0.5 + sway + 0.02, tip[1] + high * 0.30), (0.5 + wide * 1.15, foot - high * 0.52), (0.5 + wide, foot - high * 0.26))
        right += bezier((0.5 + wide, foot - high * 0.26), (0.5 + wide * 0.92, low - 0.02), (0.5 + wide * 0.45, low), (0.5, low))
        left = bezier((0.5, low), (0.5 - wide * 0.45, low), (0.5 - wide * 0.92, low - 0.02), (0.5 - wide, foot - high * 0.26))
        left += bezier((0.5 - wide, foot - high * 0.26), (0.5 - wide * 1.05, foot - high * 0.56), (0.5 + sway - 0.12, tip[1] + high * 0.36), tip)
        return right + left
    sway = [0, 0.09, 0.02, -0.08, -0.03, 0.07, -0.06, 0.05, -0.09, 0.03][f]
    high = [0.90, 0.80, 0.92, 0.78, 0.88, 0.76, 0.93, 0.82, 0.86, 0.77][f]
    yield tongue(high, 0.29, sway, 0.96), False
    yield tongue(high * 0.46, 0.14, -sway * 0.5, 0.90), True


def wave(f):
    top = [(2 * i / 60, 0.13 + 0.055 * math.sin(TAU * (2 * i / 60 - f / 10)) + 0.022 * math.sin(TAU * (4 * i / 60 + 2 * f / 10))) for i in range(61)]
    yield top + [(2, 1), (0, 1)], False


def rays(f):
    yield dot(0.5, 0.5, 0.20, 36), False
    for i in range(8):
        a = TAU * (i + f / 10) / 8
        out = 0.43 + 0.045 * math.sin(TAU * f / 10 + i * math.pi)
        yield move([(0.27, -0.032), (out, -0.026), (out + 0.02, 0), (out, 0.026), (0.27, 0.032)], 0.5, 0.5, a), False


def heart(f):
    k = [1.0, 0.82, 0.96, 0.80, 0.99, 0.83, 0.97, 0.79, 0.98, 0.81][f]
    half = bezier((0, 0.42), (-0.26, 0.21), (-0.47, 0.02), (-0.47, -0.17)) + bezier((-0.47, -0.17), (-0.47, -0.42), (-0.12, -0.46), (0, -0.22))
    yield move(half + [(-x, y) for x, y in reversed(half)][:-1], 0.5, 0.52, 0, k, k), False


def orbit(f):
    for j in range(5):
        a = TAU * (f / 10 - j * 0.032) - math.pi / 2
        yield dot(0.5 + 0.455 * math.cos(a), 0.5 + 0.455 * math.sin(a), 0.043 - 0.0075 * j), False


def needle(f):
    a = math.radians([0, 9, 4, -7, -10, -3, 6, 8, -2, -6][f])
    yield move([(0, -0.44), (0.30, 0.36), (0, 0.20), (-0.30, 0.36)], 0.5, 0.5, a), False


PETAL = bezier((0, 1), (-1.15, 0.45), (-0.95, -0.9), (-0.30, -1), 8) + [(-0.30, -1), (0, -0.52), (0.30, -1)] + bezier((0.30, -1), (0.95, -0.9), (1.15, 0.45), (0, 1), 8)


def petals(f):
    for i in range(6):
        fall = (rnd(i, 1) + f / 10) % 1
        x = 2.35 * (i + 0.2 + 0.6 * rnd(i, 2)) / 6 + 0.07 * math.sin(TAU * f / 10 + i)
        flat = 0.62 + 0.38 * abs(math.cos(math.pi * f / 10 + i))
        yield move(PETAL, x, -0.10 + 1.2 * fall, i + TAU * f / 10 * (1 if i % 2 else -1), (0.078 + 0.024 * rnd(i, 3)) * flat, 0.092 + 0.028 * rnd(i, 3)), False


def stars(f):
    for i in range(11):
        light = 0.5 + 0.5 * math.sin(TAU * f / 10 * (1 + i % 2) + i * 1.9)
        r = (0.03 + 0.055 * rnd(i, 4)) * (0.25 + 0.75 * light)
        x, y = 2.35 * (i + 0.15 + 0.7 * rnd(i, 5)) / 11, 0.08 + 0.84 * rnd(i, 6)
        yield [(x + (r if k % 2 == 0 else r * 0.24) * math.cos(TAU * k / 8), y + (r if k % 2 == 0 else r * 0.24) * math.sin(TAU * k / 8)) for k in range(8)], False


def rain(f):
    for i in range(16):
        fall = (rnd(i, 7) + 3 * f / 10) % 1
        x, y, long = 2.35 * (i + rnd(i, 8)) / 16, -0.2 + 1.4 * fall, 0.13 + 0.08 * rnd(i, 9)
        yield [(x, y), (x + 0.013, y), (x - 0.013, y + long), (x - 0.026, y + long)], False


def flies(f):
    for i in range(10):
        a = TAU * f / 10
        x = 2.35 * (i + 0.2 + 0.6 * rnd(i, 10)) / 10 + 0.075 * math.sin(a + i * 2.1)
        y = 0.12 + 0.76 * rnd(i, 11) + 0.08 * math.cos(a + i * 1.3)
        light = 0.5 + 0.5 * math.sin(a * (1 + i % 3) + i * 2.4)
        yield dot(x, y, 0.012 + (0.022 + 0.014 * rnd(i, 12)) * light, 14), False


FILMS = [("Flame", flame, 1), ("Wave", wave, 2), ("Rays", rays, 1), ("Heart", heart, 1), ("Orbit", orbit, 1), ("Needle", needle, 1),
         ("Petals", petals, 2.35), ("Stars", stars, 2.35), ("Rain", rain, 2.35), ("Flies", flies, 2.35)]


def build(folder):
    for name, film, wide in FILMS:
        family = "VieLock" + name
        digits = [f"page{n}" for n in range(10)]
        order = [".notdef", "space"] + digits
        glyphs = {g: TTGlyphPen(None).glyph() for g in order}
        seen = set()
        for number, digit in enumerate(digits):
            pen = TTGlyphPen(None)
            # The timer counts down, so nine comes before eight.
            for shape, hole in film((10 - number) % 10):
                points = [(round(x * 1024), round(832 - y * 1024)) for x, y in shape]
                points = [p for i, p in enumerate(points) if p != points[i - 1]]
                assert len(points) > 2, name
                # Outlines run clockwise, holes the other way.
                if (area(points) < 0) == hole:
                    points.reverse()
                pen.moveTo(points[0])
                for p in points[1:]:
                    pen.lineTo(p)
                pen.closePath()
            glyphs[digit] = pen.glyph()
            seen.add(tuple(glyphs[digit].coordinates))
        assert len(seen) >= 7, name
        advance = round(1024 * wide)
        fb = FontBuilder(1024, isTTF=True)
        fb.setupGlyphOrder(order)
        fb.setupCharacterMap({**{48 + i: d for i, d in enumerate(digits)}, 32: "space", 58: "space"})
        fb.setupGlyf(glyphs)
        fb.setupHorizontalMetrics({g: (advance, getattr(glyphs[g], "xMin", 0) or 0) for g in order})
        fb.setupHorizontalHeader(ascent=832, descent=-192, lineGap=0)
        fb.setupNameTable(dict(familyName=family, styleName="Regular", fullName=family, uniqueFontIdentifier=family + "-1", psName=family))
        fb.setupOS2(sTypoAscender=832, sTypoDescender=-192, usWinAscent=832, usWinDescent=192)
        fb.setupPost()
        fb.save(str(Path(folder) / (family + ".ttf")))
    print("Ten pages each for the lock widgets:", ", ".join(n for n, _, _ in FILMS))


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else "Shared")
