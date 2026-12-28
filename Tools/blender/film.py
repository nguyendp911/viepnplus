"""The three companions, each sculpted as one smooth surface with real eye sockets and lids.

    python3 Tools/blender/film.py OUT [0 1 2 props]      # cat, corgi, rabbit, bowl + ball + studio light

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
NAMES = ["Cat", "Corgi", "Rabbit"]
KIND = 0
# middle of the head; eye centre from there, radius and outward turn; lid opening half-angles (side, up, down)
FACE = [(v(0, 1.70, .40), v(.288, -.055, .420), .206, .24, (53, 43, 44)),
        (v(0, 1.62, .46), v(.262, .015, .395), .176, .24, (52, 44, 42)),
        (v(0, 1.52, .30), v(.340, -.030, .345), .186, .46, (52, 46, 44))]
H, EYE, EYER, EYEYAW, LIDS = FACE[0]


def choose(k):
    global KIND, H, EYE, EYER, EYEYAW, LIDS
    KIND = k; H, EYE, EYER, EYEYAW, LIDS = FACE[k]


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
    e = np.hypot(ax / LIDS[0], (ay + 2) / np.where(ay > -2, LIDS[1], LIDS[2])) - 1
    return e


def sculpt():
    R = {}
    C = Clay(v(-1.3, -.06, -1.75), v(1.3, 3.05, 1.45), .0190)
    ears = [cat_clay, corgi_clay, rabbit_clay][KIND](C, R)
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


def cat_clay(C, R):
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
    return ears


def quad(C, R, shoulder, hip, build):
    """Four legs. build: arm radius, shin radius, thigh size, paw size, toe spread, hind foot length."""
    arm, shin, thigh, paw, toe, long = build
    for x, s in ((-1, "L"), (1, "R")):
        for limb, top, front in (("arm", shoulder * v(x, 1, 1), True), ("leg", hip * v(x, 1, 1), False)):
            ankle = v(top[0] * 1.03, .17, top[2] + (.03 if front else .02)); ext = 0 if front else long
            knee = (top + ankle) / 2 + v(0, .02, -.03 if front else .05)
            R[f"{limb}{s}0"], R[f"{limb}{s}1"], R[f"{limb}{s}2"] = top, knee, ankle
            if front:
                C.limb(f"arm{s}0", [top + v(0, .07, -.02), knee], [arm, shin], .08)
            else:
                C.egg(f"leg{s}0", top + v(x * .01, .03, .02), thigh, .10)
                C.limb(f"leg{s}0", [top, knee], [shin * 1.35, shin * 1.06], .08)
            C.limb(f"{limb}{s}1", [knee, ankle], [shin, shin * .92], .05)
            C.egg(f"{limb}{s}2", ankle + v(0, -.050, .055 + ext), (paw, .118, paw * 1.22 + ext), .05)
            for q in (-1, 0, 1):
                C.egg(f"{limb}{s}2", ankle + v(q * toe, -.078, .055 + 2 * ext + paw * .87 - abs(q) * .030), (toe * .68, .082, .080), .022)


def ear(C, R, s, x, at, up, fwd, L, width, thick, bow, bowl):
    """A hollow ear. width(u) is the half width, bow(u) pushes it back, bowl is (width share, depth, last u)."""
    up = unit(up); fwd = unit(fwd - up * np.dot(fwd, up)); across = np.cross(up, fwd); F = np.stack([across, up, fwd])
    for i in range(3): R[f"ear{s}{i}"] = at + up * L * i / 3
    n = 22
    for i in range(n):
        u = i / (n - 1)
        C.egg(f"ear{s}{min(2, int(u * 3))}", at + up * (L * u - .05) - fwd * bow(u), (width(u), .085, thick * (1 - .45 * u)), .045, F)
    for i in range(n):
        u = i / (n - 1)
        if u > bowl[2]: break
        C.egg(None, at + up * (L * (u * .92 + .055) - .02) + fwd * (thick * 1.06 - bow(u) - (1 - bowl[1]) * .06), (width(u) * bowl[0], .080, thick * (1 - .35 * u)), .03, F, cut=True)
    return at, F, L


def corgi_width(u): return .215 * (1 - max(0, u) ** 2.1) ** .72 + .060 if u < 1 else .06
def rabbit_width(u): return .120 + .070 * math.sin(math.pi * min(1, max(0, u * .92 + .02)))


def corgi_clay(C, R):
    # long and low: a barrel on short legs, a proud white chest, a round behind
    hips, chest = v(0, .66, -.68), v(0, .70, .08)
    R.update(hips=hips, chest=chest, head=v(0, 1.08, .28))
    C.egg("hips", v(0, .68, -.74), (.420, .390, .370), .1)
    C.egg("hips", v(0, .67, -.40), (.375, .345, .42), .18)
    C.egg("chest", v(0, .68, -.08), (.375, .350, .38), .18)
    C.egg("chest", v(0, .76, .18), (.375, .400, .31), .14)
    C.limb("chest", [v(0, .94, .16), v(0, 1.16, .28)], [.32, .30], .14)
    quad(C, R, v(.235, .50, .24), v(.265, .50, -.72), ((.170), .128, (.190, .235, .265), .152, .094, 0))
    T = [v(0, .84, -1.02), v(0, .90, -1.09), v(0, .96, -1.15), v(0, 1.01, -1.20), v(0, 1.05, -1.24), v(0, 1.08, -1.27), v(0, 1.10, -1.29)]
    tr = [.105, .115, .118, .110, .095, .075, .050]
    for i in range(6):
        R[f"tail{i}"] = T[i]; C.limb(f"tail{i}", [T[i], T[i + 1]], [tr[i], tr[i + 1]], .06)
    # fox face: wide flat skull, full cheeks, a real muzzle
    C.egg("head", H + v(0, .04, -.05), (.640, .520, .550), .1)
    C.egg("head", H + v(0, -.15, .02), (.660, .370, .480), .16)
    for x in (-1, 1):
        C.egg("head", H + v(x * .360, -.19, .13), (.275, .245, .290), .14)
        C.lock("head", H + v(x * .44, -.20, .02), (x * .80, -.50, -.16), .29, .20, .14, (0, .05, -.05))
        C.egg("head", H + v(x * .075, -.205, .690), (.112, .098, .130), .05)
    C.limb("head", [H + v(0, -.10, .42), H + v(0, -.165, .715)], [.185, .118], .13)
    C.limb("head", [H + v(0, -.30, .42), H + v(0, -.300, .660)], [.130, .072], .07)
    for dx, y, L, r in ((-.20, .90, .25, .115), (.20, .90, .25, .115), (0, .86, .32, .150)):
        C.lock("chest", v(dx, y, .36 - abs(dx) * .35), (dx * .4, -1, .30), L, r, .09, (0, 0, -.07))
    for x in (-1, 1): C.lock("hips", v(x * .16, .62, -.97), (x * .30, -1, -.28), .26, .13, .10, (0, 0, .06))
    ears = {}
    for x, s in ((-1, "L"), (1, "R")):
        ears[s] = ear(C, R, s, x, H + v(x * .375, .330, -.06), v(x * .34, .94, -.02), v(x * .30, 0, 1), .62, corgi_width, .080, lambda u: .035 * math.sin(u * 2.4), (.72, .6, .84))
    return ears


def rabbit_clay(C, R):
    # a pear: small shoulders, a big soft behind, long hind feet
    hips, chest = v(0, .66, -.36), v(0, .72, .06)
    R.update(hips=hips, chest=chest, head=v(0, 1.05, .18))
    C.egg("hips", v(0, .66, -.36), (.480, .470, .450), .1)
    C.egg("hips", v(0, .66, -.14), (.400, .400, .36), .18)
    C.egg("chest", v(0, .72, .06), (.335, .380, .30), .18)
    C.limb("chest", [v(0, .86, .08), v(0, 1.10, .18)], [.29, .28], .10)
    quad(C, R, v(.185, .54, .20), v(.330, .52, -.34), (.145, .108, (.200, .290, .330), .132, .082, .085))
    T = [v(0, .80, -.76), v(0, .83, -.81), v(0, .86, -.85), v(0, .88, -.89), v(0, .90, -.92), v(0, .92, -.95), v(0, .94, -.98)]
    tr = [.12, .165, .185, .185, .170, .145, .110]
    for i in range(6):
        R[f"tail{i}"] = T[i]; C.limb(f"tail{i}", [T[i], T[i + 1]], [tr[i], tr[i + 1]], .05)
    # an egg of a head with full lower cheeks and a tiny face
    C.egg("head", H + v(0, .06, -.04), (.600, .590, .570), .1)
    C.egg("head", H + v(0, -.15, .06), (.625, .420, .520), .18)
    for x in (-1, 1):
        C.egg("head", H + v(x * .315, -.215, .200), (.285, .235, .285), .14)
        C.egg("head", H + v(x * .070, -.225, .535), (.108, .094, .095), .05)
    C.egg("head", H + v(0, -.135, .500), (.090, .100, .105), .09)
    C.egg("head", H + v(0, -.320, .460), (.085, .062, .090), .06)
    for dx, y, L, r in ((-.13, .92, .24, .110), (.13, .92, .24, .110), (0, .86, .27, .125)):
        C.lock("chest", v(dx, y, .27 - abs(dx) * .3), (dx * .5, -1, .32), L, r, .09, (0, 0, -.06))
    ears = {}
    for x, s in ((-1, "L"), (1, "R")):
        ears[s] = ear(C, R, s, x, H + v(x * .225, .500, -.10), v(x * .24, .97, -.10), v(x * .34, 0, 1), .98, rabbit_width, .078, lambda u: .05 * math.sin(u * 3), (.66, .6, .90))
    return ears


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
    head, limb, tail, ear_, body = m.T
    h = p - H; hx = np.abs(h[:, 0]); x = np.abs(p[:, 0])
    j = soft(p, 17, 3) * .022 + soft(p, 45, 4) * .010
    flow = np.tile(v(0, -.55, -.83), (len(p), 1))
    out = unit(h - v(0, -.10, .70)) + v(0, -.10, -.35)
    flow = flow * (1 - head)[:, None] + out * head[:, None]
    flow = flow * (1 - limb)[:, None] + v(0, -1, -.05) * limb[:, None]
    along = unit(np.stack([0 * x, .35 + 0 * x, np.where(p[:, 1] < 1.3, -1.0, .5)], 1)); along[:, 1] = np.where(p[:, 1] > 1.05, 1, .35)
    flow = flow * (1 - tail)[:, None] + along * tail[:, None]
    for s, (at, F, L) in ears.items():
        mine = ear_ * (p[:, 0] * (-1 if s == "L" else 1) > 0)
        flow = flow * (1 - mine)[:, None] + F[1] * mine[:, None]
    flow = unit(flow - n * np.sum(flow * n, 1, keepdims=True))
    hair = np.clip(grain(p, flow), -2.5, 2.5)
    j = j + hair * .007
    look = dict(p=p, n=n, h=h, hx=hx, x=x, j=j, head=head, limb=limb, tail=tail, ear=ear_, body=body, ears=ears)
    c, ring, liner = [cat_coat, corgi_coat, rabbit_coat][KIND](**look)
    for x_ in (-1, 1):     # eyeliner and a soft pale ring round the eye
        q = (p - H - EYE * v(x_, 1, 1)) @ rot("y", x_ * EYEYAW); r = np.linalg.norm(q, axis=1)
        e = socket(q); near = step(EYER * 1.45, EYER * 1.25, r) * step(0, .05, q[:, 2])
        c = mix(c, ring, step(.38, .16, e) * near * .8)
        lash = step(0, .1, q[:, 1])
        c = mix(c, liner, step(EYER * (1.190 + .045 * lash), EYER * (1.165 + .04 * lash), r) * step(.10, .05, e) * step(0, .05, q[:, 2]))
        c = mix(c, liner * .8, step(EYER * 1.13, EYER * 1.11, r))
    dark = step(.3, .1, c.sum(1) / 3)
    c = c * (1 + (hair * (.045 if KIND < 2 else .030) * (1 - dark))[:, None])
    shade = np.clip(ao, 0, 1) ** (1.15 if KIND < 2 else .9)
    tint = mix(np.tile([v(.46, .27, .26), v(.46, .30, .27), v(.62, .50, .52)][KIND], (len(p), 1)), v(1, 1, 1), shade)
    return np.clip(c * tint, 0, 1)


def flush(c, hx, h, head, at, much):
    pink = np.exp(-((hx - at[0]) ** 2 / .010 + (h[:, 1] - at[1]) ** 2 / .0045)) * step(.10, .30, h[:, 2])
    return mix(c, rgb(0xFF8F7C), pink * much * head)


def inner_ear(c, p, n, ear, ears, width, pink, last):
    for x_, s in ((-1, "L"), (1, "R")):
        at, F, L = ears[s]
        q = (p - at) @ F.T; u = q[:, 1] / L; mine = ear * (p[:, 0] * x_ > 0)
        w = np.array([width(float(a)) for a in np.linspace(0, 1, 200)])[np.clip(u * 199, 0, 199).astype(int)]
        inner = step(.80, .64, np.abs(q[:, 0]) / w) * step(-.05, .40, n @ F[2]) * step(last, last - .09, u) * step(-.02, .10, u)
        c = mix(c, pink, inner * mine)
    return c


def corgi_coat(p, n, h, hx, x, j, head, limb, tail, ear, body, ears):
    base, deep, milk = rgb(0xE08A34), rgb(0xA8551C), rgb(0xFFF6E8)
    c = np.tile(base, (len(p), 1))
    c = mix(c, deep, .62 * step(.78, 1.02, p[:, 1] + j * 2) * step(.10, -.10, p[:, 2]) * body)      # saddle
    c = mix(c, rgb(0xF3A854), .5 * step(.72, .50, p[:, 1]) * body)
    c = mix(c, deep, .45 * step(.95, 1.08, p[:, 1]) * tail)
    under = step(.52, .43, p[:, 1] + j * 1.4) * step(.36, .24, x) * body
    collar = step(.02, .10, p[:, 2] + .10 * np.abs(p[:, 1] - .85) - x * .28 + j * 1.8) * np.maximum(body, limb * step(.42, .52, p[:, 1]) * step(.24, .14, x))
    seat = step(-.94, -1.02, p[:, 2] + j) * step(.80, .70, p[:, 1] + j) * np.maximum(body, limb)
    c = mix(c, milk, np.maximum(np.maximum(under, collar), seat))
    c = mix(c, milk, step(.335, .305, p[:, 1] + j * 1.6) * limb)
    c = mix(c, milk, step(1.02, 1.08, p[:, 1] + j) * tail * .0)
    # blaze, muzzle, jowls
    blaze = step(.085, .060, hx + j * .7 - .055 * step(.22, .52, h[:, 1])) * step(-.15, .10, h[:, 2])
    muzzle = step(-.030, -.065, h[:, 1] + .95 * np.maximum(0, hx - .125) + j * 1.1) * step(.30, .42, h[:, 2])
    jowl = step(-.200, -.240, h[:, 1] + .22 * step(.2, .5, hx) * (hx - .2) + j * 1.4) * step(-.30, -.12, h[:, 2])
    c = mix(c, deep, .50 * step(.16, .24, hx) * step(.42, .28, hx) * step(.16, .24, h[:, 1]) * step(.42, .30, h[:, 1]) * step(.1, .3, h[:, 2]) * head)
    c = mix(c, milk, np.maximum(np.maximum(blaze, muzzle), jowl) * head)
    for x_ in (-1, 1):        # brow spots
        c = mix(c, rgb(0xFFE3B4), np.exp(-((h[:, 0] - x_ * .215) ** 2 / .0030 + (h[:, 1] - .275) ** 2 / .0014)) * step(.1, .2, h[:, 2]) * head * .95)
    c = flush(c, hx, h, head, (.395, -.150), .42)
    for s, (at, F, L) in ears.items():
        u = ((p - at) @ F[1]) / L
        c = mix(c, deep, step(.55, .95, u + j * 2) * ear * (p[:, 0] * (-1 if s == "L" else 1) > 0) * .75)
    c = inner_ear(c, p, n, ear, ears, corgi_width, rgb(0xFFB09C), .88)
    return c, mix(np.tile(base, (len(p), 1)), rgb(0x7A3B16), .45), rgb(0x35190F)


def rabbit_coat(p, n, h, hx, x, j, head, limb, tail, ear, body, ears):
    base, warm, milk = rgb(0xFFF7EF), rgb(0xF0D9C6), rgb(0xFFFEFB)
    c = np.tile(base, (len(p), 1))
    c = mix(c, warm, .55 * step(.86, 1.08, p[:, 1] + j * 2) * step(.0, -.2, p[:, 2]) * body)
    c = mix(c, milk, step(.60, .45, p[:, 1]) * body)
    c = mix(c, milk, tail)
    c = mix(c, warm, .45 * step(.30, .60, h[:, 1] + j * 2) * step(.25, -.1, h[:, 2]) * head)
    c = mix(c, milk, step(-.05, -.12, h[:, 1] + .5 * np.maximum(0, hx - .1) + j) * step(.2, .3, h[:, 2]) * head)
    c = flush(c, hx, h, head, (.400, -.205), .72)
    for s, (at, F, L) in ears.items():
        u = ((p - at) @ F[1]) / L
        c = mix(c, rgb(0xE3BFA6), step(.70, 1.0, u + j * 2) * ear * (p[:, 0] * (-1 if s == "L" else 1) > 0) * .85)
    c = inner_ear(c, p, n, ear, ears, rabbit_width, rgb(0xFFA9A6), .92)
    c = mix(c, rgb(0xFFC9BE), step(.10, .06, p[:, 1]) * step(-.55, -.8, n[:, 1]) * limb)      # soles
    return c, np.tile(milk, (len(p), 1)), rgb(0x5A2B2C)


def cat_coat(p, n, h, hx, x, j, head, limb, tail, ear, body, ears):
    base, deep, milk = rgb(0xF08A2A), rgb(0xB9490F), rgb(0xFFF4E2)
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
    return c, mix(np.tile(milk, (len(p), 1)), base, .35), rgb(0x4A251B)


def details(R, tree):
    gloss, nose, face, ribbon, gold = Part("eye", "eye"), Part("nose", "gloss"), Part("face", "matte"), Part("scarf", "scarf"), Part("bell", "gold")
    k = KIND
    lidc = rgb([0xEE9340, 0xD98638, 0xFBE9DC][k]); lowc = rgb([0xF6B878, 0xE7A05A, 0xFFF3EA][k]); liner = rgb([0x3A1C16, 0x2C140C, 0x55282A][k])
    # iris: body, glow below, shade above, inner ring, rim
    tones = [rgb(a) for a in [(0x4F8F2C, 0xF2DB5A, 0x16331A, 0xE6C24A, 0x10160E), (0x6E3513, 0xD98A3C, 0x220D05, 0xB8682A, 0x120805), (0x7A3350, 0xF09AA6, 0x2A0E1E, 0xC9607C, 0x1D0A14)][k]]
    px, py = [(.47, .56), (.56, .58), (.54, .57)][k]
    from mathutils import Vector
    def front(x, y):
        return -tree.ray_cast(Vector((x, -3, y)), Vector((0, 1, 0)))[0].y
    r = EYER
    for x, s in ((-1, "L"), (1, "R")):
        c = R[f"eye{s}"]; Y = rot("y", x * EYEYAW)
        p, t = ball(72, 54)
        q = p[:, [0, 2, 1]] * v(1, -1, 1)                      # pole faces forward, so the iris is made of clean rings
        q = np.stack([p[:, 0], p[:, 2], p[:, 1]], 1); t = t[:, ::-1]
        ang = np.degrees(np.arccos(np.clip(q[:, 2], -1, 1))); az = np.arctan2(q[:, 1], q[:, 0])
        fib = sum(np.sin(az * f + o) * a for f, o, a in ((23, .3, .5), (37, 1.1, .35), (61, 2.2, .3), (11, .8, .35)))
        low = step(.35, -.75, np.sin(az)) * step(14, 46, ang)
        iris = mix(np.tile(tones[0], (len(q), 1)), tones[1], np.clip(low * .95 + .10 * fib, 0, 1))
        iris = mix(iris, tones[2], .72 * step(-.1, .85, np.sin(az)) * step(6, 42, ang))
        iris = mix(iris, tones[3], .55 * step(38, 33, ang) * step(27, 32, ang))
        pupil = np.hypot(q[:, 0] / px, q[:, 1] / py)
        col = mix(iris, rgb(0x07060A), step(1.05, .96, pupil))
        col = mix(col, tones[4], step(46, 52, ang))
        col = mix(col, rgb(0xFFF9F0), step(53, 57, ang))
        col = mix(col, rgb(0xE9B9A8), step(62, 80, ang) * .6)
        bulge = 1 + .035 * step(56, 25, ang)
        gloss.add(f"eye{s}", c + (q * bulge[:, None] * r) @ Y.T, t, col, q @ Y.T)
        for dx, dy, size in ((-.27, .33, .165), (.30, -.32, .070)):   # catchlights
            d = unit(v(dx, dy, .86)); f = d @ Y.T; upv = unit(v(0, 1, 0) - f * f[1])
            face.egg("head", c + f * r * 1.031, v(size * r * 1.05, size * r * 1.25, .003), v(1, 1, 1), 28, 12, np.stack([np.cross(upv, f), upv, f], 1))
        for bone, sign, open_ in ((f"lid{s}", 1, 56), (f"low{s}", -1, 54)):
            P, T, K = [], [], []; N, M = 36, 16
            for a in range(M + 1):
                for b in range(N + 1):
                    lat = math.radians(open_ + 126 * a / M); lon = math.radians(-90 + 180 * b / N)
                    q = v(math.sin(lon), math.cos(lon) * math.sin(lat) * sign, math.cos(lon) * math.cos(lat))
                    P.append(q * r * (1.075 if sign > 0 else 1.062)); K.append(liner if a <= 1 else (lidc if sign > 0 else lowc))
            for a in range(M):
                for b in range(N):
                    i = a * (N + 1) + b; T += [(i, i + 1, i + N + 1), (i + 1, i + N + 2, i + N + 1)]
            T = np.array(T); T = T if sign > 0 else T[:, ::-1]; P = np.array(P)
            face.add(bone, c + P @ Y.T, T, np.array(K), unit(P) @ Y.T)
        # whiskers
        if k == 1: continue
        wx, wy, wl = (.165, -.255, .52) if k == 0 else (.130, -.222, .40)
        for i, dy in enumerate((.030, -.005, -.042)):
            a = v(x * wx, H[1] + wy + dy, 0); a[2] = front(a[0], a[1]) - .006
            pts = [a + v(x * wl * u, (.10 - .085 * i) * u - .10 * u * u, -.02 * u - .13 * u * u) for u in np.linspace(0, 1, 16)]
            face.rope("head", pts, .0062 * (1 - .85 * np.linspace(0, 1, 16)), rgb([0xFFFDF8, 0, 0xE8D8CC][k]), 6)
        for a, b in ((wx - .050, wy + .015), (wx - .015, wy - .013), (wx - .060, wy - .030)):
            q = v(x * a, H[1] + b, 0); q[2] = front(q[0], q[1])
            face.egg("head", q, (.0075, .0075, .004), rgb(0xE6C4AE), 10, 6)
    # nose: a rounded triangle with nostrils; the dog's is big, dark and wet
    nw, nh, nd = [(.078, .050, .040), (.112, .078, .070), (.056, .037, .030)][k]
    ny = H[1] + [-.172, -.112, -.150][k]; nz = front(0, ny - (.03 if k == 1 else 0)) - (.022 if k == 1 else 0)
    p, t = ball(48, 32); q = p.copy()
    q[:, 0] *= nw * (1 + [.55, .30, .55][k] * q[:, 1] - .10 * q[:, 1] ** 2); q[:, 1] = q[:, 1] * nh + .010 * np.abs(p[:, 0]); q[:, 2] *= nd
    a, b = [rgb(z) for z in [(0xF0757A, 0xFFA9A2), (0x1E1416, 0x4A3638), (0xF08A8E, 0xFFBDB6)][k]]
    nose.add("head", v(0, ny, nz + .006) + q, t, mix(np.tile(a, (len(p), 1)), b, step(.0, .8, p[:, 1])))
    for x in (-1, 1): face.egg("head", v(x * nw * .44, ny - nh * .24, nz + nd * .88), (nw * .17, nh * .18, .006), rgb([0x8A3038, 0x050304, 0x9C464E][k]), 14, 8, rot("z", x * .5))
    ink = rgb([0x6B2F24, 0x3A1D16, 0x9A5450][k])
    drop, mw, sag, lift = [(.058, .118, .036, .030), (.070, .150, .040, .040), (.040, .078, .026, .022)][k]
    y0 = ny - nh * .92
    face.rope("head", [v(0, y0 - drop * u, front(0, y0 - drop * u) + .001) for u in np.linspace(0, 1, 8)], .0065, ink, 8)
    for x in (-1, 1):
        w = [(x * mw * u, y0 - drop - sag * math.sin(math.pi * u * .95) + lift * u * u) for u in np.linspace(0, 1, 20)]
        face.rope("head", [v(a, b, front(a, b) + .001) for a, b in w], .0075 * (1 - .55 * np.linspace(0, 1, 20) ** 2), ink, 8)
    J = v(0, y0 - drop - .024, 0); J[2] = front(0, J[1]) - .004; R["jaw"] = J
    g = [1, 1.25, .72][k]
    face.egg("jaw", J + v(0, -.050 * g, 0), (.060 * g, .056 * g, .026), rgb(0x5A1722), 32, 20)
    face.egg("jaw", J + v(0, -.078 * g, .012), (.040 * g, .030 * g, .022), rgb(0xFF8088), 28, 16)
    # collar: flat leather band with stitching and a ring bell
    c, lean, ra, rb = [(v(0, 1.085, .195), .20, .325, .315), (v(0, .985, .205), .30, .395, .375), (v(0, .985, .125), .22, .368, .362)][k]; N, M = 96, 20; P, T, K = [], [], []
    tilt = rot("x", lean)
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
    # a bow for dressed-up days
    bow = Part("bow", "scarf"); o = loop(0, .012, .062)
    for x in (-1, 1):
        p, t = ball(48, 32); q = p.copy()
        pinch = .30 + .70 * np.clip((q[:, 0] * x + 1) / 2, 0, 1) ** .8
        q[:, 1] *= .098 * pinch * (1 + .06 * np.sin(q[:, 0] * 9)); q[:, 2] *= .050 * pinch; q[:, 0] *= .118
        crease = .80 + .20 * np.clip((p[:, 0] * x + 1) / 2, 0, 1)
        bow.add("chest", o + v(x * .118, .012, 0) + q @ rot("z", x * .22).T, t, np.tile(crease[:, None], (1, 3)))
        pts = [o + v(x * (.02 + .10 * u), -.02 - .17 * u, .004 + .012 * math.sin(u * 3)) for u in np.linspace(0, 1, 9)]
        bow.rope("charm", pts, .022 + .022 * np.linspace(0, 1, 9), v(.86, .86, .86), 12)
    bow.egg("chest", o + v(0, .008, .012), (.040, .050, .040), v(.92, .92, .92), 28, 18)
    # a small crown for grown companions, resting on the skull
    crown = Part("crown", "gold"); gems = Part("gems", "gloss")
    top = tree.ray_cast(Vector((0, -H[2] - .06, 6)), Vector((0, 0, -1)))[0].z
    base = v(0, top + .012, H[2] + .06); lean = rot("x", .10); cr = .150
    def on(a, up, out=0): return base + v(math.sin(a) * (cr + out), up, math.cos(a) * (cr + out)) @ lean.T
    P, T, K = [], [], []; N, M = 120, 8
    for i in range(N + 1):
        a = 2 * math.pi * i / N; peak = abs(math.cos(a * 2.5)) ** 2.2
        for j in range(M + 1):
            u = j / M; up = -.03 + u * (.070 + .105 * peak)
            P += [on(a, up, .012 + .030 * u), on(a, up, .030 * u - .002)]; K += [rgb(0xFFC63E), rgb(0xF0A824)]
    w = 2 * (M + 1)
    for i in range(N):
        for j in range(M):
            q = i * w + 2 * j; T += [(q, q + w, q + 2), (q + 2, q + w, q + w + 2), (q + 1, q + 3, q + w + 1), (q + 3, q + w + 3, q + w + 1)]
        q = i * w + 2 * M; T += [(q, q + w, q + 1), (q + 1, q + w, q + w + 1)]
    crown.add("head", P, T, np.array(K))
    crown.rope("head", [on(a, -.022, .010) for a in np.linspace(0, 2 * math.pi, 61)], .013, rgb(0xFFD25A), 10)
    for i in range(5):
        a = 2 * math.pi * i / 5
        crown.egg("head", on(a, .158, .044), .020, rgb(0xFFE08A), 20, 14)
        gems.egg("head", on(a, .035, .022), .021, rgb([0xD9203A, 0x1E9E62, 0x2A6FE0, 0xD9203A, 0x1E9E62][i]), 20, 14)
    return [gloss, nose, face, ribbon, gold, bow, crown, gems]


def make(k, out):
    choose(k); name = NAMES[k]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    C, R, ears, p, t = sculpt()
    ob = add_mesh(name, p, t); me = ob.data; me.shade_smooth(); select(ob)
    m = ob.modifiers.new("relax", "SMOOTH"); m.factor, m.iterations = .5, 2
    bpy.ops.object.modifier_apply(modifier=m.name)
    m = ob.modifiers.new("light", "DECIMATE"); m.ratio = min(1, 44000 / len(t))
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
    Image.fromarray((img * 255 + .5).astype(np.uint8)).save(os.path.join(out, name + ".jpg"), quality=88, subsampling=0)
    key = np.concatenate([loops[:, None], np.round(uv * 65535).astype(int)], 1)
    uq, inv = np.unique(key, axis=0, return_inverse=True); src = uq[:, 0]; z = np.zeros(len(src))
    skin = dict(name="body", material="coat", p=p[src], n=n[src], c=np.ones((len(src), 3)), j=j[src], w=w[src], uv=uq[:, 1:] / 65535,
                fur=z, flow=np.zeros((len(src), 3)), blush=z, t=inv.reshape(-1, 3))
    K = type("K", (), dict(k=k, rest=R, yaws=[q[3] for q in FACE]))
    old.write(K, [skin] + [q.data() for q in parts], os.path.join(out, name + ".vpet"))


def lathe(part, bone, at, profile, colors, seg=72, turn=None):
    """Turn a profile of (radius, height) into a surface; listed from the outside in."""
    pr = np.array(profile, float); P, T, K = [], [], []; M = len(pr)
    for i in range(seg + 1):
        a = 2 * math.pi * i / seg
        for (r, y), c in zip(pr, colors): P.append((r * math.sin(a), y, r * math.cos(a))); K.append(c)
    for i in range(seg):
        for j in range(M - 1):
            q = i * M + j; T += [(q, q + M, q + 1), (q + 1, q + M, q + M + 1)]
    P = np.array(P); P = P if turn is None else P @ turn.T
    part.add(bone, P + at, T, np.array(K))


def spline(pts, n=48):
    from scipy.interpolate import PchipInterpolator
    pts = np.array(pts, float); u = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]; q = np.linspace(0, u[-1], n)
    return np.stack([PchipInterpolator(u, pts[:, i])(q) for i in range(2)], 1)


def props(out):
    """The food bowl with its biscuits, and the ball. They stand on their own, no skeleton."""
    r = np.random.default_rng(4); choose(0)
    bowl, food, toy = Part("bowl", "scarf"), Part("food", "matte"), Part("ball", "gloss")
    pr = spline([(0, .004), (.33, .004), (.372, .022), (.350, .080), (.318, .150), (.312, .182), (.296, .192), (.280, .180), (.262, .110), (.20, .070), (0, .064)], 60)
    band = [v(1, .97, .90) if .060 < y < .098 and R > .33 else v(.96, .96, .96) if i < 40 else v(1, .95, .88) for i, (R, y) in enumerate(pr)]
    lathe(bowl, "hips", v(0, 0, 0), pr, band)
    for i in range(46):
        a = i * 2.39996; d = .235 * math.sqrt((i + .5) / 46); up = .125 + .070 * (1 - (d / .235) ** 2) + r.uniform(-.008, .008)
        T = rot("y", r.uniform(0, 6)) @ rot("x", r.uniform(-.7, .7)); c = rgb([0xB4703A, 0xC98645, 0x9C5A2C][i % 3])
        at = v(d * math.cos(a), up, d * math.sin(a))
        food.egg("hips", at, (.046, .026, .046), c, 18, 12, T)
        food.egg("hips", at + v(0, .021, 0) @ T.T, (.014, .008, .014), c * .55, 8, 6, T)
    p, t = ball(96, 64); az = np.arctan2(p[:, 0], p[:, 2]); wave = p[:, 1] - .42 * np.sin(2 * az) * np.sqrt(1 - p[:, 1] ** 2)
    seam = np.exp(-(wave / .055) ** 2)
    col = mix(mix(np.tile(rgb(0xF4B21E), (len(p), 1)), rgb(0xE4483A), step(-.02, .02, wave)), v(1, .97, .90), step(.35, .75, seam))
    toy.add("hips", p * (.195 - .006 * seam)[:, None], t, col)
    K = type("K", (), dict(k=0, rest={b: v(0, 0, 0) for b in BONES}, yaws=[0, 0, 0]))
    old.write(K, [q.data() for q in (bowl, food, toy)], os.path.join(out, "Props.vpet"))


def studio(path, w=256, h=128):
    """The soft boxes around the pets, as a Radiance picture for image based lighting."""
    lin = lambda c: np.array([((q / 255 + .055) / 1.055) ** 2.4 for q in ((c >> 16) & 255, (c >> 8) & 255, c & 255)])
    S = 3; W, Hh = w * S, h * S
    th = math.pi * (np.arange(Hh) + .5) / Hh; ph = 2 * math.pi * (np.arange(W) + .5) / W - math.pi
    d = np.stack([np.sin(th)[:, None] * np.sin(ph), np.cos(th)[:, None] * np.ones(W), -np.sin(th)[:, None] * np.cos(ph)], -1)
    # the middle of an equirectangular picture looks down -z
    y = d[..., 1]
    s = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))
    c = np.array([.34, .24, .18]) + (np.array([.62, .60, .58]) - np.array([.34, .24, .18])) * s(-.6, .05, y)[..., None]
    c = c + (np.array([.72, .80, .95]) - c) * s(0, .9, y)[..., None]
    for at, bw, bh, power, tint in [((-7, 8, 8), 5.5, 6.5, 9, 0xfff0dc), ((9, 4, 5), 2.2, 6, 3.2, 0xdfeaff), ((5, 7, -9), 7, 4, 6, 0xffe2c4), ((-9, 3, -5), 3, 6, 3, 0xcfe0ff)]:
        at = np.array(at, float); f = unit(np.array([0, 1, 0]) - at); sx = unit(np.cross([0, 1, 0], f)); sy = np.cross(f, sx)
        k = d @ f; k = np.where(np.abs(k) > 1e-4, k, 1e-4)
        hit = (at @ f) / k; q = d * hit[..., None] - at
        inside = (hit > 0) & (np.abs(q @ sx) < bw / 2) & (np.abs(q @ sy) < bh / 2)
        c = np.where(inside[..., None], lin(tint) * power, c)
    c = c.reshape(h, S, w, S, 3).mean((1, 3))
    m = c.max(-1); e = np.ceil(np.log2(m)).astype(int); px = np.zeros((h, w, 4), np.uint8)
    px[..., :3] = np.clip(c / (2.0 ** e)[..., None] * 256, 0, 255); px[..., 3] = e + 128
    with open(path, "wb") as f:
        f.write(f"#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y {h} +X {w}\n".encode())
        for row in px:                                          # new-style runs, all literal
            f.write(bytes([2, 2, w >> 8, w & 255]))
            for ch in range(4):
                line = row[:, ch].tobytes()
                for i in range(0, w, 128): f.write(bytes([len(line[i:i + 128])]) + line[i:i + 128])


if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for a in sys.argv[2:] or ["0", "1", "2", "props"]:
        if a == "props": props(out); studio(os.path.join(out, "Studio.hdr"))
        else: make(int(a), out)
