"""The memory house: a three-bay Vietnamese house with its yard, modelled and lit here, shown by App/Home*.swift.

python house.py OUT FONTS [samples]     writes OUT/House.vhus, OUT/House.jpg (painted panels) and two tiles
Lights are measured per point and kept apart, so that the app can turn each of them on: open sky, the lamps in
the rooms, the candles of the altar and the lanterns under the eaves."""
import json, math, os, struct, sys
import numpy as np
from shape import v, unit, rgb, rot, aim, Mesh, rbox, lathe, tube, sphere, grid, fbm

R = np.random.default_rng(12)
W, FLOOR, BACK, DOOR = 3.2, .32, -4.25, -1.15           # half width, height of the floor, back wall, line of the doors
RIDGE, EAVE = v(4.55, -2.15), v(2.50, .62)               # height and depth of the ridge and of the front eave
WOOD, DARK, PLANK, GOLD = rgb(0x7A4527), rgb(0x55301C), rgb(0x9A6238), rgb(0xD9A441)
CLAY, CREAM, OCHRE, JADE = rgb(0xB5664A), rgb(0xF4E7CB), rgb(0xEDBE62), rgb(0x2F7F6B)
FIRM = {"home", "yard", "tet"}
SETS, ANCHORS, LAMPS = {}, {}, {"lamp": [], "candle": [], "lantern": []}


def put(kind, mesh, colour, at=(0, 0, 0), turn=None, group="home", vary=.0, seed=None):
    p, n, u, t = mesh
    c = np.tile(colour, (len(p), 1)) if np.ndim(colour) == 1 else np.array(colour)
    if vary: c = c * (1 + R.uniform(-vary, vary))
    SETS.setdefault((group, kind), Mesh()).add(p, n, np.clip(c, 0, 1), u, t, turn, at)


def box(kind, colour, x, y, z, w, h, d, bevel=.012, turn=None, group="home", vary=0., step=.3, long=None):
    """Placed by the middle of its foot."""
    m = rbox(w, h, d, bevel, step, long=long)
    put(kind, m, colour, (x, y + h / 2, z), turn, group, vary)


def anchor(name, at, yaw=0., w=0., h=0.): ANCHORS.setdefault(name, []).append([round(float(q), 4) for q in (*at, yaw, w, h)])


def roof_y(z):
    """Height of the front slope over a depth, with a gentle sag."""
    k = (z - RIDGE[1]) / (EAVE[1] - RIDGE[1]); return RIDGE[0] + (EAVE[0] - RIDGE[0]) * k - .16 * math.sin(math.pi * min(1, max(0, k)))
def roof_lift(x): return .13 * max(0, abs(x) / (W + .45) - .55) ** 2 / .2


# ---------------------------------------------------------------- the house

def base():
    box("stone", rgb(0xB9AC97), 0, 0, -1.95, 2 * W + .7, FLOOR - .05, 5.3, .03, vary=.0, step=.25)
    box("stone", rgb(0xCDBFA8), 0, FLOOR - .07, -1.95, 2 * W + .8, .07, 5.4, .02, step=.2)
    for i, (d, h) in enumerate(((.62, .20), (.32, .10))): box("stone", rgb(0xC6B8A1), 0, 0 if i else 0, .75 + .32 * i / 1 - .0, 2.3, h, .34 if i else .36, .02, step=.2)
    n = 9
    for i in range(int((2 * W + .6) / .36)):                 # square tiles, warm red
        for j in range(14):
            x = -W - .3 + .18 + i * .36; z = -4.42 + j * .36
            c = CLAY * (.86 + .10 * R.random()) * v(1.02, 1.0, .98)
            put("glaze", rbox(.350, .022, .350, .006, .18), c, (x + .02, FLOOR + .008, z))


def walls():
    def sheet(a, b, colour, nu, nv, flip=False):            # flat wall between two corners given as bottom-left, top-right along a plane
        a, b = np.array(a, float), np.array(b, float)
        f = lambda s, t: np.stack([a[0] + (b[0] - a[0]) * s, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * s], -1)
        m = grid(f, nu, nv); p = m[0]; dirt = np.clip(1 - .10 * np.exp(-(p[:, 1] - FLOOR) / .25) - .04 * (1 + fbm(p, .9, 3)), 0, 1)
        put("plaster", (m[0], m[1], p[:, [0, 1]] * .7 + p[:, [2, 2]] * .7, m[3]), colour * dirt[:, None])
    top = 2.62
    sheet((-W, FLOOR, BACK), (W, top + .05, BACK), CREAM, 40, 16)
    for s in (-1, 1):
        x = s * W
        inner = [(x - s * .06, FLOOR, BACK), (x - s * .06, top, DOOR)]; outer = [(x + s * .06, 0.27, BACK - .06), (x + s * .06, top, DOOR + .06)]
        if s < 0: sheet((inner[0][0], FLOOR, DOOR), (inner[0][0], top, BACK), CREAM, 20, 16); sheet((outer[0][0], .27, BACK - .06), (outer[0][0], top, DOOR + .06), OCHRE, 20, 16)
        else: sheet((inner[0][0], FLOOR, BACK), (inner[0][0], top, DOOR), CREAM, 20, 16); sheet((outer[0][0], .27, DOOR + .06), (outer[0][0], top, BACK - .06), OCHRE, 20, 16)
        box("plaster", OCHRE * .97, x, FLOOR - .05, DOOR + .03, .13, top - FLOOR + .05, .06, .02)
        # the gable up to the ridge, both faces
        for off, tone, way in ((-s * .06, CREAM, -s), (s * .06, OCHRE, s)):
            z0, z1 = BACK - .06, .02; n = 14; P = []; T = []
            for i in range(n + 1):
                z = z0 + (z1 - z0) * i / n; y = min(roof_y(z) if z > RIDGE[1] else roof_y(2 * RIDGE[1] - z), 9) - .06
                P += [(x + off, top - .0, z), (x + off, max(top + .005, (top + y) / 2), z), (x + off, max(top + .01, y), z)]
            P = np.array(P)
            for i in range(n):
                for k in range(2): a, b = i * 3 + k, i * 3 + k + 3; T += [(a, b, b + 1), (a, b + 1, a + 1)] if way < 0 else [(a, b + 1, b), (a, a + 1, b + 1)]
            put("plaster", (P, np.tile(v(way, 0, 0), (len(P), 1)), P[:, [2, 1]] * .7, np.array(T)), tone * .97)
        # round brick lattice, an air hole in the gable
        put("clay", lathe([(.30, -.03), (.33, 0), (.30, .03), (.24, .03), (.24, -.03)], 28), CLAY, (x + s * .07, 3.25, RIDGE[1]), rot("z", math.pi / 2))


def column(x, z, top, r=.095):
    y0 = FLOOR + .02
    put("stone", lathe([(.17, 0), (.18, .03), (.18, .07), (.13, .12), (.10, .13)], 20), rgb(0xBDB09A), (x, y0, z))
    put("wood", lathe([(r * .92, .12), (r * 1.06, .7), (r * 1.04, 1.4), (r * .86, top - y0)], 18, .3), WOOD * .92, (x, y0, z), vary=.05)


COLS = (-W + .05, -1.22, 1.22, W - .05)


def frame():
    for x in COLS:
        column(x, -.12, roof_y(-.12) - .10); column(x, DOOR, roof_y(DOOR) - .1, .10)
        box("wood", WOOD * .8, x, 2.33, -.62, .10, .15, 1.1, .02)
        # carved bracket under the eave
        a = np.linspace(0, 1, 9); p = np.stack([np.full(9, x), 2.36 - .34 * (1 - a) ** 2 + .05 * a, -.10 + .58 * a], 1); put("wood", tube(p, .05 - .018 * a, 8), WOOD * .9)
        if abs(x) < 2: column(x, -3.35, 2.75, .10)
    for z, y in ((-.12, 2.30), (DOOR, 2.36)): box("wood", WOOD * .85, 0, y, z, 2 * W + .2, .16, .11, .02)
    box("wood", WOOD * .75, 0, 2.52, -3.35, 2 * W, .15, .12, .02)
    for x in COLS:                                          # roof trusses
        for s in (1, -1):
            z1 = .45 if s > 0 else BACK; pts = [(x, (roof_y(z) if s > 0 else roof_y(2 * RIDGE[1] - z)) - .13, z) for z in np.linspace(RIDGE[1], z1, 9)]
            put("wood", tube(pts, .055, 6), WOOD * .7)
        box("wood", WOOD * .75, x, 2.60, -2.2, .11, .15, 2.9, .02)
    for i in range(7):
        z = RIDGE[1] + (EAVE[1] - .1 - RIDGE[1]) * (i + .2) / 6.6
        for q in (z, 2 * RIDGE[1] - z):
            if q > BACK - .3: put("wood", tube([(-W - .4, roof_y(z) - .06 + roof_lift(W + .4), q), (-W * .5, roof_y(z) - .06, q), (0, roof_y(z) - .06, q), (W * .5, roof_y(z) - .06, q), (W + .4, roof_y(z) - .06 + roof_lift(W + .4), q)], .034, 6), WOOD * .7)


def lattice(w, h, group="home"):
    """One door leaf, standing on its foot at the origin, facing z."""
    parts = []
    def b(x, y, ww, hh, d, tone, kind="wood"): parts.append((kind, rbox(ww, hh, d, .006, .3), tone, v(x, y + hh / 2, 0)))
    for s in (-1, 1): b(s * (w / 2 - .025), 0, .05, h, .045, WOOD)
    for y in (0, .62, .78, h - .30, h - .06): b(0, y, w - .1, .055, .042, WOOD)
    b(0, .05, w - .1, .58, .018, PLANK * .92); b(0, .13, w - .20, .42, .034, WOOD * 1.05)
    b(0, h - .25, w - .1, .20, .018, PLANK * .92)
    y0, y1 = .835, h - .30; n = 4
    for i in range(1, n): b(-w / 2 + .05 + (w - .1) * i / n, y0, .013, y1 - y0, .020, WOOD * 1.1)
    k = 7
    for i in range(1, k): b(0, y0 + (y1 - y0) * i / k - .006, w - .1, .013, .020, WOOD * 1.1)
    return parts


def doors():
    h = 1.94
    box("wood", WOOD * .8, 0, FLOOR + .015, DOOR, 2 * W - .1, .10, .12, .02)
    for a, b in zip(COLS, COLS[1:]):
        for x, s in ((a + .12, 1), (b - .12, -1)):
            for i, (yaw, off) in enumerate(((1.30, 0), (1.52, .045))):
                T = rot("y", -s * yaw); w = .46
                for kind, m, tone, at in lattice(w, h): put(kind, m, tone, v(x + s * off, FLOOR + .10, DOOR + .06) + (T @ (at + v(s * w / 2, 0, 0))) * 1, T)
        # carved valance between the columns
        n = 26; mid = (a + b) / 2; half = (b - a) / 2 - .1; P = []
        def f(s, t): e = np.abs(2 * s - 1); low = 2.30 - .10 - .16 * e ** 3 - .035 * np.abs(np.sin(s * math.pi * 7)); return np.stack([mid + half * (2 * s - 1), low + (2.37 - low) * t, np.full_like(s, DOOR + .03)], -1)
        put("wood", grid(f, n, 3), PLANK * .95); m = grid(lambda s, t: f(1 - s, t) - v(0, 0, .03), n, 3); put("wood", m, PLANK * .8)
        put("gold", tube(f(np.linspace(0, 1, 40), np.zeros(40)) + v(0, 0, .0), .011, 5), GOLD * .9)


def roof():
    a, b = W + .48, .0
    def under(s, t):
        x = (2 * s - 1) * a; z = EAVE[1] + (RIDGE[1] - EAVE[1]) * t; y = np.vectorize(roof_y)(z) + np.vectorize(roof_lift)(x); return np.stack([x, y - .025, z], -1)
    p, n, u, t = grid(under, 30, 14); put("wood", (p, -n, p[:, [0, 2]], np.array(t)[:, ::-1]), PLANK * .72)
    back = lambda s, t: under(1 - s, t) * v(1, 1, -1) + v(0, 0, 2 * RIDGE[1])
    p, n, u, t = grid(back, 30, 14); put("wood", (p, -n, p[:, [0, 2]], np.array(t)[:, ::-1]), PLANK * .72)
    p, n, u, t = grid(lambda s, q: back(s, q) + v(0, .05, 0), 30, 14); put("clay", (p, n, p[:, [0, 2]], t), CLAY * .8)
    p, n, u, t = grid(lambda s, q: under(s, q) + v(0, .034, 0), 30, 14); put("clay", (p, n * np.sign(n[:, 1:2] + 1e-9), p[:, [0, 2]], t), CLAY * .34)   # no light between the tiles
    # fish-scale tiles, laid from the eave up
    slope = np.linspace(EAVE[1] + .02, RIDGE[1], 400); ys = np.array([roof_y(z) for z in slope]); run = np.r_[0, np.cumsum(np.hypot(np.diff(slope), np.diff(ys)))]
    wide, show, long = .205, .178, .30; rows = int(run[-1] / show); cols = int(2 * a / wide)
    e = np.linspace(-1, 1, 7); q = np.linspace(0, 1, 4)
    for r in range(rows + 1):
        d = min(run[-1] - .02, r * show); z, y = np.interp(d, run, slope), np.interp(d, run, ys); z2, y2 = np.interp(min(run[-1], d + .1), run, slope), np.interp(min(run[-1], d + .1), run, ys)
        up = unit(v(0, y2 - y + 1e-6, z2 - z - 1e-6)); out = np.cross(v(1, 0, 0), -up); out = out if out[1] > 0 else -out
        for c in range(cols + 1):
            x = -a + .1 + c * wide + (wide / 2 if r % 2 else 0)
            if x > a - .02: continue
            tone = CLAY * (.80 + .34 * R.random()) * v(1, 1 - .05 * R.random(), 1 - .10 * R.random())
            if R.random() < .06: tone = tone * v(.72, .74, .72)
            moss = max(0, fbm(np.array([[x, 0, z]]), .7, 9)[0] - .35); tone = tone * (1 - moss * .5) + rgb(0x7C8446) * moss * .4
            P = []
            for s in q:
                for k in e:                                  # rounded lip, a slight barrel, lifted off the row below
                    lip = .075 * (1 - math.sqrt(max(0, 1 - .92 * k * k))); along = lip * (1 - s) + long * s; high = .052 * (1 - s) + .004 + .012 * (1 - k * k)
                    P.append(v(x + k * wide * .485, y + roof_lift(x), z) + up * (along - .05) + out * high)
            top = np.array(P); lipd = top[:7] - out * .030 ; m = 7; T = []
            for i in range(3):
                for k in range(6): a0 = i * m + k; T += [(a0, a0 + 1, a0 + m + 1), (a0, a0 + m + 1, a0 + m)]
            N = np.tile(out, (len(top), 1)) + np.tile(e, 4)[:, None] * v(.22, 0, 0) - up * .0; l = len(top)
            full = np.r_[top, top[:7], lipd]; front = np.stack([e * .8, np.full(7, .1), np.zeros(7)], 1) - up * .9; NN = np.r_[unit(N), unit(front), unit(front - v(0, .2, 0))]
            for k in range(6): T += [(l + 7 + k, l + 8 + k, l + k + 1), (l + 7 + k, l + k + 1, l + k)]
            put("clay", (full, NN, full[:, [0, 2]] + r * .13, T), tone)
    # ridge: a plaster crest with tile caps and curled ends
    xs = np.linspace(-a + .03, a - .03, 40); line = np.array([(x, RIDGE[0] + roof_lift(x) + .10, RIDGE[1]) for x in xs])
    for i in range(len(xs) - 1):
        m = (line[i] + line[i + 1]) / 2; d = line[i + 1] - line[i]; T = rot("z", math.atan2(d[1], d[0]))
        put("plaster", rbox(np.linalg.norm(d) + .004, .20, .13, .01, .3), CREAM * .93, m - v(0, .02, 0), T)
        put("clay", lathe([(.0, -.088), (.085, -.088), (.095, .088), (0, .088)], 14), CLAY * (.85 + .2 * R.random()), m + v(0, .09, 0), T @ rot("z", -math.pi / 2))
    for s in (-1, 1):
        k = np.linspace(0, 1, 22); ang = k * 4.4; rad = .30 * (1 - .74 * k); c = v(s * (a - .02), RIDGE[0] + roof_lift(a) + .42, RIDGE[1])
        p = c + np.stack([s * rad * np.sin(ang), -rad * np.cos(ang), np.zeros(22)], 1); put("plaster", tube(p, .075 - .045 * k, 10), CREAM * .95)
        # verge along the gable
        for sg in (1, -1):
            zz = np.linspace(RIDGE[1], EAVE[1] - .02, 16); pts = [(s * (a - .02), roof_y(z) + roof_lift(a) + .07, z if sg > 0 else 2 * RIDGE[1] - z) for z in zz]; put("plaster", tube(pts, .062, 8), CREAM * .92)
    put("clay", lathe([(0, 0), (.13, 0), (.15, .04), (.10, .10), (.16, .20), (.11, .32), (.03, .40), (0, .44)], 18), CLAY * .9, (0, RIDGE[0] + .27, RIDGE[1]))


# ---------------------------------------------------------------- inside

def paint(name, x0, y0, x1, y1): return dict(u0=x0 / 1024, u1=x1 / 1024, v0=y0 / 1024, v1=y1 / 1024)
ART = dict(left=paint("l", 0, 0, 160, 820), right=paint("r", 160, 0, 320, 820), board=paint("b", 340, 0, 1010, 200), carve=paint("c", 340, 212, 1010, 556), luck=paint("p", 340, 570, 590, 820),
           mat=paint("m", 604, 570, 1010, 976), calm=paint("w", 0, 840, 320, 1010))


def panel(name, at, w, h, turn=None, group="home", steps=6):
    q = ART[name]; f = lambda s, t: np.stack([(s - .5) * w, (t - .5) * h, 0 * s], -1); p, n, u, t = grid(f, max(2, int(w / .15)), max(2, int(h / .15)))
    u = np.stack([q["u0"] + (q["u1"] - q["u0"]) * u[:, 0], q["v1"] + (q["v0"] - q["v1"]) * u[:, 1]], 1); put("art", (p, n, u, t), v(1, 1, 1), at, turn, group)


def altar():
    z = BACK + .42; y = FLOOR + .02
    box("lacquer", DARK, 0, y, z, 1.62, .94, .60, .02); box("lacquer", DARK * 1.25, 0, y + .94, z, 1.82, .07, .70, .02); box("lacquer", DARK * 1.1, 0, y, z, 1.74, .09, .66, .02)
    panel("carve", v(0, y + .52, z + .305), 1.50, .74); put("gold", tube([(-.89, y + .975, z + .355), (.89, y + .975, z + .355)], .009, 6), GOLD)
    box("lacquer", DARK * 1.1, 0, y + 1.01, z - .17, 1.52, .20, .28, .015); top = y + 1.01; back = top + .20
    put("gold", tube([(-.75, back - .02, z - .025), (.75, back - .02, z - .025)], .008, 6), GOLD)
    # incense bowl with its sticks
    put("glaze2", lathe([(0, 0), (.07, 0), (.075, .02), (.055, .04), (.10, .085), (.108, .13), (.115, .15), (.10, .155), (.092, .13), (0, .125)], 26), rgb(0xE9EEF0), (0, top, z + .12))
    for i in range(9):
        a = i * 2.4; d = v(math.cos(a) * .10, 1, math.sin(a) * .10); p0 = v(math.cos(a) * .045 * math.sqrt(i / 9), .12, math.sin(a) * .045 * math.sqrt(i / 9)) + v(0, top, z + .12); l = .24 if i < 3 else .06 + .05 * R.random()
        put("matte", tube([p0, p0 + d * l], .0035, 5), rgb(0xB03A28) if i > 2 else rgb(0xB88A3C))
        if i < 3: anchor("smoke", p0 + d * l)
    for s in (-1, 1):                                       # candlesticks
        put("brass", lathe([(0, 0), (.065, 0), (.07, .02), (.025, .05), (.018, .12), (.035, .15), (.016, .19), (.016, .24), (.05, .27), (.045, .285), (0, .285)], 20), GOLD, (s * .36, top, z + .10))
        put("matte", lathe([(0, 0), (.022, 0), (.021, .15), (0, .155)], 12), rgb(0xC6352B), (s * .36, top + .28, z + .10)); anchor("flame", (s * .36, top + .45, z + .10)); LAMPS["candle"].append(((s * .36, top + .52, z + .18), .035, 1.0))
        # flower vases
        put("glaze2", lathe([(0, 0), (.05, 0), (.085, .08), (.09, .14), (.045, .23), (.04, .27), (.06, .30), (.045, .295), (0, .2)], 22), rgb(0xDDE8EC), (s * .70, back - .20, z + .10))
        for i in range(9):
            a = i * 2.4; d = unit(v(math.cos(a) * .5, 1, math.sin(a) * .5 + .15)); p0 = v(s * .70, back + .08, z + .10); L = .20 + .10 * R.random(); put("leaf", tube([p0, p0 + d * L], .005, 4), rgb(0x4F7A35))
            bloom(p0 + d * (L + .01), d, .055, [rgb(0xF2B32A), rgb(0xF7D25A)][i % 2], 9)
    fruit(v(-.0, back, z - .17), 1.0)
    for x in (-.52, .52): anchor("portrait", (x, FLOOR + 1.93, BACK + .05), 0, .33, .435)
    anchor("portrait", (0, FLOOR + 1.95, BACK + .05), 0, .38, .50)
    # the board above, and a pair of couplets on the columns
    box("lacquer", rgb(0x7C1F16), 0, FLOOR + 2.32, BACK + .10, 1.70, .46, .05, .02); panel("board", v(0, FLOOR + 2.55, BACK + .129), 1.56, .36)
    for s in (-1, 1): box("lacquer", rgb(0x7C1F16), s * .97, FLOOR + .95, BACK + .05, .25, 1.16, .03, .012); panel("left" if s < 0 else "right", v(s * .97, FLOOR + 1.53, BACK + .068), .215, 1.10)
    anchor("altar", (0, FLOOR + 1.35, z), 0, 1.9, 1.6)


def bloom(at, d, r, colour, petals=5, group="home"):
    T = aim(d); P, N, TT = [], [], []
    for i in range(petals):
        a = i * 2 * math.pi / petals; c, s = math.cos(a), math.sin(a); b = len(P)
        for rr, w, y in ((.12, 0, 0), (.62, .34, .10), (.62, -.34, .10), (1, 0, .16)):
            x, z = rr * c - w * s, rr * s + w * c; P.append((x * r, y * r, z * r)); N.append((-c * .3, 1, -s * .3))
        TT += [(b, b + 1, b + 3), (b, b + 3, b + 2)]
    P = np.array(P); put("petal", (P, unit(np.array(N)), P[:, [0, 2]], [t[::-1] if False else t for t in TT]), np.clip(colour * (1.0 + .0), 0, 1), at, T, group)
    m = sphere(r * .20, 7, 4); put("petal", m, rgb(0xE79A1C), np.asarray(at) + T @ v(0, r * .10, 0), None, group)


def fruit(at, s):
    """The tray of five fruits."""
    put("brass", lathe([(0, 0), (.11, 0), (.12, .02), (.05, .05), (.05, .08), (.21, .13), (.225, .15), (.20, .15), (0, .125)], 28, scale=1), GOLD * .95, at)
    for i in range(7):                                      # a hand of green bananas holds the rest
        a = -1.25 + i * .417; k = np.linspace(0, 1, 9); p = np.stack([np.sin(a) * (.05 + .15 * np.sin(k * 1.9)), .15 + .02 * np.cos(a * 2) + .20 * k ** 1.5, np.cos(a) * (.04 + .13 * np.sin(k * 1.9))], 1); put("fruit", tube(p, .030 * np.sin(np.clip(k * 2.9 + .22, 0, math.pi)) ** .5 + .003, 8), mixc(rgb(0x7FA23A), rgb(0xD9C53F), .3 * R.random()), at)
    put("fruit", lumpy(sphere((.085, .10, .085), 20, 14), .05, 5), rgb(0xF0B429), at + v(0, .30, .0)); put("leaf", tube([(0, .39, 0), (.01, .43, 0)], .008, 5), rgb(0x4F7A35), at)
    for x, y, zz, r, c in ((-.10, .235, .07, .050, 0xE5711D), (.10, .235, .07, .050, 0xE5711D), (0, .215, .13, .050, 0xE8821F), (-.05, .20, .16, .040, 0xC8322A), (.075, .20, .145, .042, 0xD23A2C), (-.13, .27, -.02, .045, 0xE5711D), (.13, .27, -.02, .045, 0xC8322A)): put("fruit", sphere(r, 14, 10), rgb(c), at + v(x, y, zz))


def mixc(a, b, k): return a * (1 - k) + b * k
def lumpy(m, k, seed):
    p, n, u, t = m; return p * (1 + k * fbm(p / max(1e-6, np.abs(p).max()), 1.6, seed)[:, None]), n, u, t


def lamp(x, z, y=2.42, hook=2.62):
    put("matte", tube([(x, hook, z), (x, y + .12, z)], .008, 5), DARK); put("wood", lathe([(.02, .12), (.10, .08), (.16, .02), (.165, 0), (.15, .0)], 20), WOOD)
    put("shade", lathe([(.09, -.24), (.155, -.16), (.17, -.07), (.15, .01)], 24), rgb(0xFFE7B8), (x, y, z)); put("shade", tuple(q if i != 1 else -q for i, q in enumerate(lathe([(.085, -.24), (.15, -.16), (.165, -.07), (.145, .01)], 24))), rgb(0xFFE7B8), (x, y, z))
    LAMPS["lamp"].append(((x, y - .10, z), .10, 1.0))


def rooms():
    lamp(-2.2, -2.45); lamp(0, -2.60, 2.95, 4.2); lamp(2.2, -2.45)
    # left bay: the picture wall over a long bench and a tea table
    z = BACK + .05; spots = [(-2.68, 1.98, .52, .40), (-2.06, 2.02, .48, .48), (-1.50, 2.01, .40, .30), (-2.72, 1.50, .44, .34), (-2.12, 1.45, .56, .42), (-1.52, 1.46, .40, .50)]
    for x, y, w, h in spots: anchor("photo", (x, y + .0, z), 0, w, h)
    y = FLOOR + .02
    box("wood", WOOD, -2.2, y + .36, BACK + .62, 1.66, .055, .52, .015)
    for sx in (-1, 1):
        for sz in (-1, 1): box("wood", WOOD * .9, -2.2 + sx * .76, y, BACK + .62 + sz * .21, .06, .37, .06, .012)
    box("wood", WOOD * .95, -2.2, y + .42, BACK + .40, 1.62, .30, .04, .012); [box("wood", PLANK, -2.2 + (i - 1) * .50, y + .47, BACK + .425, .36, .17, .03, .01) for i in range(3)]
    for s in (-1, 1): box("wood", WOOD, -2.2 + s * .79, y + .41, BACK + .62, .05, .24, .48, .015)
    box("wood", WOOD, -2.2, y + .33, BACK + 1.42, .95, .045, .52, .015); box("wood", WOOD * .9, -2.2, y + .10, BACK + 1.42, .80, .03, .40, .01)
    for sx in (-1, 1):
        for sz in (-1, 1): box("wood", WOOD * .9, -2.2 + sx * .42, y, BACK + 1.42 + sz * .21, .05, .34, .05, .01)
    t = v(-2.2, y + .375, BACK + 1.42)
    put("glaze2", lathe([(0, 0), (.05, 0), (.095, .045), (.10, .085), (.055, .125), (.035, .13), (.015, .15), (.018, .165), (0, .175)], 22), rgb(0xF2F4F2), t); put("glaze2", tube([t + v(.08, .06, 0), t + v(.14, .08, 0), t + v(.165, .12, 0)], [.022, .015, .011], 8), rgb(0xF2F4F2))
    k = np.linspace(0, math.pi, 10); put("glaze2", tube(np.stack([-.085 - .05 * np.sin(k), .035 + .07 * k / math.pi, 0 * k], 1) + t, .009, 6), rgb(0x3E6EA8))
    for i, (dx, dz) in enumerate(((.24, .10), (.30, -.10), (-.24, .11), (-.28, -.08))): put("glaze2", lathe([(0, 0), (.02, 0), (.036, .035), (.040, .055), (.034, .05), (0, .012)], 16), rgb(0xF2F4F2), t + v(dx, 0, dz))
    # right bay: a broad bed-seat with its mat, radio on a cabinet, the chest in front
    x = 2.42
    box("wood", WOOD, x, y + .30, BACK + .78, 1.22, .09, 1.20, .02)
    for sx in (-1, 1):
        for sz in (-1, 1): put("wood", lathe([(0, 0), (.075, 0), (.06, .05), (.085, .16), (.06, .28), (.07, .31), (0, .31)], 14), WOOD * .9, (x + sx * .52, y, BACK + .78 + sz * .50))
    panel("mat", v(x, y + .3935, BACK + .78), 1.14, 1.12, rot("x", -math.pi / 2))
    for i, c in enumerate((0xB7352C, 0x2F7F6B)): p, n, u, t2 = sphere((.24, .085, .15), 18, 12); p = np.sign(p) * np.abs(p / v(.24, .085, .15)) ** .72 * v(.24, .085, .15); put("cloth", (p, n, u, t2), rgb(c), (x - .22 + .44 * i, y + .475, BACK + .36), rot("x", .5 - .1 * i))
    cx = 1.50; box("wood", WOOD * .95, cx, y, BACK + .30, .50, .72, .40, .015); box("wood", PLANK, cx, y + .06, BACK + .50, .20, .56, .02, .008); [put("brass", sphere(.014, 8, 6), GOLD, (cx + s * .035, y + .36, BACK + .52)) for s in (-1, 1)]
    box("wood", WOOD, cx, y + .72, BACK + .30, .56, .04, .46, .012); ry = y + .76
    box("lacquer", rgb(0x9A5A2C), cx, ry, BACK + .30, .40, .25, .17, .045); box("cloth", rgb(0xD9C49A), cx - .055, ry + .035, BACK + .383, .24, .18, .012, .005)
    for i in range(7): box("wood", DARK, cx - .055, ry + .050 + i * .025, BACK + .391, .235, .006, .006, .002)
    for i in range(2): put("brass", lathe([(0, 0), (.028, 0), (.026, .022), (0, .024)], 16), GOLD, (cx + .135, ry + .075 + i * .085, BACK + .383), rot("x", math.pi / 2))
    put("brass", tube([(cx + .15, ry + .24, BACK + .27), (cx + .27, ry + .60, BACK + .24)], [.005, .003], 6), rgb(0xD8D8D0)); anchor("radio", (cx, ry + .13, BACK + .30), 0, .5, .4)
    chest(v(2.05, y, -2.05)); anchor("calendar", (1.50, FLOOR + 1.62, BACK + .045), 0, .34, .50)
    # a window in the right bay
    wx, wy = 2.44, FLOOR + 1.18; box("wood", WOOD, wx, wy - .05, BACK + .03, 1.06, .08, .10, .012); box("wood", WOOD, wx, wy + .86, BACK + .03, 1.06, .08, .08, .012); [box("wood", WOOD, wx + s * .49, wy, BACK + .03, .08, .9, .08, .012) for s in (-1, 1)]
    put("pane", grid(lambda s, q: np.stack([wx + (s - .5) * .92, wy + .02 + .86 * q, 0 * s + BACK + .012], -1), 6, 6), rgb(0xFFFFFF)); [put("wood", lathe([(.016, 0), (.016, .88)], 8), JADE, (wx - .40 + i * .1, wy, BACK + .04)) for i in range(9)]
    # a clay jar of umbrellas by the wall, and a broom of rice straw
    put("glaze2", lathe([(0, 0), (.11, 0), (.15, .12), (.14, .34), (.12, .42), (.14, .45), (.115, .44), (0, .1)], 22), rgb(0x4F7DA0), (-2.92, y, -1.62))


def chest(at):
    T = rot("y", -.42); q = lambda kind, c, x, yy, z, w, h, d, b=.012: put(kind, rbox(w, h, d, b, .2), c, at + T @ v(x, yy + h / 2, z), T)
    q("lacquer", rgb(0x8E2A1D), 0, .04, 0, .74, .32, .44, .02)
    k = np.linspace(0, math.pi, 13); P = np.stack([np.cos(k) * .22, np.sin(k) * .14], 1); lid = []
    m = grid(lambda s, t: np.stack([(s - .5) * .75, .37 + .15 * np.sin(math.pi * t), .225 * np.cos(math.pi * t)], -1), 6, 12); put("lacquer", m, rgb(0x9C3020), at, T)
    for s in (-1, 1):
        a = np.linspace(0, math.pi, 13); f = np.stack([np.full(13, s * .375), .37 + .15 * np.sin(a), .225 * np.cos(a)], 1); c = v(s * .375, .37, 0); pts = np.r_[c[None], f]; tri = [(0, i + 1, i + 2) if s < 0 else (0, i + 2, i + 1) for i in range(12)]; put("lacquer", (pts, np.tile(v(s, 0, 0), (14, 1)), pts[:, [1, 2]], tri), rgb(0x8E2A1D), at, T)
        a2 = np.linspace(0, math.pi, 17); put("brass", tube(np.stack([np.full(17, s * .25), .372 + .156 * np.sin(a2), .232 * np.cos(a2)], 1), .012, 6), GOLD, at, T); q("brass", GOLD, s * .25, .05, .222, .035, .31, .012, .004)
    q("brass", GOLD, 0, .29, .226, .11, .14, .014, .006); put("brass", tube(np.stack([.03 * np.cos(a := np.linspace(0, math.pi, 9)), .30 + .03 * np.sin(a) - .02, 0 * a + .245], 1), .006, 6), GOLD * .8, at, T); q("lacquer", DARK, 0, 0, 0, .78, .05, .48, .012); anchor("chest", at + v(0, .28, 0), -.42, .8, .6)


# ---------------------------------------------------------------- the yard

def ground():
    n = 0
    for j in range(24):                                     # brick yard in running bond
        z = .56 + j * .205; row = 0
        for i in range(-10, 11):
            x = i * .41 + (.205 if j % 2 else 0)
            if abs(x) > 3.75 - .5 * max(0, (z - 3.6)) ** 1.5 * .35 or (abs(x) < 1.32 and z < 1.28): continue
            if math.hypot(x + 2.35, (z - 4.05)) < 1.22: continue
            c = CLAY * (.78 + .30 * R.random()) * v(1, 1 - .06 * R.random(), 1 - .1 * R.random()); put("brick", rbox(.392, .06, .188, .012, .25), c, (x, -.012 + R.uniform(-.003, .003), z), rot("y", R.uniform(-.008, .008)), "yard")
    # soil and grass, level near the house and rolling away
    def f(s, t):
        a = s * 2 * math.pi; r = 14 * t ** 1.7; x, z = r * np.sin(a), r * np.cos(a) + .5; far = np.clip((r - 6.5) / 7, 0, 1); q = np.stack([x, z * 0, z], -1).reshape(-1, 3)
        y = -.018 + far * (.30 * fbm(q, .22, 4).reshape(x.shape)) - far ** 2 * .7; return np.stack([x, y, z], -1)
    p, nn, u, t = grid(f, 96, 44); nn = nn * np.sign(nn[:, 1:2] + 1e-9); g = mixc(rgb(0x6E9A3E), rgb(0x86AC4A), .5 + .5 * fbm(p, .8, 7)[:, None]); soil = np.exp(-(np.maximum(0, np.maximum(np.abs(p[:, 0]) - 3.6, 0) + np.maximum(np.abs(p[:, 2] - .8) - 4.9, 0)) / .5) ** 2)[:, None]
    put("grass", (p, nn, p[:, [0, 2]] * .5, t), mixc(g, rgb(0x9A7B4C), soil * .75), group="yard")
    for i in range(4200):                                   # tufts where nobody walks
        a, r = R.uniform(0, 2 * math.pi), R.uniform(3.4, 9) ; x, z = r * math.sin(a), r * math.cos(a) + .6
        if (abs(x) < 3.75 and .3 < z < 5.4) or (abs(x) < W + .5 and -4.9 < z < 1) or z < -4.6: continue
        h = R.uniform(.06, .17); c = mixc(rgb(0x78A544), rgb(0xBCD066), R.random()); P, N, T = [], [], []
        for k in range(4): b = len(P); q = R.uniform(0, 6.3); d = v(math.cos(q), 0, math.sin(q)); w = np.cross(d, [0, 1, 0]) * .013; o = d * .02; P += [o - w, o + w, o + d * h * .45 + v(0, h, 0)]; N += [(0, 1, 0)] * 3; T += [(b, b + 1, b + 2)]
        put("leaf", (np.array(P), np.array(N, float), np.array(P)[:, [0, 1]], T), np.r_[np.tile(c * .80, (2, 1)), c[None]][[0, 1, 2] * 4], (x, -.02, z), None, "yard")


def garden():
    """The way in: flagstones, flower beds and bigger grass in front of the yard."""
    r = np.random.default_rng(31)
    for i in range(15):
        z = 5.75 + i * .42; x = .16 * math.sin(i * 1.3) + (.30 if i % 2 else -.30); s = r.uniform(.24, .33); k = 22; a = np.linspace(0, 2 * math.pi, k + 1)[:-1]; ph = r.uniform(0, 6.3, 3); rr = s * (1 + .09 * np.sin(2 * a + ph[0]) + .07 * np.sin(3 * a + ph[1]) + .035 * np.sin(5 * a + ph[2])); m = lathe([(0, 0), (.95, 0), (1, .03), (.93, .055), (0, .06)], k)
        p = m[0].copy(); q = np.interp(np.arctan2(p[:, 0], p[:, 2]) % (2 * math.pi), np.r_[a, 2 * math.pi], np.r_[rr, rr[0]]); p[:, 0] *= q * 1.25; p[:, 2] *= q; put("stone", (p, m[1], p[:, [0, 2]], m[3]), rgb(0xBFB39C) * r.uniform(.86, 1.08), (x, -.035, z), group="yard")
    for s in (-1, 1):
        for i in range(9):
            c = v(s * (1.75 + .42 * i + .15 * r.normal()), .13, 5.95 + .42 * math.sin(i * 1.9) + .14 * i); leaves([(c, v(.27, .17, .24))], 70, .10, [rgb(0x4C8A3A), rgb(0x6BA447), rgb(0x86B653)], 170 + i + (s > 0) * 20)
            for k in range(8): d = unit(v(r.normal(), abs(r.normal()) + .8, r.normal() + .4)); bloom(c + d * v(.27, .19, .25), d, .062, [rgb(0xF2B32A), rgb(0xE8456B), rgb(0xF7A8B8), rgb(0xFFFFFF), rgb(0xE5711D)][(i + (s > 0)) % 5], 6, "yard")


def leaves(centres, count, size, tones, seed, flat=.75, group="yard", hang=.25, kind="leaf"):
    r = np.random.default_rng(seed); vol = np.array([np.prod(c[1]) ** (2 / 3) for c in centres]); vol /= vol.sum(); mid = np.average([c[0] for c in centres], axis=0, weights=vol)
    P, N, C, U, T = [], [], [], [], []
    for i in range(count):
        c, rad = centres[r.choice(len(centres), p=vol)]; d = unit(r.normal(size=3)); d[1] = abs(d[1]) if r.random() < .55 else d[1]; at = c + d * rad * r.uniform(.72, 1.03); out = unit(.7 * d + .5 * unit(at - mid) + v(0, .15, 0))
        s = size * r.uniform(.7, 1.25); face = unit(out * .8 + r.normal(size=3) * .45); tip = unit(np.cross(face, r.normal(size=3)) - v(0, hang, 0)); side = unit(np.cross(tip, face)); b = len(P)
        P += [at - tip * s * .5, at + side * s * .27 + face * s * .05, at - side * s * .27 + face * s * .05, at + tip * s * .55 - face * s * .10, at + face * -.02 * s]
        N += [out, unit(out + side * .35), unit(out - side * .35), out, out]; tone = tones[r.integers(len(tones))] * r.uniform(.86, 1.12) * (.80 + .28 * max(0, d[1])); C += [tone * .9, tone, tone, tone * 1.10, tone * .88]
        U += [(0, 0)] * 5; T += [(b, b + 1, b + 4), (b + 1, b + 3, b + 4), (b + 3, b + 2, b + 4), (b + 2, b, b + 4)]
    put(kind, (np.array(P), np.array(N), np.array(U, float), T), np.clip(np.array(C), 0, 1), group=group)


def twist(a, b, n, k, seed):
    """A branch from a to b that wanders a little."""
    r = np.random.default_rng(seed); s = np.linspace(0, 1, n)[:, None]; w = sum(np.sin(s * math.pi * (i + 1)) * r.normal(size=3) * k / (i + 1) for i in range(3)); return np.asarray(a) + (np.asarray(b) - np.asarray(a)) * s + w


def family_tree(at):
    bark = rgb(0x8A6A4A); top = at + v(.12, 1.75, .05); trunk = twist(at + v(0, -.1, 0), top, 12, .05, 3); r = .20 + .22 * np.exp(-np.linspace(0, 1, 12) * 5)
    def limb(p, rr, seg=12, tone=1.): m = tube(p, rr, seg); q = m[0]; put("bark", (q, m[1], np.stack([m[2][:, 0], m[2][:, 1]], 1), m[3]), bark * tone * (1 + .12 * fbm(q, 3, 8)[:, None]), group="yard")
    limb(trunk, r, 16)
    for i in range(7): a = i * .9 + .3; d = v(math.cos(a), 0, math.sin(a)); limb([at + v(0, .42, 0) + d * .10, at + v(0, .16, 0) + d * .30, at + v(0, .02, 0) + d * .52, at + v(0, -.06, 0) + d * .74], [.13, .11, .07, .02], 8)
    ends = [(-1.25, 2.75, .25), (-.65, 3.45, -.35), (.35, 3.65, .15), (1.15, 2.95, .30), (.75, 3.25, -.75), (-.35, 2.95, .95), (.55, 2.75, .95), (-1.0, 2.85, -.7)]; blobs = []
    for i, e in enumerate(ends):
        e = at + v(*e); p = twist(trunk[-2 - i % 3], e, 9, .10, 20 + i); limb(p, np.linspace(.12, .035, 9), 9)
        for k in range(3): q = p[5 + k]; f = q + unit(e - at - v(0, 1.8, 0) + R.normal(size=3) * .7) * .5; limb(twist(q, f, 5, .04, 50 + i * 3 + k), np.linspace(.035, .012, 5), 6)
        blobs.append((e + v(0, .12, 0), v(.74, .52, .74)))
    blobs += [(at + v(0, 3.55, .1), v(.95, .62, .95)), (at + v(0, 3.0, 0), v(1.1, .5, 1.1))]
    leaves(blobs, 5200, .155, [rgb(0x3F7F35), rgb(0x57993D), rgb(0x2F6B33), rgb(0x79AE48)], 5)
    # little frames hang on threads from the lower limbs
    spots = [(-1.30, 2.02, .62), (-.88, 1.62, 1.02), (-.45, 2.05, 1.25), (.02, 1.55, 1.12), (.42, 2.02, 1.32), (.88, 1.62, 1.05), (1.28, 2.05, .72), (-1.10, 1.22, .72), (1.10, 1.20, .78), (-.55, 1.16, 1.06), (.52, 1.14, 1.10), (0, 2.42, 1.42)]
    for x, y, z in spots: p = at + v(x, y, z); anchor("kin", p, .0, .30, .30); put("matte", tube([p + v(0, .15, 0), p + v(0, 3.02 - y, -.10)], .0045, 4), rgb(0xB9402E), group="yard")
    anchor("tree", at + v(0, 1.95, .5), 0, 2.8, 3.4)


def palm(at, h, lean, seed):
    r = np.random.default_rng(seed); k = np.linspace(0, 1, 26); p = at + np.stack([lean[0] * k ** 2, h * k, lean[1] * k ** 2], 1); m = tube(p, .085 - .02 * k + .05 * np.exp(-k * 14), 12)
    ring = .5 + .5 * np.sin(m[0][:, 1] * 38); put("bark", m, (rgb(0x9C9079) * (.80 + .25 * ring[:, None])), group="yard"); top = p[-1]
    put("leaf", tube([top, top + v(0, .30, 0), top + v(0, .62, 0)], [.062, .075, .035], 12), rgb(0x7FA052), group="yard"); top = top + v(0, .55, 0)
    for i in range(11):
        a = i * 2.4 + r.uniform(-.2, .2); up = r.uniform(.45, 1.0); L = r.uniform(1.15, 1.4); d = v(math.cos(a), 0, math.sin(a)); s = np.linspace(0, 1, 12)[:, None]; q = top + d * L * s * (1 - .15 * s) + v(0, 1, 0) * (up * s - (1.05 + .4 * up) * s ** 2) * L * .8
        put("leaf", tube(q, np.linspace(.016, .004, 12), 5), rgb(0x86A548), group="yard"); t = unit(np.gradient(q, axis=0)); side = unit(np.cross(t, [0, 1, 0])); P, N, C, T = [], [], [], []
        for j in np.arange(.8, 10.9, .42):
            m0 = np.array([np.interp(j, range(12), q[:, c]) for c in range(3)]); tt = t[int(j)]; ss = side[int(j)]; l = .40 * math.sin(math.pi * min(1, (j + 1.2) / 12.6)) ** .6
            for sg in (-1, 1): b = len(P); w = unit(ss * sg + tt * .55 - v(0, .35, 0)); n = unit(np.cross(tt, ss * 1.0)); n = n if n[1] > 0 else -n; P += [m0 - tt * .020, m0 + tt * .020, m0 + w * l * .6 + tt * .014, m0 + w * l - v(0, .05, 0)]; N += [n, n, unit(n + w * .3), unit(n + w * .5)]; c = rgb(0x4F8B38) * r.uniform(.9, 1.15); C += [c * .85, c * .85, c, c * 1.15]; T += [(b, b + 1, b + 2), (b, b + 2, b + 3)]
        put("leaf", (np.array(P), np.array(N), np.zeros((len(P), 2)), T), np.clip(np.array(C), 0, 1), group="yard")
    for i in range(26): a = i * 2.4; rr = .10 * math.sqrt(i / 26); put("fruit", sphere((.028, .036, .028), 7, 5), mixc(rgb(0x7FA23A), rgb(0xE09A32), R.random() * .8), top + v(.11 + rr * math.cos(a), -.62 - .012 * i, .10 + rr * math.sin(a)), group="yard")


def blossom_tree(name, at, seed, pot):
    """Trunk in a glazed pot. Flowers open one by one, so the app plants them: place, direction, size and order."""
    put("glaze2", lathe([(0, 0), (.20, 0), (.21, .03), (.19, .05), (.27, .17), (.29, .29), (.315, .34), (.31, .37), (.27, .37), (.255, .31), (0, .30)], 30, .08), pot, at, group="yard")
    put("grass", tuple(lathe([(.262, .305), (.15, .325), (0, .33)], 18)), rgb(0x6B4A2E), at, group="yard"); r = np.random.default_rng(seed); base = at + v(0, .30, 0); tips = []
    def grow(a, d, l, w, depth):
        b = a + d * l; p = twist(a, b, 6, .035 * l / .4, int(r.integers(1e6))); put("bark", tube(p, np.linspace(w, w * .62, 6), 8 if depth < 2 else 5), rgb(0x6B4630) * r.uniform(.85, 1.1), group="yard")
        for i in range(1, 6):
            if depth >= 1: tips.append((p[i], unit(p[i] - p[i - 1]), depth))
        if depth == 4: return
        for i in range(3 if depth < 2 else 2):
            q = unit(d * .85 + unit(r.normal(size=3)) * .72 + v(0, .30, 0)); grow(p[-1] if i < 2 else p[3], q, l * r.uniform(.68, .82), w * .60, depth + 1)
    grow(base, unit(v(.12 * (1 if seed % 2 else -1), 1, .06)), .50, .055, 0); rows = []
    for i in range(210):
        p, d, depth = tips[r.integers(len(tips))]; q = unit(r.normal(size=3) - d * .2 + v(0, .15, .25)); rows.append([*np.round(p + q * .012 * (5 - depth), 4).tolist(), *np.round(q, 3).tolist(), round(float(r.uniform(.050, .072)), 4), round(float(r.random()), 3)])
    ANCHORS["bloom." + name] = rows; anchor("pot." + name, at + v(0, .9, 0), 0, 1.0, 1.6)


def mailbox(at):
    put("wood", lathe([(.045, 0), (.04, .98)], 12, .3), WOOD * 1.1, at, group="yard"); T = rot("y", -.30); y = .96; q = lambda kind, c, x, yy, z, w, h, d, b=.012, g="yard": put(kind, rbox(w, h, d, b, .2), c, at + T @ v(x, y + yy + h / 2, z), T, g)
    q("lacquer", rgb(0xC03A2B), 0, 0, 0, .36, .30, .46, .02); q("lacquer", rgb(0xD5503C), 0, .03, .228, .30, .24, .016, .008); q("brass", GOLD, 0, .20, .240, .17, .022, .008, .003); q("wood", DARK, 0, .205, .246, .14, .010, .004, .001); put("brass", sphere(.014, 8, 6), GOLD, at + T @ v(0, y + .11, .243), group="yard")
    for s in (-1, 1): put("clay", rbox(.27, .03, .58, .008, .2), CLAY, at + T @ v(s * .115, y + .385, .01), T @ rot("z", -s * .62), "yard"); [put("clay", rbox(.28, .02, .035, .006, .3), CLAY * 1.12, at + T @ v(s * .118, y + .403, -.24 + i * .1), T @ rot("z", -s * .62), "yard") for i in range(6)]
    put("clay", lathe([(0, -.30), (.030, -.30), (.030, .30), (0, .30)], 10), CLAY * .9, at + T @ v(0, y + .468, .01), T @ rot("x", math.pi / 2), "yard"); q("plaster", CREAM, 0, .30, .20, .15, .09, .02, .004)
    put("gold", tube([v(0, 0, 0), v(0, .22, 0)], .008, 6), GOLD, group="flag"); put("lacquer", rbox(.012, .09, .14, .004, .2), rgb(0xF2B32A), v(0, .20, .07), None, "flag"); anchor("flag", at + T @ v(.195, y + .12, .05), -.30); anchor("mail", at + v(0, y + .2, 0), -.3, .7, .9)


def jars(at):
    for dx, dz, s in ((0, 0, 1.0), (.62, .38, .78)):
        p = at + v(dx, 0, dz); prof = [(0, 0), (.21, 0), (.26, .06), (.34, .28), (.345, .44), (.29, .60), (.26, .64), (.30, .69), (.27, .70), (.235, .64), (0, .60)]; m = lathe([(a * s, b * s) for a, b in prof], 30, .08); h = m[0][:, 1] / (.70 * s); drip = .5 + .5 * np.sin(np.arctan2(m[0][:, 0], m[0][:, 2]) * 7) * .3
        put("glaze2", m, mixc(rgb(0x7A4A2C), rgb(0xB98247), np.clip((h - .62 + drip * .25) * 6, 0, 1)[:, None]), p, group="yard")
        if s == 1.0: put("wood", lathe([(0, .70), (.29, .70), (.30, .725), (0, .735)], 26), PLANK, p, group="yard"); put("wood", sphere((.10, .075, .10), 16, 8), rgb(0x5A3A22), p + v(.02, .79, .05), group="yard"); put("wood", tube([p + v(.08, .80, .06), p + v(.42, .92, .16)], .013, 6), rgb(0xB88D56), group="yard")
        else: put("water", lathe([(.24 * s, .62 * s), (0, .62 * s)], 24), rgb(0x4C7F86), p, group="yard")


def pond(at):
    r = 1.0
    for i in range(26):
        a = i / 26 * 2 * math.pi; s = R.uniform(.12, .19); m = lumpy(sphere((s * 1.15, s * .72, s), 12, 8), .22, 30 + i); put("stone", m, rgb(0xA79C88) * R.uniform(.82, 1.12), at + v(math.sin(a) * (r + .06), .02, math.cos(a) * (r + .06)), rot("y", a), "yard")
    put("water", lathe([(r + .03, .035), (r * .66, .035), (r * .33, .035), (0, .035)], 40), rgb(0x2F7F80), at, group="yard")
    for i in range(9):
        a = i * 2.4 + .4; d = r * (.35 + .45 * R.random()); s = R.uniform(.13, .21); c = at + v(math.sin(a) * d, .045 + .004 * i, math.cos(a) * d); k = np.linspace(.18, 2 * math.pi - .18, 19) + a; P = np.r_[[c], c + np.stack([np.sin(k) * s, .012 + .010 * np.sin(k * 5), np.cos(k) * s], 1)]; put("leaf", (P, np.tile(v(0, 1, 0), (20, 1)), np.zeros((20, 2)), [(0, j + 1, j + 2) for j in range(18)]), np.r_[[rgb(0x8DBB57)], np.tile(rgb(0x3F8A4B) * R.uniform(.9, 1.15), (19, 1))], group="yard")
    for x, z, h, k in ((-.35, -.30, .46, 1), (.30, -.42, .62, 1), (.10, .12, .34, .75), (-.55, .25, .30, .4)):
        p = at + v(x, .03, z); put("leaf", tube(twist(p, p + v(.03, h, .02), 6, .02, int(h * 100)), .010, 6), rgb(0x5F9148), group="yard"); lotus(p + v(.03, h, .02), .15, k)
    for x, z, h in ((-.10, -.55, .44), (.55, .05, .36), (-.62, -.12, .38)):
        p = at + v(x, .03, z); put("leaf", tube([p, p + v(.02, h, 0)], .010, 6), rgb(0x5F9148), group="yard"); m = grid(lambda s, t: np.stack([np.sin(s * 2 * math.pi) * .23 * t, .055 * t ** 2 * (1 + .25 * np.sin(s * 2 * math.pi * 5)), np.cos(s * 2 * math.pi) * .23 * t], -1), 24, 4); q = m[1] * np.sign(m[1][:, 1:2] + 1e-9); put("leaf", (m[0], q, m[2] * 0, m[3]), mixc(rgb(0xA8CC74), rgb(0x3F8A4B), np.clip(np.linalg.norm(m[0][:, [0, 2]], axis=1) / .23, 0, 1)[:, None] ** .5), p + v(.02, h, 0), rot("x", .18), "yard")
    anchor("pond", at + v(0, .05, 0), 0, 2 * r, 2 * r)


def lotus(at, r, k):
    for ring, (n, tilt, s) in enumerate(((8, .35 + .75 * (1 - k), 1.0), (8, .75 + .5 * (1 - k), .92), (6, 1.15 + .25 * (1 - k), .78))):
        for i in range(n):
            a = (i + .5 * ring) / n * 2 * math.pi; T = rot("y", a) @ rot("x", -tilt); m = grid(lambda s1, t: np.stack([(s1 - .5) * 2 * np.sin(math.pi * np.clip(t * .93 + .07, 0, 1)) ** .75 * .30 * r * s, .16 * r * (4 * (s1 - .5) ** 2) * np.sin(math.pi * t) + .10 * r * t * t, t * r * s], -1), 4, 6)
            q = -m[1] if m[1][:, 1].mean() < 0 else m[1]; t = np.linspace(0, 1, 7).repeat(5)[:, None]; put("petal", (m[0], q, m[2] * 0, m[3]), mixc(rgb(0xFBE3E6), rgb(0xE8638C), t ** 1.6), at, T, "yard")
    put("fruit", lathe([(0, 0), (.02, .01), (.045, .05), (.04, .058), (0, .06)], 14), rgb(0xD8C24A), at, group="yard")


def hedge():
    """Low bamboo fence with flowers, at both sides of the entrance and along the edges."""
    b = rgb(0xC9A860)
    def run(a, c, n):
        a, c = np.array(a, float), np.array(c, float)
        for h in (.22, .46): put("bamboo", tube([a + v(0, h, 0), (a + c) / 2 + v(0, h + .005, 0), c + v(0, h, 0)], .020, 7), b * .92, group="yard")
        for i in range(n + 1):
            p = a + (c - a) * i / n; h = .60 + .05 * math.sin(i * 1.7); put("bamboo", lathe([(.024, 0), (.024, .18), (.028, .19), (.024, .20), (.023, .40), (.027, .41), (.023, .42), (.022, h), (0, h + .012)], 9), b * R.uniform(.86, 1.1), p, group="yard")
    run((-3.95, 0, 2.0), (-3.95, 0, 5.3), 14); run((3.95, 0, 1.7), (3.95, 0, 5.3), 15)
    for s in (-1, 1):
        for i in range(8):
            c = v(s * (4.28 + .10 * math.sin(i * 2)), .20, 1.9 + i * .47); leaves([(c, v(.30, .24, .28))], 95, .10, [rgb(0x4C8A3A), rgb(0x6BA447), rgb(0x3A7436)], 70 + i + (s > 0) * 10)
            for k in range(6): d = unit(v(R.normal(), abs(R.normal()) + .6, R.normal() + .5)); bloom(c + d * v(.31, .25, .29), d, .055, [rgb(0xE8456B), rgb(0xF7A8B8), rgb(0xFFD257), rgb(0xFFFFFF)][(i + k) % 4], 5, "yard")


# ---------------------------------------------------------------- Tết

def lantern(at, s=1.0, group="home", tone=0xD8301F):
    k = np.linspace(-1, 1, 13); prof = [(.05 * s + .13 * s * math.sqrt(max(0, 1 - (q * .97) ** 2)), q * .145 * s) for q in k]; m = lathe(prof, 32); a = np.arctan2(m[0][:, 0], m[0][:, 2]); rib = .985 + .03 * np.abs(np.sin(a * 8)); put("lantern", (m[0] * np.stack([rib, np.ones_like(rib), rib], 1), m[1], m[2], m[3]), rgb(tone), at, group=group)
    for q in (-1, 1): put("gold", lathe([(0, q * .145 * s - .014), (.066 * s, q * .145 * s - .014), (.066 * s, q * .145 * s + .014), (0, q * .145 * s + .014)], 18), GOLD, at, group=group)
    put("cloth", lathe([(.0, -.36 * s), (.020 * s, -.36 * s), (.012 * s, -.20 * s), (.012 * s, -.155 * s)], 8), rgb(0xF2B32A), at, group=group); put("matte", tube([at + v(0, .155 * s, 0), at + v(0, .30 * s, 0)], .004, 4), DARK, group=group); LAMPS["lantern"].append((tuple(at), .10 * s, 1.0 * s))


def lights():
    for x in (-2.72, -1.0, 1.0, 2.72): lantern(v(x, 2.02, .24), 1.12)


def new_year():
    for s in (-1, 1):
        x = s * 1.22; panel("left" if s < 0 else "right", v(x, FLOOR + 1.24, -.12 + .108), .20, 1.12, group="tet")
    T = rot("z", -math.pi / 4); panel("luck", v(0, 2.40, DOOR + .10), .30, .30, T, "tet")
    # the tall bamboo pole with its lucky things
    b = v(3.0, 0, 4.4); k = np.linspace(0, 1, 30); p = b + np.stack([-.55 * k ** 3, 6.4 * k - .25 * k ** 4, .25 * k ** 3], 1); put("bamboo", tube(p, .042 - .030 * k, 9), rgb(0x8FAE52), group="tet"); top = p[-1]
    for i in range(18): a = i * 2.4; q = p[22 + i % 8]; d = unit(v(math.cos(a), .25, math.sin(a))); put("leaf", (np.array([q, q + d * .2 + v(0, 0, .03), q + d * .2 - v(0, 0, .03), q + d * .46 - v(0, .10, 0)]), np.tile(v(0, 1, 0), (4, 1)), np.zeros((4, 2)), [(0, 1, 3), (0, 3, 2)]), rgb(0x6FA043), group="tet")
    q = p[25]; ring = np.linspace(0, 2 * math.pi, 25); c = q + v(-.05, -.42, 0); put("bamboo", tube(np.stack([np.cos(ring) * .26, 0 * ring, np.sin(ring) * .26], 1) + c, .014, 6), rgb(0xC9A860), group="tet"); [put("matte", tube([q, c + v(math.cos(a) * .26, 0, math.sin(a) * .26)], .004, 4), DARK, group="tet") for a in (0, 2.1, 4.2)]
    for i in range(6): a = i * 1.047; h = c + v(math.cos(a) * .26, 0, math.sin(a) * .26); put("cloth", rbox(.075, .34, .008, .002, .2), [rgb(0xD8301F), rgb(0xF2B32A)][i % 2], h - v(0, .19, 0), rot("y", -a), "tet")
    lantern(c - v(0, .34, 0), .95, "tet", 0xE8A21F)
    # strings of small lanterns from the eaves to the yard
    for s in (-1, 1):
        a, e = v(s * 3.35, 2.52, .45), v(s * 3.9, 2.35, 5.0); k = np.linspace(0, 1, 20)[:, None]; line = a + (e - a) * k - v(0, 1, 0) * .42 * np.sin(math.pi * k); put("matte", tube(line, .006, 4), DARK, group="tet"); put("bamboo", lathe([(.032, 0), (.026, 2.36)], 9, .3), rgb(0xB99A55), (e[0], 0, e[2]), group="tet")
        for i in range(5): lantern(line[3 + i * 3 + (i > 3)] - v(0, .19, 0), .62, "tet", [0xD8301F, 0xE8A21F][i % 2])
    # square cakes and a melon on the front step
    t = v(-.78, .20, .78)
    for x, y, z, a in ((0, 0, 0, .1), (.23, 0, .03, -.15), (.11, .09, .01, .3)):
        put("leaf", rbox(.20, .09, .20, .014, .1), rgb(0x3F6B34), t + v(x, y + .045, z), rot("y", a), "tet"); [put("matte", rbox(.206 if j < 2 else .012, .094, .012 if j < 2 else .206, .002, .3), rgb(0xE7D49B), t + v(x, y + .045, z) + rot("y", a) @ (v(0, 0, (-.04, .04)[j % 2]) if j < 2 else v((-.04, .04)[j % 2], 0, 0)), rot("y", a), "tet") for j in range(4)]
    m = sphere((.155, .13, .13), 26, 16); a = np.arctan2(m[0][:, 1], m[0][:, 2]); put("fruit", m, mixc(rgb(0x2F6A33), rgb(0x86B24E), (np.sin(a * 8 + 2 * np.sin(m[0][:, 0] * 25)) > .35).astype(float)[:, None]), v(.80, .33, .78), None, "tet"); box("art", v(1, 1, 1), 0, -5, 0, .01, .01, .01, group="tet")


def cooking(at):
    """The big pot of square cakes over a wood fire, the last nights of the year."""
    for i in range(3): a = i * 2.09 + .5; put("brick", rbox(.20, .24, .13, .012, .3), CLAY * R.uniform(.6, .8), at + v(math.sin(a) * .27, .14, math.cos(a) * .27), rot("y", a), "pot")
    put("iron", lathe([(0, 0), (.30, 0), (.33, .03), (.335, .50), (.36, .52), (.345, .54), (.315, .52), (0, .50)], 30, .12), rgb(0x8C8F92), at + v(0, .26, 0), group="pot"); put("iron", lathe([(.345, .545), (.33, .575), (.16, .62), (.03, .635), (.03, .67), (.045, .69), (0, .70)], 28), rgb(0xA2A5A8), at + v(0, .26, 0), group="pot")
    for i in range(7): a = i * .9; d = v(math.sin(a), 0, math.cos(a)); put("bark", tube([at + d * .62 + v(0, .06, 0), at + d * .05 + v(0, .10, 0)], .035, 7), mixc(rgb(0x6B4630), rgb(0x2A1A12), .4 * (i % 2)), group="pot")
    anchor("fire", at + v(0, .10, .12), 0, .5, .5); anchor("steam", at + v(0, .98, 0)); anchor("cakes", at + v(0, .6, 0), 0, 1, 1.1)


# ---------------------------------------------------------------- pictures

def art(path, fonts):
    from PIL import Image, ImageDraw, ImageFont, ImageFilter
    S = 2; im = Image.new("RGB", (1024 * S, 1024 * S), (150, 32, 24)); d = ImageDraw.Draw(im); f = lambda n: ImageFont.truetype(os.path.join(fonts, "Charm-Bold.ttf"), int(n * S)); gold, deep = (244, 196, 92), (212, 150, 52)
    def text(x, y, s, size, fill=gold): d.text((x * S, y * S), s, font=f(size), fill=fill, anchor="mm")
    def frame(x0, y0, x1, y1, fill, line=gold, pad=8):
        d.rectangle([x0 * S, y0 * S, x1 * S, y1 * S], fill=fill); d.rectangle([(x0 + pad) * S, (y0 + pad) * S, (x1 - pad) * S, (y1 - pad) * S], outline=line, width=3 * S); d.rectangle([(x0 + pad + 7) * S, (y0 + pad + 7) * S, (x1 - pad - 7) * S, (y1 - pad - 7) * S], outline=line, width=S)
    for x, words in ((0, "Tân niên hạnh phúc bình an đến"), (160, "Xuân nhật vinh hoa phú quý về")):
        frame(x, 0, x + 160, 820, (178, 32, 24)); w = words.split(); [text(x + 80, 75 + i * 111, q, 50) for i, q in enumerate(w)]
    frame(340, 0, 1010, 200, (122, 22, 16), pad=10); text(675, 98, "Uống nước nhớ nguồn", 74)
    frame(340, 212, 1010, 556, (92, 26, 16), pad=12)
    def petal(cx, cy, a, l, w, fill): p = []; [p.append((cx + math.cos(a) * l * t - math.sin(a) * w * math.sin(math.pi * t ** .8), cy + math.sin(a) * l * t + math.cos(a) * w * math.sin(math.pi * t ** .8))) for t in np.linspace(0, 1, 18)]; [p.append((cx + math.cos(a) * l * t + math.sin(a) * w * math.sin(math.pi * t ** .8), cy + math.sin(a) * l * t - math.cos(a) * w * math.sin(math.pi * t ** .8))) for t in np.linspace(1, 0, 18)]; d.polygon([(q * S, r * S) for q, r in p], fill=fill, outline=(120, 60, 20))
    def flower(cx, cy, s): [petal(cx, cy, -math.pi / 2 + k * .42, s * (1 - .06 * abs(k)), s * .17, gold if k % 2 else deep) for k in (-3, 3, -2, 2, -1, 1, 0)]; d.arc([(cx - s * .7) * S, (cy - s * .1) * S, (cx + s * .7) * S, (cy + s * .45) * S], 10, 170, fill=gold, width=3 * S)
    flower(675, 430, 130); flower(505, 445, 82); flower(845, 445, 82)
    for x, s in ((420, 1), (930, -1)):                      # clouds in the corners
        for y in (260, 508): [d.arc([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], 0 + 40 * i, 300 + 40 * i, fill=gold if i % 2 else deep, width=3 * S) for i, r in enumerate((26, 18, 10))]
    frame(340, 570, 590, 820, (190, 34, 24), pad=9); im2 = Image.new("RGBA", (250 * S, 250 * S)); ImageDraw.Draw(im2).text((125 * S, 122 * S), "Phúc", font=f(92), fill=gold + (255,), anchor="mm"); im2 = im2.rotate(45, resample=Image.BICUBIC); im.paste(im2, (340 * S, 570 * S), im2)
    d.rectangle([604 * S, 570 * S, 1010 * S, 976 * S], fill=(232, 208, 150)); [d.line([(604 * S, y * S), (1010 * S, y * S)], fill=(214, 186, 124), width=S) for y in range(572, 976, 4)]
    d.rectangle([616 * S, 582 * S, 998 * S, 964 * S], outline=(176, 52, 40), width=7 * S); d.rectangle([632 * S, 598 * S, 982 * S, 948 * S], outline=(56, 120, 92), width=4 * S)
    for i in range(5):
        for j in range(5): x, y = 667 + i * 70, 633 + j * 70; c = (176, 52, 40) if (i + j) % 2 else (56, 120, 92); d.polygon([(x * S, (y - 20) * S), ((x + 20) * S, y * S), (x * S, (y + 20) * S), ((x - 20) * S, y * S)], outline=c, width=4 * S)
    im = im.resize((1024, 1024), Image.LANCZOS); im.save(path, quality=90, subsampling=0)


def tiles(out):
    """Two repeating greys: wood grain and rough clay. Colour comes from the points."""
    from PIL import Image
    from scipy import ndimage
    n = 512; r = np.random.default_rng(2); wrap = lambda a, s: ndimage.gaussian_filter(a, s, mode="wrap"); norm = lambda a: (a - a.mean()) / a.std()
    warp = norm(wrap(r.normal(size=(n, n)), (60, 14))) * 9; y, x = np.mgrid[0:n, 0:n]; base = norm(wrap(r.normal(size=(1, n)), (0, 2.2)))[0] + .6 * norm(wrap(r.normal(size=(1, n)), (0, 7)))[0]
    g = ndimage.map_coordinates(np.tile(base, (n, 1)), [y, x + warp], order=1, mode="wrap") + .5 * norm(wrap(r.normal(size=(n, n)), (22, .7))); g = np.clip(.88 + .075 * norm(g), 0, 1)
    c = np.clip(.90 + .045 * norm(wrap(r.normal(size=(n, n)), 1.1)) + .035 * norm(wrap(r.normal(size=(n, n)), 9)), 0, 1)
    for name, a in (("HouseWood", g), ("HouseClay", c)): Image.fromarray((a * 255).astype(np.uint8)).convert("RGB").save(os.path.join(out, name + ".jpg"), quality=85)


# ---------------------------------------------------------------- light and file

def bake(samples):
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = samples; sc.cycles.max_bounces = 6; sc.cycles.diffuse_bounces = 5
    flip = lambda p: np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1); lin = lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4); obs = {}
    for key, mesh in SETS.items():
        p, n, c, u, t = mesh.data(); me = bpy.data.meshes.new("/".join(key)); me.from_pydata(flip(p).tolist(), [], t.tolist()); ob = bpy.data.objects.new(me.name, me); sc.collection.objects.link(ob); obs[key] = ob
        me.polygons.foreach_set("use_smooth", np.ones(len(t), bool)); me.normals_split_custom_set_from_vertices(flip(n).tolist())
        a = me.color_attributes.new("tint", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", np.c_[lin(c), np.ones(len(c))].ravel().astype(np.float32)); me.color_attributes.new("light", "FLOAT_COLOR", "POINT"); me.attributes.active_color_name = "light"; me.color_attributes.active_color_index = 1
        m = bpy.data.materials.new(key[1]); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); o = nt.nodes.new("ShaderNodeOutputMaterial"); s = nt.nodes.new("ShaderNodeBsdfDiffuse"); q = nt.nodes.new("ShaderNodeVertexColor"); q.layer_name = "tint"; nt.links.new(q.outputs[0], s.inputs[0])
        if key[1] in ("leaf", "petal"):
            tr = nt.nodes.new("ShaderNodeBsdfTranslucent"); mx = nt.nodes.new("ShaderNodeMixShader"); mx.inputs[0].default_value = .4; nt.links.new(q.outputs[0], tr.inputs[0]); nt.links.new(s.outputs[0], mx.inputs[1]); nt.links.new(tr.outputs[0], mx.inputs[2]); nt.links.new(mx.outputs[0], o.inputs[0])
        else: nt.links.new(s.outputs[0], o.inputs[0])
        me.materials.append(m)
    w = bpy.data.worlds.new("sky"); sc.world = w; w.use_nodes = True; bg = w.node_tree.nodes["Background"] if "Background" in w.node_tree.nodes else w.node_tree.nodes.new("ShaderNodeBackground"); bg.inputs[0].default_value = (1, 1, 1, 1)
    wo = [q for q in w.node_tree.nodes if q.type == "OUTPUT_WORLD"] or [w.node_tree.nodes.new("ShaderNodeOutputWorld")]; w.node_tree.links.new(bg.outputs[0], wo[0].inputs[0]); lights = {}
    for name, rows in LAMPS.items():
        lights[name] = []
        for at, r, k in rows: l = bpy.data.lights.new(name, "POINT"); l.shadow_soft_size = r; l.energy = 0; o = bpy.data.objects.new(name, l); o.location = (at[0], -at[2], at[1]); sc.collection.objects.link(o); lights[name].append((l, k))
    glow = {"lantern", "shade", "pane"}                       # the shells of the lamps must not swallow their own light
    for (g, k), ob in obs.items():
        if k in glow: ob.visible_shadow = ob.visible_diffuse = False
    power = dict(sky=0, lamp=110, candle=30, lantern=24); out = {k: [] for k in obs}; b = sc.render.bake; b.target = "VERTEX_COLORS"; b.use_pass_direct = b.use_pass_indirect = True; b.use_pass_color = False; b.margin = 0
    for name in ("sky", "lamp", "candle", "lantern"):
        bg.inputs[1].default_value = 1.0 if name == "sky" else 0.0
        for q, rows in lights.items():
            for l, k in rows: l.energy = power[q] * k if q == name else 0
        for key, ob in obs.items():
            for o in obs.values(): o.select_set(False)
            # Tết things must not darken the everyday yard
            for k2, o in obs.items(): o.hide_render = k2[0] in ("tet", "pot", "flag") and k2[0] != key[0]
            ob.select_set(True); bpy.context.view_layer.objects.active = ob; bpy.ops.object.bake(type="DIFFUSE", target="VERTEX_COLORS", use_clear=True, pass_filter={"DIRECT", "INDIRECT"})
            a = np.empty(len(ob.data.vertices) * 4, np.float32); ob.data.color_attributes["light"].data.foreach_get("color", a); out[key].append(a.reshape(-1, 4)[:, :3] @ v(.3, .5, .2))
        print(name, {k[1]: round(float(np.percentile(x[-1], 90)), 2) for k, x in out.items()}, flush=True)
    return {k: np.stack(x, 1) for k, x in out.items()}


def smooth(light, p, n, t, rounds=1):
    """Take the sampling noise out along the edges of each mesh."""
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]); e = np.r_[e, e[:, ::-1]]
    for _ in range(rounds): a = light.copy(); w = np.ones(len(p)); np.add.at(a, e[:, 0], light[e[:, 1]] * .5); np.add.at(w, e[:, 0], .5); light = a / w[:, None]
    return light


def write(path, lights):
    """Header, then for every mesh 24 bytes a point: place, normal, colour, texture place and four lights; then indices."""
    heads, blob = [], b""; pack = lambda a, k, t: np.clip(np.round(a * k), np.iinfo(t).min, np.iinfo(t).max).astype(t)
    for (g, k), mesh in SETS.items():
        p, n, c, u, t = mesh.data(); L = smooth(lights[g, k], p, n, t); L = L * v(1.6, 1.3, 1.3, 1.3) if k == 'leaf' else L; edge = np.clip((13.2 - np.hypot(p[:, 0], p[:, 2] - .5)) / 3.4, 0, 1) if k == 'grass' else np.ones(len(p)); row = np.zeros(len(p), np.dtype([("p", "<i2", 3), ("a", "<i2"), ("n", "i1", 3), ("b", "i1"), ("c", "u1", 4), ("u", "<i2", 2), ("l", "u1", 4)]))
        row["p"] = pack(p, 2000, "i2"); row["n"] = pack(unit(n), 127, "i1"); row["c"][:, :3] = pack(c, 255, "u1"); row["c"][:, 3] = pack(edge * edge * (3 - 2 * edge), 255, "u1"); row["u"] = pack(np.mod(u, 8) if k != "art" else u, 4000, "i2") if k == "art" else pack(u, 1000, "i2"); row["l"] = pack(np.sqrt(np.clip(L, 0, 4) / 4), 255, "u1"); wide = len(p) > 65535
        heads.append(dict(group=g, material=k, vertices=len(p), indices=int(t.size), wide=wide, offset=len(blob))); blob += row.tobytes() + t.astype("<u4" if wide else "<u2").tobytes(); blob += b"\0" * (-len(blob) % 4)
    head = json.dumps(dict(stride=24, meshes=heads, anchors=ANCHORS), separators=(",", ":")).encode(); head += b" " * (-len(head) % 4)
    with open(path, "wb") as f: f.write(b"VHUS" + struct.pack("<I", len(head)) + head + blob)
    print(os.path.getsize(path) // 1024, "KB", sum(h["vertices"] for h in heads), "points", sum(h["indices"] for h in heads) // 3, "triangles")


def build():
    base(); walls(); frame(); doors(); roof(); altar(); rooms(); lights(); ground(); family_tree(v(-4.35, 0, .55)); palm(v(4.15, 0, -.35), 4.3, (.35, .15), 1); palm(v(4.75, 0, .55), 3.5, (.30, .25), 2); palm(v(4.65, 0, -1.6), 5.0, (-.2, .1), 3)
    blossom_tree("peach", v(-1.62, 0, 1.18), 7, rgb(0x3E6EA8)); blossom_tree("apricot", v(1.62, 0, 1.18), 12, rgb(0x2F7F6B)); mailbox(v(2.55, 0, 3.35)); jars(v(3.05, 0, 1.35)); pond(v(-2.35, 0, 4.05)); hedge(); garden(); new_year(); cooking(v(2.0, 0, 2.35))


if __name__ == "__main__":
    out, fonts = sys.argv[1], sys.argv[2]; os.makedirs(out, exist_ok=True); build(); tiles(out); art(os.path.join(out, "House.jpg"), fonts)
    for k, m in SETS.items(): print(k, m.count)
    write(os.path.join(out, "House.vhus"), bake(int(sys.argv[3]) if len(sys.argv) > 3 else 256))
