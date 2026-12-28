"""Style study: the cat, sculpted as one smooth surface with real eye sockets and lids.

Clay is a signed distance field (smooth unions and cuts). Blender unwraps it and bakes the
contact shadows, and the coat is painted per texel. The skeleton is the one PawPose drives."""
import json, math, os, struct, sys
import bpy
import numpy as np
from scipy import ndimage
from skimage.measure import marching_cubes
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pets as old
from pets import v, rgb, unit, step, mix, rot, BONES, ID, PARENT, Part, ball, select, add_mesh, to_app, to_blender

TEX = 2048
H = v(0, 1.70, .40)            # middle of the head
EYE, EYER, EYEYAW = v(.288, -.055, .420), .206, .24


class Clay:
    """Smooth union of tagged shapes, evaluated on a grid."""
    def __init__(self, low, high, cell):
        self.low, self.cell = np.array(low), cell
        n = np.ceil((np.array(high) - low) / cell).astype(int) + 1
        self.shape = n
        self.d = np.full(n, 9.0, np.float32)
        self.axes = [low[i] + np.arange(n[i]) * cell for i in range(3)]
        self.tags = []

    def region(self, c, r):
        s = []
        for i in range(3):
            a = int(max(0, (c[i] - r - self.low[i]) // self.cell)); b = int(min(self.shape[i], (c[i] + r - self.low[i]) // self.cell + 2))
            s.append(slice(a, b))
        g = np.meshgrid(*[self.axes[i][s[i]] for i in range(3)], indexing="ij")
        return tuple(s), np.stack(g, -1)

    def union(self, s, d, k):
        a = self.d[s]
        h = np.maximum(k - np.abs(a - d), 0) / k
        self.d[s] = np.minimum(a, d) - h * h * k * .25

    def cut(self, s, d, k):
        a = self.d[s]; d = -d
        h = np.maximum(k - np.abs(a - d), 0) / k
        self.d[s] = np.maximum(a, d) + h * h * k * .25

    def egg(self, bone, c, r, k=.08, F=None, cut=False):
        c, r = np.array(c, float), np.array(r, float) * np.ones(3)
        F = np.eye(3) if F is None else F
        s, g = self.region(c, r.max() + max(.12, k * 1.5))
        q = (g - c) @ F.T
        a = np.linalg.norm(q / r, axis=-1); b = np.linalg.norm(q / r ** 2, axis=-1)
        d = a * (a - 1) / np.maximum(b, 1e-6)
        (self.cut if cut else self.union)(s, d, k)
        if bone: self.tags.append((ID[bone], c, r, F))

    def limb(self, bone, pts, rad, k=.06, tag=True):
        """Tapered tube through points."""
        pts = [np.array(p, float) for p in pts]
        for a, b, ra, rb in zip(pts[:-1], pts[1:], rad[:-1], rad[1:]):
            m, L = (a + b) / 2, np.linalg.norm(b - a)
            s, g = self.region(m, L / 2 + max(ra, rb) + max(.1, k * 1.5))
            t = np.clip(((g - a) @ (b - a)) / (L * L), 0, 1)
            d = np.linalg.norm(g - a - t[..., None] * (b - a), axis=-1) - (ra + (rb - ra) * t)
            self.union(s, d, k)
            if tag:
                for u in np.linspace(0, 1, 4): self.tags.append((ID[bone], a + (b - a) * u, np.ones(3) * (ra + (rb - ra) * u), np.eye(3)))

    def lock(self, bone, a, way, length, r, k=.05, bend=(0, 0, 0), flat=.6):
        """A sculpted lock of fur: a tapering, slightly bent tuft."""
        way = unit(np.array(way, float)); a = np.array(a, float); bend = np.array(bend, float)
        pts = [a + way * length * u + bend * u * u for u in np.linspace(0, 1, 6)]
        self.limb(bone, pts, [r * (1 - .93 * u ** 1.25) for u in np.linspace(0, 1, 6)], k)


def socket(q):
    """Opening of the eyelids in the eye's own frame, as a signed distance."""
    ax = np.degrees(np.arctan2(q[..., 0], q[..., 2])); ay = np.degrees(np.arctan2(q[..., 1], np.hypot(q[..., 0], q[..., 2])))
    e = np.hypot(ax / 53, (ay - .10 * np.abs(ax) * 0 + 2) / np.where(ay > -2, 43, 44)) - 1
    return e


def sculpt():
    R = {}
    C = Clay(v(-1.25, -.06, -1.75), v(1.25, 2.95, 1.35), .0190)
    hips, chest = v(0, .78, -.46), v(0, .84, .10)
    R.update(hips=hips, chest=chest, head=v(0, 1.18, .26))
    # trunk: deep chest, tucked waist, round rump
    C.egg("hips", hips + v(0, .02, .02), (.355, .355, .36), .1)
    C.egg("hips", v(0, .79, -.24), (.300, .300, .34), .16)
    C.egg("chest", v(0, .80, .02), (.300, .315, .30), .16)
    C.egg("chest", v(0, .86, .16), (.300, .360, .28), .14)
    C.limb("chest", [v(0, 1.00, .14), v(0, 1.22, .24)], [.27, .27], .12)
    # legs
    P = {}
    for x, s in ((-1, "L"), (1, "R")):
        for limb, top, front in (("arm", v(x * .205, .68, .24), True), ("leg", v(x * .245, .66, -.50), False)):
            ankle = v(top[0] * (1.03 if front else 1.05), .17, top[2] + (.03 if front else .02))
            knee = (top + ankle) / 2 + v(0, .02, -.03 if front else .05)
            R[f"{limb}{s}0"], R[f"{limb}{s}1"], R[f"{limb}{s}2"] = top, knee, ankle
            if front:
                C.limb(f"arm{s}0", [top + v(0, .06, -.02), knee], [.165, .122], .08)
            else:
                C.egg(f"leg{s}0", top + v(x * .01, .02, .02), (.180, .245, .255), .09)
                C.limb(f"leg{s}0", [top, knee], [.17, .130], .08)
            C.limb(f"{limb}{s}1", [knee, ankle], [.124, .112], .05)
            C.egg(f"{limb}{s}2", ankle + v(0, -.050, .055), (.150, .118, .185), .05)
            for q in (-1, 0, 1):
                C.egg(f"{limb}{s}2", ankle + v(q * .092, -.078, .185 - abs(q) * .030), (.062, .082, .080), .022)
    # tail: slim root, full brush, pointed tip
    T = [v(0, .90, -.76), v(0, .93, -1.02), v(0, 1.08, -1.24), v(0, 1.33, -1.35), v(0, 1.60, -1.31), v(0, 1.82, -1.15), v(0, 1.92, -.95)]
    tr = [.085, .090, .105, .122, .130, .112, .035]
    for i in range(6):
        R[f"tail{i}"] = T[i]
        C.limb(f"tail{i}", [T[i], (T[i] + T[i + 1]) / 2 + (0 if i in (0, 5) else unit(2 * T[i] - T[max(0, i - 1)] - T[i + 1]) * .012), T[i + 1]], [tr[i], (tr[i] + tr[i + 1]) / 2, tr[i + 1]], .05)
    # head
    C.egg("head", H + v(0, .06, -.03), (.690, .600, .580), .1)
    C.egg("head", H + v(0, -.16, .06), (.700, .400, .500), .16)
    for x in (-1, 1):
        C.egg("head", H + v(x * .400, -.215, .180), (.270, .235, .300), .12)     # cheeks
        C.egg("head", H + v(x * .092, -.262, .545), (.138, .108, .110), .045)    # whisker pads
        C.lock("head", H + v(x * .46, -.25, .10), (x * .90, -.36, -.10), .36, .20, .12, (0, .06, -.06))
        C.lock("head", H + v(x * .52, -.12, .04), (x * .97, -.10, -.16), .25, .15, .12, (0, .04, -.06))
    C.egg("head", H + v(0, -.175, .530), (.090, .110, .100), .07)                 # bridge
    C.egg("head", H + v(0, -.375, .455), (.110, .075, .105), .06)                 # chin
    # chest ruff
    for dx, y, L, r in ((-.17, 1.03, .24, .085), (.17, 1.03, .24, .085), (-.09, .95, .27, .088), (.09, .95, .27, .088), (0, .90, .30, .095)):
        C.lock("chest", v(dx, y, .335 - abs(dx) * .30), (dx * .5, -1, .34), L, r, .05, (0, 0, -.06))
    # ears: wide at the root, a real bowl, a soft tip
    ears = {}
    for x, s in ((-1, "L"), (1, "R")):
        at = H + v(x * .400, .400, -.02); up = unit(v(x * .46, .88, .02)); f = v(x * .38, 0, 1)
        fwd = unit(f - up * np.dot(f, up)); across = np.cross(up, fwd); F = np.stack([across, up, fwd])
        L = .66; ears[s] = (at, F, L)
        for i in range(3): R[f"ear{s}{i}"] = at + up * L * i / 3
        n = 16
        for i in range(n):
            u = i / (n - 1); w = .300 * (1 - u) ** .86 + .030
            C.egg(f"ear{s}{min(2, int(u * 3))}", at + up * (L * u - .05) - fwd * .045 * math.sin(u * 2.6), (w, .085, .080 - .038 * u), .045, F)
        for i in range(n - 2):
            u = i / (n - 1); w = .300 * (1 - u) ** .86 + .03
            C.egg(None, at + up * (L * (u * .90 + .055) - .02) + fwd * (.085 - .05 * u), (w * .70, .080, .085 - .025 * u), .03, F, cut=True)
    # eyes: a lid shell, then the almond opening, then room for the ball
    for x, s in ((-1, "L"), (1, "R")):
        c = H + EYE * v(x, 1, 1); Y = rot("y", x * EYEYAW)
        R[f"eye{s}"] = R[f"lid{s}"] = R[f"low{s}"] = c
        C.egg("head", c, EYER * 1.27, .085)
        z, g = C.region(c, EYER * 1.5)
        q = (g - c) @ Y; rr = np.linalg.norm(q, axis=-1)
        C.cut(z, rr - EYER * 1.095, .008)
        C.cut(z, np.maximum(socket(q) * EYER * .80, -q[..., 2]), .020)
    p, t, n, _ = marching_cubes(C.d, 0, spacing=(C.cell,) * 3)
    p += C.low
    return C, R, ears, p, t


def raster(uv, tri, size):
    """Which triangle covers each texel, with barycentric weights."""
    who = np.full((size, size), -1, np.int32); bary = np.zeros((size, size, 3), np.float32)
    P = uv * size - .5
    for i, (a, b, c) in enumerate(P[tri]):
        x0, x1 = int(max(0, math.floor(min(a[0], b[0], c[0])))), int(min(size - 1, math.ceil(max(a[0], b[0], c[0]))))
        y0, y1 = int(max(0, math.floor(min(a[1], b[1], c[1])))), int(min(size - 1, math.ceil(max(a[1], b[1], c[1]))))
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-12 or x1 < x0 or y1 < y0: continue
        X = np.arange(x0, x1 + 1)[None, :]; Y = np.arange(y0, y1 + 1)[:, None]
        u = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / den
        w = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / den
        z = 1 - u - w
        m = (u >= -.02) & (w >= -.02) & (z >= -.02)
        if not m.any(): continue
        who[y0:y1 + 1, x0:x1 + 1][m] = i
        bary[y0:y1 + 1, x0:x1 + 1][m] = np.stack([u, w, z], -1)[m]
    return who, bary


TURNS = [np.linalg.qr(np.random.default_rng(k).normal(size=(3, 3)))[0] for k in range(4)]


def grain(p, flow, cell=.0085, reach=.080, taps=17):
    """Combed hair: white noise smeared along the lie of the coat."""
    out = np.zeros(len(p), np.float32)
    for s in np.linspace(-1, 1, taps):
        for k, turn in enumerate(TURNS):
            q = np.floor(((p + flow * (s * reach)) @ turn) / (cell * (1 + .13 * k)) + 100).astype(np.int64)
            h = (q[:, 0] * 73856093 ^ q[:, 1] * 19349663 ^ q[:, 2] * 83492791) & 0xFFFFFF
            h = (h * 1103515245 + 12345) & 0x7FFFFFFF
            out += (h / 0x7FFFFFFF - .5) * (1 - abs(s) * .7)
    return out / out.std()


def soft(p, f, seed):
    return old.noise(p, f, seed)


def coat(p, n, m, ears, ao):
    """Colour per texel. m holds how much each texel belongs to head, limb, tail, ear, body."""
    head, limb, tail, ear, body = m.T
    h = p - H; hx = np.abs(h[:, 0]); x = np.abs(p[:, 0])
    base, deep, milk = rgb(0xF08A2A), rgb(0xB9490F), rgb(0xFFF4E2)
    j = soft(p, 17, 3) * .022 + soft(p, 45, 4) * .010
    flow = np.tile(v(0, -.55, -.83), (len(p), 1))
    out = unit(h - v(0, -.10, .70)) + v(0, -.10, -.35)
    flow = flow * (1 - head)[:, None] + out * head[:, None]
    flow = flow * (1 - limb)[:, None] + v(0, -1, -.05) * limb[:, None]
    along = unit(np.stack([0 * x, .35 + 0 * x, np.where(p[:, 1] < 1.3, -1.0, .5)], 1)); along[:, 1] = np.where(p[:, 1] > 1.05, 1, .35)
    flow = flow * (1 - tail)[:, None] + along * tail[:, None]
    flow = unit(flow - n * np.sum(flow * n, 1, keepdims=True))
    hair = grain(p, flow); hair = np.clip(hair, -2.5, 2.5)
    j = j + hair * .007
    c = np.tile(base, (len(p), 1))
    c = mix(c, rgb(0xFBA548), .5 * step(.85, .55, p[:, 1]) * body)
    wave = np.sin((p[:, 2] + .30 * np.abs(p[:, 1] - 1.0)) * 15.0 + 1.4)
    c = mix(c, deep, step(.30, .62, wave + j * 9) * step(.66, .92, p[:, 1]) * body * .92)
    c = mix(c, deep, step(.070, .035, x + j) * step(1.02, 1.12, p[:, 1]) * step(.12, -.05, p[:, 2]) * body)
    ring = np.sin(np.arctan2(p[:, 1] - 1.42, -(p[:, 2] + .93)) * 7.6 + .4)
    c = mix(c, deep, step(.05, .35, ring + j * 9) * tail * .92)
    c = mix(c, milk, step(1.80, 1.88, p[:, 1] + j * 2) * step(-1.12, -1.02, p[:, 2]) * tail)
    c = mix(c, deep, step(.50, .78, np.sin(p[:, 1] * 27 + x * 6) + j * 8) * limb * step(.34, .42, p[:, 1]) * .85)
    under = step(.60, .50, p[:, 1] + j * 1.4) * step(.26, .16, x) * body
    bib = step(.16, .22, p[:, 2] - x * .55 + j * 1.6) * step(.40, .55, p[:, 1]) * np.maximum(body, limb * step(.60, .72, p[:, 1]) * .0)
    c = mix(c, milk, np.maximum(under, bib))
    c = mix(c, milk, step(.300, .275, p[:, 1] + j * 1.5) * limb)
    # face
    for off, wd, y0 in ((0, .048, .245), (.165, .040, .285), (.310, .034, .345)):
        q = np.abs(hx - off - .16 * (h[:, 1] - .30)) + j * .55
        taper = np.clip((h[:, 1] - y0) / .22, 0, 1)
        c = mix(c, deep, step(wd, wd * .72, q / np.maximum(.25, taper ** .5)) * step(y0, y0 + .03, h[:, 1]) * step(-.36, -.16, h[:, 2]) * head * .95)
    for y0, L in ((-.02, .56), (-.17, .55)):
        q = np.abs(h[:, 1] - y0 + .26 * (hx - .55)) + j * .5
        c = mix(c, deep, step(.036, .024, q / np.clip((hx - L) / .10, .15, 1)) * step(L, L + .03, hx) * head * .92)
    muzzle = step(-.10, -.135, h[:, 1] + .62 * np.maximum(0, hx - .10) + j * 1.1) * step(.20, .30, h[:, 2])
    bridge = step(.075, .050, hx + .30 * np.maximum(0, h[:, 1] + .08) + j) * step(.12, .07, h[:, 1]) * step(.3, .4, h[:, 2])
    jaw = step(-.355, -.385, h[:, 1] + j * 1.2)
    c = mix(c, milk, np.maximum(np.maximum(muzzle, bridge), jaw) * head)
    pink = np.exp(-((hx - .435) ** 2 / .010 + (h[:, 1] + .215) ** 2 / .0045)) * step(.15, .35, h[:, 2])
    c = mix(c, rgb(0xFF8F7C), pink * .50 * head)
    for x_, s in ((-1, "L"), (1, "R")):
        at, F, L = ears[s]
        q = (p - at) @ F.T; u = q[:, 1] / L; mine = ear * (p[:, 0] * x_ > 0)
        w = .300 * np.clip(1 - u, 0, 1) ** .86 + .03
        c = mix(c, deep, step(.60, .84, u + j * 2) * mine * .92)
        inner = step(.80, .66, np.abs(q[:, 0]) / w) * step(-.1, .35, n @ F[2]) * step(.88, .80, u) * step(-.02, .10, u)
        c = mix(c, rgb(0xFF9C8E), inner * mine)
        lock = step(.012, .040, q[:, 2]) * step(.62, .55, u) * step(.62, .5, np.abs(q[:, 0]) / w)
        c = mix(c, milk, lock * mine)
    # eyeliner and a soft pale ring round the eye
    for x_ in (-1, 1):
        q = (p - H - EYE * v(x_, 1, 1)) @ rot("y", x_ * EYEYAW); r = np.linalg.norm(q, axis=1)
        e = socket(q); near = step(EYER * 1.45, EYER * 1.25, r) * step(0, .05, q[:, 2])
        c = mix(c, mix(np.tile(milk, (len(p), 1)), base, .35), step(.38, .16, e) * near * .8)
        c = mix(c, rgb(0x4A251B), step(EYER * (1.190 + .045 * step(0, .1, q[:, 1])), EYER * (1.165 + .04 * step(0, .1, q[:, 1])), r) * step(.10, .05, e) * step(0, .05, q[:, 2]))
        c = mix(c, rgb(0x3A1C16), step(EYER * 1.13, EYER * 1.11, r))
    dark = step(.3, .1, c.sum(1) / 3)
    c = c * (1 + (hair * .045 * (1 - dark))[:, None])
    shade = np.clip(ao, 0, 1) ** 1.15
    tint = mix(np.tile(v(.46, .27, .26), (len(p), 1)), v(1, 1, 1), shade)
    return np.clip(c * tint, 0, 1)


def details(R, tree):
    gloss, nose, face, ribbon, gold = Part("eye", "eye"), Part("nose", "gloss"), Part("face", "matte"), Part("scarf", "scarf"), Part("bell", "gold")
    lidc, liner = rgb(0xEE9340), rgb(0x3A1C16)
    from mathutils import Vector
    def front(x, y):
        return -tree.ray_cast(Vector((x, -3, y)), Vector((0, 1, 0)))[0].y
    r = EYER
    for x, s in ((-1, "L"), (1, "R")):
        c = R[f"eye{s}"]; Y = rot("y", x * EYEYAW)
        p, t = ball(120, 96)
        q = p[:, [0, 2, 1]] * v(1, -1, 1)                      # pole faces forward, so the iris is made of clean rings
        q = np.stack([p[:, 0], p[:, 2], p[:, 1]], 1); t = t[:, ::-1]
        ang = np.degrees(np.arccos(np.clip(q[:, 2], -1, 1))); az = np.arctan2(q[:, 1], q[:, 0])
        fib = sum(np.sin(az * f + o) * a for f, o, a in ((23, .3, .5), (37, 1.1, .35), (61, 2.2, .3), (11, .8, .35)))
        low = step(.35, -.75, np.sin(az)) * step(14, 46, ang)
        iris = mix(np.tile(rgb(0x4F8F2C), (len(q), 1)), rgb(0xF2DB5A), np.clip(low * .95 + .10 * fib, 0, 1))
        iris = mix(iris, rgb(0x16331A), .72 * step(-.1, .85, np.sin(az)) * step(6, 42, ang))
        iris = mix(iris, rgb(0xE6C24A), .55 * step(38, 33, ang) * step(27, 32, ang))
        pupil = np.hypot(q[:, 0] / .47, q[:, 1] / .56)
        col = mix(iris, rgb(0x07060A), step(1.05, .96, pupil))
        col = mix(col, rgb(0x10160E), step(46, 52, ang))
        col = mix(col, rgb(0xFFF9F0), step(53, 57, ang))
        col = mix(col, rgb(0xE9B9A8), step(62, 80, ang) * .6)
        bulge = 1 + .035 * step(56, 25, ang)
        gloss.add(f"eye{s}", c + (q * bulge[:, None] * r) @ Y.T, t, col, q @ Y.T)
        for dx, dy, size in ((-.27, .33, .165), (.30, -.32, .070)):   # catchlights
            d = unit(v(dx, dy, .86)); f = d @ Y.T; upv = unit(v(0, 1, 0) - f * f[1])
            face.egg("head", c + f * r * 1.031, v(size * r * 1.05, size * r * 1.25, .003), v(1, 1, 1), 28, 12, np.stack([np.cross(upv, f), upv, f], 1))
        for bone, sign, open_ in ((f"lid{s}", 1, 56), (f"low{s}", -1, 54)):
            P, T, K = [], [], []; N, M = 48, 24
            for a in range(M + 1):
                for b in range(N + 1):
                    lat = math.radians(open_ + 126 * a / M); lon = math.radians(-90 + 180 * b / N)
                    q = v(math.sin(lon), math.cos(lon) * math.sin(lat) * sign, math.cos(lon) * math.cos(lat))
                    P.append(q * r * (1.075 if sign > 0 else 1.062)); K.append(liner if a <= 1 else (lidc if sign > 0 else rgb(0xF6B878)))
            for a in range(M):
                for b in range(N):
                    i = a * (N + 1) + b; T += [(i, i + 1, i + N + 1), (i + 1, i + N + 2, i + N + 1)]
            T = np.array(T); T = T if sign > 0 else T[:, ::-1]; P = np.array(P)
            face.add(bone, c + P @ Y.T, T, np.array(K), unit(P) @ Y.T)
        # whiskers
        for i, dy in enumerate((.030, -.005, -.042)):
            a = v(x * .165, H[1] - .255 + dy, 0); a[2] = front(a[0], a[1]) - .006
            pts = [a + v(x * .52 * u, (.10 - .085 * i) * u - .10 * u * u, -.02 * u - .13 * u * u) for u in np.linspace(0, 1, 16)]
            face.rope("head", pts, .0062 * (1 - .85 * np.linspace(0, 1, 16)), rgb(0xFFFDF8), 6)
        for a, b in ((.115, -.240), (.150, -.268), (.105, -.285)):
            q = v(x * a, H[1] + b, 0); q[2] = front(q[0], q[1])
            face.egg("head", q, (.0075, .0075, .004), rgb(0xE6C4AE), 10, 6)
    # nose: a rounded triangle with nostrils
    ny = H[1] - .172; nz = front(0, ny)
    p, t = ball(48, 32); q = p.copy()
    q[:, 0] *= .078 * (1 + .55 * q[:, 1] - .10 * q[:, 1] ** 2); q[:, 1] = q[:, 1] * .050 + .010 * np.abs(p[:, 0]); q[:, 2] *= .040
    nose.add("head", v(0, ny, nz + .006) + q, t, mix(np.tile(rgb(0xF0757A), (len(p), 1)), rgb(0xFFA9A2), step(.0, .8, p[:, 1])))
    for x in (-1, 1): face.egg("head", v(x * .034, ny - .012, nz + .036), (.013, .009, .006), rgb(0x8A3038), 14, 8, rot("z", x * .5))
    ink = rgb(0x6B2F24)
    y0 = ny - .046
    face.rope("head", [v(0, y0 - .058 * u, front(0, y0 - .058 * u) + .001) for u in np.linspace(0, 1, 8)], .0065, ink, 8)
    for x in (-1, 1):
        w = [(x * .118 * u, y0 - .058 - .036 * math.sin(math.pi * u * .95) + .030 * u * u) for u in np.linspace(0, 1, 20)]
        face.rope("head", [v(a, b, front(a, b) + .001) for a, b in w], .0075 * (1 - .55 * np.linspace(0, 1, 20) ** 2), ink, 8)
    J = v(0, y0 - .082, 0); J[2] = front(0, J[1]) - .004; R["jaw"] = J
    face.egg("jaw", J + v(0, -.050, 0), (.060, .056, .026), rgb(0x5A1722), 32, 20)
    face.egg("jaw", J + v(0, -.078, .012), (.040, .030, .022), rgb(0xFF8088), 28, 16)
    # collar: flat leather band with stitching and a ring bell
    c = v(0, 1.085, .195); N, M = 96, 20; P, T, K = [], [], []
    tilt = rot("x", .20); ra, rb = .325, .315
    def loop(a, up, out): return c + (v(math.sin(a) * (ra + out), up, math.cos(a) * (rb + out))) @ tilt.T
    for i in range(N + 1):
        a = 2 * math.pi * i / N
        for j in range(M + 1):
            b = 2 * math.pi * j / M; cb, sb = math.cos(b), math.sin(b)
            P.append(loop(a, .058 * np.sign(sb) * abs(sb) ** .45, .026 * np.sign(cb) * abs(cb) ** .6)); K.append(v(1, 1, 1))
    for i in range(N):
        for j in range(M):
            q = i * (M + 1) + j; T += [(q, q + 1, q + M + 1), (q + 1, q + M + 2, q + M + 1)]
    ribbon.add("chest", P, np.array(T)[:, ::-1], np.array(K))
    for i in range(60):
        a = 2 * math.pi * i / 60
        for u in (-.040, .040): face.rope("chest", [loop(a + d, u, .0275) for d in (0, .035, .062)], .0045, rgb(0xFFF1D0), 5)
    f = loop(0, -.050, .040); R["charm"] = f.copy()
    ring = [f + v(.030 * math.sin(a), -.012 + .030 * math.cos(a), .010) for a in np.linspace(0, 2 * math.pi, 25)]
    gold.rope("charm", ring, .0085, rgb(0xF7B733), 10)
    g = f + v(0, -.112, .022)
    gold.egg("charm", g, .082, rgb(0xFFC43A), 48, 32)
    gold.rope("charm", [g + v(math.sin(a) * .0835, 0, math.cos(a) * .0835) for a in np.linspace(0, 2 * math.pi, 49)], .0085, rgb(0xE99C1E), 10)
    face.egg("charm", g + v(0, -.040, .074), (.015, .015, .008), rgb(0x3E2208), 16, 10)
    face.rope("charm", [g + v(0, -.040 - .035 * u, .074 - .022 * u) for u in np.linspace(0, 1, 5)], .0065, rgb(0x3E2208), 8)
    return [gloss, nose, face, ribbon, gold]


def make(out):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    C, R, ears, p, t = sculpt()
    ob = add_mesh("cat", p, t); me = ob.data; me.shade_smooth(); select(ob)
    m = ob.modifiers.new("relax", "SMOOTH"); m.factor, m.iterations = .5, 2
    bpy.ops.object.modifier_apply(modifier=m.name)
    m = ob.modifiers.new("light", "DECIMATE"); m.ratio = min(1, 60000 / len(t))
    bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.quads_convert_to_tris()
    bpy.ops.uv.smart_project(angle_limit=math.radians(72), island_margin=.003)
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.data.polygons.foreach_set("use_smooth", np.ones(len(ob.data.polygons), bool))
    me = ob.data; nv = len(me.vertices)
    p = np.empty(nv * 3); me.vertices.foreach_get("co", p); p = to_app(p.reshape(-1, 3))
    n = np.empty(nv * 3); me.vertices.foreach_get("normal", n); n = to_app(n.reshape(-1, 3))
    if ((p - p.mean(0)) * n).sum() < 0: raise SystemExit("inside out")
    from mathutils.bvhtree import BVHTree
    parts = details(R, BVHTree.FromObject(ob, bpy.context.evaluated_depsgraph_get()))
    # eyeballs and collar take part in the contact shadows
    for q in parts:
        if q.name in ("eye", "scarf"): d = q.data(); add_mesh(q.name, d["p"], d["t"])
    ao = old.occlusion(ob)
    e = np.empty(len(me.edges) * 2, int); me.edges.foreach_get("vertices", e); e = e.reshape(-1, 2)
    kind = type("K", (), dict(blobs=C.tags))
    j, w = old.weights(kind, p, e)
    near = np.full((nv, len(BONES)), 1e6)
    for b, c, r, F in C.tags: near[:, b] = np.minimum(near[:, b], np.linalg.norm(((p - c) @ F.T) / r, axis=1))
    own = near.argmin(1)
    mask = np.stack([own == ID["head"], (own >= 9) & (own <= 20), (own >= 21) & (own <= 26), (own >= 3) & (own <= 8), own < 2], 1).astype(float)
    deg = np.zeros(nv); np.add.at(deg, e.ravel(), 1)
    for _ in range(2):
        acc = np.zeros_like(mask); np.add.at(acc, e[:, 0], mask[e[:, 1]]); np.add.at(acc, e[:, 1], mask[e[:, 0]])
        mask = .5 * mask + .5 * acc / deg[:, None]
    loops = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", loops)
    uv = np.empty(len(me.loops) * 2); me.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
    uv[:, 1] = 1 - uv[:, 1]                                     # images start at the top
    who, bary = raster(uv, np.arange(len(loops)).reshape(-1, 3), TEX)
    on = who >= 0; tv = loops.reshape(-1, 3)[who[on]]; b = bary[on]
    lerp = lambda a: np.einsum("ij,ij...->i...", b, a[tv])
    img = np.zeros((TEX, TEX, 3), np.float32)
    img[on] = coat(lerp(p), unit(lerp(n)), lerp(mask), ears, lerp(ao))
    ix = ndimage.distance_transform_edt(~on, return_distances=False, return_indices=True)
    img = img[ix[0], ix[1]]
    from PIL import Image
    Image.fromarray((img * 255 + .5).astype(np.uint8)).save(os.path.join(out, "Cat.jpg"), quality=92, subsampling=0)
    key = np.concatenate([loops[:, None], np.round(uv * 65535).astype(int)], 1)
    uq, inv = np.unique(key, axis=0, return_inverse=True); src = uq[:, 0]; z = np.zeros(len(src))
    skin = dict(name="body", material="coat", p=p[src], n=n[src], c=np.ones((len(src), 3)), j=j[src], w=w[src], uv=uq[:, 1:] / 65535,
                fur=z, flow=np.zeros((len(src), 3)), blush=z, t=inv.reshape(-1, 3))
    K = type("K", (), dict(k=0, rest=R))
    old.write(K, [skin] + [q.data() for q in parts], os.path.join(out, "Cat.vpet"))


if __name__ == "__main__":
    os.makedirs(sys.argv[1], exist_ok=True); make(sys.argv[1])
