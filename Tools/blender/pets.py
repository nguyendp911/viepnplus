"""Model the three ViePN companions in Blender and export them for SceneKit.

    pip install bpy==5.3.1 numpy pillow
    python3 Tools/blender/pets.py            # App/Pets/Pet*.vpet, App/Pets/Fur.png
    python3 Tools/blender/pets.py --blend D  # also keep editable .blend files in D

Everything is original. The app's space is used throughout: y up, the pet looks to +z,
paws on y=0. Blender objects are built with (x,-z,y).
Bones only have a rest position; their rest rotation is always the identity.
"""
import json, math, os, struct, sys
import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "App", "Pets")
SHELLS = 9

BONES = ["hips", "chest", "head",
         "earL0", "earL1", "earL2", "earR0", "earR1", "earR2",
         "armL0", "armL1", "armL2", "armR0", "armR1", "armR2",
         "legL0", "legL1", "legL2", "legR0", "legR1", "legR2",
         "tail0", "tail1", "tail2", "tail3", "tail4", "tail5",
         "eyeL", "eyeR", "lidL", "lidR", "lowL", "lowR", "jaw", "charm"]
ID = {n: i for i, n in enumerate(BONES)}
PARENT = {"hips": None, "chest": "hips", "head": "chest", "tail0": "hips", "jaw": "head", "charm": "chest"}
for s in "LR":
    PARENT.update({f"ear{s}0": "head", f"arm{s}0": "chest", f"leg{s}0": "hips",
                   f"eye{s}": "head", f"lid{s}": "head", f"low{s}": "head"})
    for k in ("ear", "arm", "leg"):
        PARENT.update({f"{k}{s}1": f"{k}{s}0", f"{k}{s}2": f"{k}{s}1"})
for i in range(1, 6):
    PARENT[f"tail{i}"] = f"tail{i-1}"


def v(*a): return np.array(a, float)
def rgb(h): return v(h >> 16, (h >> 8) & 255, h & 255) / 255
def unit(a): return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)
def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)
def mix(a, b, k): return a + (b - a) * np.asarray(k)[..., None]


SPECIES = [
    dict(name="cat", head=v(0, 1.70, .40), skull=v(.80, .69, .66), hips=v(0, .80, -.46), chest=v(0, .82, .10),
         neck=v(0, 1.18, .26), arm=v(.255, .66, .27), leg=v(.29, .66, -.50), paw=.165, limb=.150, thigh=.24,
         belly=(.43, .41, .47), rump=(.42, .41, .40), chestr=(.40, .43, .38),
         ear=dict(at=v(.47, .40, -.02), dir=v(.36, .90, -.06), len=.60, w=.345, t=.085, tip=.055, pow=1.15),
         eye=v(.335, -.005, .475), eyer=.212, snout=(.135, -.235, .545, .165, .130, .135), nose=v(0, -.165, .672),
         tail=[v(0, .92, -.80), v(0, .98, -1.03), v(0, 1.14, -1.21), v(0, 1.36, -1.29), v(0, 1.58, -1.25), v(0, 1.76, -1.14), v(0, 1.88, -.99)],
         tailr=[.115, .115, .115, .115, .115, .105, .09]),
    dict(name="corgi", head=v(0, 1.62, .48), skull=v(.74, .65, .62), hips=v(0, .70, -.60), chest=v(0, .72, .10),
         neck=v(0, 1.08, .30), arm=v(.27, .54, .30), leg=v(.29, .54, -.64), paw=.165, limb=.155, thigh=.25,
         belly=(.44, .39, .58), rump=(.45, .42, .42), chestr=(.44, .46, .40),
         ear=dict(at=v(.43, .36, -.06), dir=v(.30, .95, -.05), len=.74, w=.315, t=.085, tip=.10, pow=1.6),
         eye=v(.300, .020, .440), eyer=.190, snout=(.105, -.215, .600, .165, .145, .235), nose=v(0, -.120, .812),
         tail=[v(0, .86, -.96), v(0, .93, -1.05), v(0, 1.00, -1.12), v(0, 1.07, -1.18), v(0, 1.13, -1.22), v(0, 1.18, -1.25), v(0, 1.22, -1.27)],
         tailr=[.12, .13, .135, .13, .12, .10, .08]),
    dict(name="rabbit", head=v(0, 1.58, .36), skull=v(.735, .67, .64), hips=v(0, .72, -.40), chest=v(0, .74, .10),
         neck=v(0, 1.08, .24), arm=v(.225, .56, .26), leg=v(.33, .58, -.40), paw=.150, limb=.135, thigh=.30,
         belly=(.45, .43, .44), rump=(.47, .46, .44), chestr=(.38, .41, .36),
         ear=dict(at=v(.25, .50, -.10), dir=v(.20, .97, -.10), len=1.08, w=.185, t=.085, tip=.10, pow=3.2),
         eye=v(.365, .000, .420), eyer=.205, snout=(.115, -.215, .540, .150, .125, .120), nose=v(0, -.150, .652),
         tail=[v(0, .86, -.80), v(0, .89, -.85), v(0, .92, -.89), v(0, .94, -.93), v(0, .96, -.96), v(0, .98, -.99), v(0, 1.0, -1.02)],
         tailr=[.15, .19, .21, .21, .19, .16, .12]),
]


class Kind:
    """Ellipsoids tagged with a bone. They are both the clay and the source of skin weights."""
    def __init__(self, k):
        self.k = k
        self.s = SPECIES[k]
        self.blobs = []
        self.rest = {}
        self.build()

    def blob(self, bone, c, r, frame=None):
        self.blobs.append((ID[bone], np.array(c, float), np.array(r, float), np.eye(3) if frame is None else frame))

    def tube(self, bone, a, b, ra, rb, n=7):
        for i in range(n):
            u = i / (n - 1)
            self.blob(bone, a + (b - a) * u, np.ones(3) * (ra + (rb - ra) * u))

    def build(self):
        s, R = self.s, self.rest
        h = s["head"]
        R["hips"], R["chest"], R["head"] = s["hips"], s["chest"], s["neck"]
        self.blob("hips", s["hips"], s["rump"])
        mid = (s["hips"] + s["chest"]) / 2
        self.blob("hips", mid + v(0, -.02, -.08), s["belly"])
        self.blob("chest", mid + v(0, -.02, .08), s["belly"])
        self.blob("chest", s["chest"] + v(0, .02, .08), s["chestr"])
        self.tube("chest", s["chest"] + v(0, .22, .08), s["neck"], .37, .36, 5)
        a, b, c = s["skull"]
        self.blob("head", h, s["skull"])
        self.blob("head", h + v(0, .12, -.06), v(a * .93, b * .93, c * .95))
        for x in (-1, 1):  # cheeks
            self.blob("head", h + v(x * a * .56, -.20, .10), v(.33, .30, .40))
        sx, sy, sz, ra, rb, rc = s["snout"]
        for x in (-1, 1):
            self.blob("head", h + v(x * sx, sy, sz), v(ra, rb, rc))
        self.blob("head", h + v(0, sy + .075, sz - .02), v(ra * .95, rb * .95, rc))
        self.blob("head", h + v(0, sy - .105, sz - .055), v(.125, .085, .13))
        self.frames = {}
        for x, side in ((-1, "L"), (1, "R")):
            e = s["ear"]
            at = h + e["at"] * v(x, 1, 1)
            up = unit(e["dir"] * v(x, 1, 1))
            fwd = unit(v(x * .30, 0, 1) - up * np.dot(v(x * .30, 0, 1), up))
            across = np.cross(up, fwd)
            F = np.stack([across, up, fwd])      # rows: across, up, front
            self.frames[side] = (at, F, e)
            for i in range(3):
                R[f"ear{side}{i}"] = at + up * e["len"] * i / 3
            n = 22
            for i in range(n):
                u = i / (n - 1)
                w = e["tip"] + (e["w"] - e["tip"]) * (1 - u ** e["pow"])
                if self.k == 2:
                    w = e["w"] * (0.62 + .38 * math.sin(math.pi * min(1, .12 + u * .80))) * (1 if u < .8 else math.sqrt(max(.05, 1 - ((u - .8) / .22) ** 2)))
                t = e["t"] * (1 - .35 * u)
                self.blob(f"ear{side}{min(2, int(u * 3))}", at + up * (e["len"] * u - .06), v(w, .07, t), F)
            for limb, P, front in (("arm", s["arm"], True), ("leg", s["leg"], False)):
                top = P * v(x, 1, 1)
                paw = s["paw"]
                ankle = v(top[0], .17, top[2] + (.02 if front else 0))
                knee = (top + ankle) / 2 + v(0, .02, -.035 if front else .055)
                R[f"{limb}{side}0"], R[f"{limb}{side}1"], R[f"{limb}{side}2"] = top, knee, ankle
                if front:
                    self.blob(f"arm{side}0", top + v(0, .02, 0), v(.19, .22, .20))
                    self.tube(f"arm{side}0", top, knee, s["limb"] * 1.06, s["limb"], 5)
                else:
                    th = s["thigh"]
                    self.blob(f"leg{side}0", top + v(0, .02, .02), v(th * .82, th * 1.08, th * 1.12))
                    self.tube(f"leg{side}0", top, knee, th * .72, s["limb"] * 1.04, 5)
                self.tube(f"{limb}{side}1", knee, ankle, s["limb"], s["limb"] * .96, 5)
                long = .10 if self.k == 2 and not front else .035
                self.blob(f"{limb}{side}2", ankle + v(0, -.040, .045 + long), v(paw * 1.10, .128, paw * 1.18 + long))
                for q in (-1, 0, 1):   # toes
                    self.blob(f"{limb}{side}2", ankle + v(q * paw * .62, -.070, .150 + 2 * long - abs(q) * .028), v(.070, .085, .085))
            R[f"eye{side}"] = R[f"lid{side}"] = R[f"low{side}"] = h + s["eye"] * v(x, 1, 1)
        T, tr = s["tail"], s["tailr"]
        for i in range(6):
            R[f"tail{i}"] = T[i]
            self.tube(f"tail{i}", T[i], T[i + 1], tr[i], tr[i + 1], 4)
        R["jaw"] = h + v(0, s["snout"][1] - .075, s["snout"][2] + s["snout"][5] - .10)
        R["charm"] = s["chest"] + v(0, .30, .43)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def to_blender(p): return np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1)
def to_app(p): return np.stack([p[:, 0], p[:, 2], -p[:, 1]], 1)


def add_mesh(name, pos, tris):
    me = bpy.data.meshes.new(name)
    me.from_pydata(to_blender(np.asarray(pos, float)).tolist(), [], [tuple(map(int, t)) for t in tris])
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def ball(seg=32, ring=20):
    p, t = [], []
    for i in range(ring + 1):
        a = math.pi * i / ring
        for j in range(seg + 1):
            b = 2 * math.pi * j / seg
            p.append((math.sin(a) * math.sin(b), math.cos(a), math.sin(a) * math.cos(b)))
    for i in range(ring):
        for j in range(seg):
            q = i * (seg + 1) + j
            if i: t.append((q, q + seg + 1, q + 1))
            if i < ring - 1: t.append((q + 1, q + seg + 1, q + seg + 2))
    return np.array(p), np.array(t)


def select(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def sculpt(kind):
    """Clay: join the ellipsoids, fuse them with a voxel remesh, then relax."""
    P, T, n = [], [], 0
    bp, bt = ball(28, 18)
    for _, c, r, F in kind.blobs:
        P.append(c + (bp * r) @ F)
        T.append(bt + n)
        n += len(bp)
    ob = add_mesh("clay", np.concatenate(P), np.concatenate(T))
    select(ob)
    m = ob.modifiers.new("fuse", "REMESH")
    m.mode, m.voxel_size, m.use_smooth_shade = "VOXEL", .038, True
    m = ob.modifiers.new("relax", "SMOOTH")
    m.factor, m.iterations = .5, 9
    for mod in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)
    # inner ear bowl
    p = np.empty(len(ob.data.vertices) * 3); ob.data.vertices.foreach_get("co", p)
    p = to_app(p.reshape(-1, 3))
    nr = np.empty_like(p).ravel(); ob.data.vertices.foreach_get("normal", nr)
    nr = to_app(nr.reshape(-1, 3))
    for side, (at, F, e) in kind.frames.items():
        q = (p - at) @ F.T
        u = q[:, 1] / e["len"]
        wide = ear_width(kind, e, u)
        inside = step(.95, .25, np.abs(q[:, 0]) / wide) * step(.02, .2, u) * step(1.0, .78, u) * step(.2, .7, nr @ F[2])
        p -= F[2] * (inside * .065)[:, None]
    ob.data.vertices.foreach_set("co", to_blender(p).ravel())
    m = ob.modifiers.new("soft", "SMOOTH"); m.factor, m.iterations = .5, 3
    bpy.ops.object.modifier_apply(modifier=m.name)
    ob.data.update()
    return ob


def ear_width(kind, e, u):
    u = np.clip(u, 0, 1)
    if kind.k == 2:
        return e["w"] * (.62 + .38 * np.sin(np.pi * np.minimum(1, .12 + u * .8))) * np.where(u < .8, 1, np.sqrt(np.maximum(.05, 1 - ((u - .8) / .22) ** 2)))
    return e["tip"] + (e["w"] - e["tip"]) * (1 - u ** e["pow"])


def weights(kind, p, edges):
    near = np.full((len(p), len(BONES)), 1e6)
    for b, c, r, F in kind.blobs:
        near[:, b] = np.minimum(near[:, b], np.linalg.norm(((p - c) @ F.T) / r, axis=1))
    w = np.maximum(near, .25) ** -9.0
    w /= w.sum(1, keepdims=True)
    deg = np.zeros(len(p))
    np.add.at(deg, edges[:, 0], 1); np.add.at(deg, edges[:, 1], 1)
    for _ in range(7):
        acc = np.zeros_like(w)
        np.add.at(acc, edges[:, 0], w[edges[:, 1]]); np.add.at(acc, edges[:, 1], w[edges[:, 0]])
        w = .4 * w + .6 * acc / deg[:, None]
    order = np.argsort(-w, 1)[:, :4]
    top = np.take_along_axis(w, order, 1)
    top /= top.sum(1, keepdims=True)
    q = np.floor(top * 255).astype(int)
    q[:, 0] += 255 - q.sum(1)
    return order, q


def noise(p, f, seed=0):
    r = np.random.default_rng(seed)
    out = np.zeros(len(p))
    for _ in range(7):
        d = unit(r.normal(size=3))
        out += np.sin(p @ d * f * r.uniform(.7, 1.4) + r.uniform(0, 6.3))
    return out / 7


def paint(kind, p, n, owner):
    """Coat colour, hair length and hair direction for every vertex."""
    s, k = kind.s, kind.k
    h = p - s["head"]
    x = np.abs(p[:, 0])
    head = owner == ID["head"]
    limb = (owner >= ID["armL0"]) & (owner <= ID["legR2"])
    tail = (owner >= ID["tail0"]) & (owner <= ID["tail5"])
    ear = (owner >= ID["earL0"]) & (owner <= ID["earR2"])
    body = ~(head | limb | tail | ear)
    j = noise(p, 9, 3) * .035
    base = rgb([0xF39A3E, 0xDE8A3A, 0xFFF7EC][k])
    deep = rgb([0xC4621C, 0xB9682A, 0xEBD9C6][k])
    milk = rgb([0xFFF3DE, 0xFFF8EC, 0xFFFDF8][k])
    c = np.tile(base, (len(p), 1))
    length = np.full(len(p), .075)
    flow = np.tile(v(0, -.75, -.65), (len(p), 1))

    # back is a touch deeper than the flanks
    c = mix(c, deep, (.35 if k != 2 else .22) * step(.80, 1.25, p[:, 1]) * body)
    if k == 0:  # mackerel stripes
        wave = np.sin((p[:, 2] + .20 * np.abs(p[:, 1] - .95)) * 15.5 + 1.0)
        c = mix(c, deep, step(.25, .62, wave + j * 3) * step(.68, .92, p[:, 1]) * body * .85)
        spine = step(.085, .03, x) * step(1.05, 1.2, p[:, 1]) * body
        c = mix(c, deep, spine * .8)
        rings = np.sin(np.linalg.norm(p - s["tail"][0], axis=1) * 15)
        c = mix(c, deep, step(.0, .4, rings) * tail * .85)
        c = mix(c, deep, step(.45, .75, np.sin(p[:, 1] * 24)) * limb * step(.30, .42, p[:, 1]) * .7)
    if k == 1:
        c = mix(c, rgb(0x8E4B22), .55 * step(1.02, 1.22, p[:, 1] + j) * body)
    # belly, chest and socks
    low = step(.62, .46, p[:, 1] + j) * body
    bib = step(.30, .44, p[:, 2] + .25 * (1.0 - p[:, 1]) + j - x * .35) * (body | (limb & (p[:, 1] > .5)))
    c = mix(c, milk, np.maximum(low, bib))
    c = mix(c, milk, step(.36 if k else .28, .27 if k else .20, p[:, 1] + j) * limb)
    # head
    hx = np.abs(h[:, 0])
    if k == 0:
        for off, width, y0 in ((0, .045, .25), (.17, .040, .27), (.32, .036, .33)):
            m = step(width, width * .45, np.abs(hx - off - .10 * (h[:, 1] - .3) + j * .4)) * step(y0, y0 + .10, h[:, 1]) * step(-.25, .05, h[:, 2])
            c = mix(c, deep, m * head * .92)
        for y0 in (-.04, -.19):   # cheek stripes
            m = step(.035, .014, np.abs(h[:, 1] - y0 + .20 * (hx - .55) + j * .3)) * step(.52, .60, hx) * step(-.2, .0, h[:, 2])
            c = mix(c, deep, m * head * .85)
        mask = step(.0, -.13, h[:, 1] - .06 + .42 * np.maximum(0, hx - .16) + j) * step(.22, .36, h[:, 2])
        mask *= step(.52, .40, hx)
    elif k == 1:
        blaze = step(.125, .075, hx + j * .6 - .05 * step(.3, .55, h[:, 1])) * step(.0, .25, h[:, 2])
        mask = step(.03, -.10, h[:, 1] - .02 + .60 * np.maximum(0, hx - .15) + j) * step(.12, .30, h[:, 2])
        mask = np.maximum(mask, blaze)
        jowl = step(-.20, -.34, h[:, 1] + j)
        mask = np.maximum(mask, jowl)
    else:
        mask = np.zeros(len(p))
        c = mix(c, rgb(0xF3DFCB), .55 * step(.30, .62, h[:, 1]) * head)
    c = mix(c, milk, mask * head)
    blush = np.exp(-((hx - (.52 if k != 1 else .47)) ** 2 / .012 + (h[:, 1] + .20) ** 2 / .006)) * step(.2, .35, h[:, 2]) * head
    # ears
    for side, (at, F, e) in kind.frames.items():
        q = (p - at) @ F.T
        u = q[:, 1] / e["len"]
        mine = np.isin(owner, [ID[f"ear{side}{i}"] for i in range(3)])
        inner = step(.80, .58, np.abs(q[:, 0]) / ear_width(kind, e, u)) * step(.05, .75, n @ F[2]) * step(.90, .80, u)
        if k != 2:
            c = mix(c, deep, step(.66, .92, u) * mine * (.9 if k == 0 else .5))
        else:
            c = mix(c, rgb(0xEAD3BE), step(.62, .98, u) * mine * .8)
        c = mix(c, rgb([0xF6B3A4, 0xF3BBA8, 0xF9BDB7][k]), inner * mine * step(.0, .12, u))
        length = np.where(mine, .040 * (1 - .75 * inner) * step(1.12, .85, u) + .010, length)
        flow = np.where(mine[:, None], F[1], flow)
    # hair
    out = unit(h - v(0, -.12, .75))
    flow = np.where(head[:, None], out + v(0, -.18, -.35), flow)
    lh = .060 + .055 * step(.30, .62, hx) * step(.10, -.15, h[:, 1]) + .035 * step(.45, .62, h[:, 1]) * step(.25, .05, hx)
    face = step(.18, .48, h[:, 2]) * step(.42, .28, np.hypot(hx * .9, h[:, 1] + .12))
    lh = lh * (1 - .55 * face)
    eye = np.linalg.norm(h - s["eye"], axis=1) if False else np.hypot(hx - s["eye"][0], h[:, 1] - s["eye"][1])
    front = step(.1, .3, h[:, 2])
    lh = lh * (1 - front * step(s["eyer"] * 1.40, s["eyer"] * 1.02, eye))
    snout = np.hypot(hx * .95, h[:, 1] - s["snout"][1] - .03)
    lh = lh * (1 - .55 * front * step(.30, .16, snout))
    nose = np.linalg.norm((np.stack([hx, h[:, 1], h[:, 2]], 1) - s["nose"]), axis=1)
    lh = lh * step(.07, .15, nose)
    length = np.where(head, lh, length)
    chest = step(.25, .45, p[:, 2]) * step(.45, .8, p[:, 1])
    length = np.where(body, .080 + (.075 if k == 1 else .05) * chest + (.035 if k == 1 else .01) * step(-.55, -.80, p[:, 2]), length)
    flow = np.where((body & (chest > .3))[:, None], v(0, -1, .10), flow)
    length = np.where(limb, .052 * step(.05, .24, p[:, 1]) + .018, length)
    flow = np.where(limb[:, None], v(0, -1, -.1), flow)
    along = unit(np.array(s["tail"][6]) - np.array(s["tail"][0]))
    length = np.where(tail, [.095, .16, .17][k], length)
    flow = np.where(tail[:, None], along if k != 2 else unit(p - s["tail"][3]) * .2, flow)
    # paw pads and undersides stay short
    length = length * step(-.98, -.75, n[:, 1]) + .008
    flow = flow - n * np.sum(flow * n, 1, keepdims=True)
    f = np.linalg.norm(flow, axis=1, keepdims=True)
    flow = flow / np.maximum(1, f)
    length = np.clip(length * (1 + .28 * noise(p, 14, 9)), .006, .24)
    c = c * (1 + noise(p, 22, 5)[:, None] * .035)
    return np.clip(c, 0, 1), length, flow, blush


def occlusion(ob):
    """Contact shading, baked by Cycles into the vertices."""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 48
    sc.world = bpy.data.worlds.new("w")
    sc.world.light_settings.distance = .55
    at = ob.data.color_attributes.new("ao", "FLOAT_COLOR", "POINT")
    ob.data.color_attributes.active_color = at
    if not ob.data.materials: ob.data.materials.append(bpy.data.materials.new("fur"))
    select(ob)
    bpy.ops.object.bake(type="AO", target="VERTEX_COLORS")
    a = np.empty(len(ob.data.vertices) * 4)
    ob.data.color_attributes["ao"].data.foreach_get("color", a)
    return np.clip(a.reshape(-1, 4)[:, 0], 0, 1)


class Part:
    """Hand-made accessory geometry: every piece belongs to one bone."""
    def __init__(self, name, material):
        self.name, self.material = name, material
        self.p, self.n, self.c, self.b, self.t = [], [], [], [], []
        self.count = 0

    def add(self, bone, p, t, color, n=None):
        p = np.asarray(p, float); t = np.asarray(t, int)
        if n is None:
            n = np.zeros_like(p)
            f = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
            for i in range(3): np.add.at(n, t[:, i], f)
        color = np.asarray(color, float)
        if color.ndim == 1: color = np.tile(color, (len(p), 1))
        self.p.append(p); self.n.append(unit(n)); self.c.append(color)
        self.b.append(np.full(len(p), ID[bone])); self.t.append(t + self.count)
        self.count += len(p)

    def egg(self, bone, c, r, color, seg=20, ring=12, turn=None):
        p, t = ball(seg, ring)
        r = np.asarray(r, float) * np.ones(3)
        q, n = p * r, unit(p / r)
        if turn is not None: q, n = q @ turn.T, n @ turn.T
        self.add(bone, q + c, t, color, n)

    def rope(self, bone, pts, rad, color, seg=8, colors=None):
        pts = np.asarray(pts, float)
        rad = np.ones(len(pts)) * rad
        tan = unit(np.gradient(pts, axis=0))
        P, C = [], []
        for i, (q, d) in enumerate(zip(pts, tan)):
            a = unit(np.cross(d, v(0, 0, 1) if abs(d[2]) < .8 else v(0, 1, 0))); b = np.cross(d, a)
            for j in range(seg):
                w = 2 * math.pi * j / seg
                P.append(q + (a * math.cos(w) + b * math.sin(w)) * rad[i])
                C.append(color if colors is None else colors[i])
        T = []
        for i in range(len(pts) - 1):
            for j in range(seg):
                a, b = i * seg + j, i * seg + (j + 1) % seg
                T += [(a, b, a + seg), (b, b + seg, a + seg)]
        self.add(bone, P, T, np.array(C))

    def data(self):
        n = np.concatenate(self.n)
        return dict(name=self.name, material=self.material, p=np.concatenate(self.p), n=n, c=np.concatenate(self.c),
                    j=np.concatenate(self.b)[:, None] * [1, 0, 0, 0], w=np.tile([255, 0, 0, 0], (self.count, 1)),
                    t=np.concatenate(self.t))


def rot(axis, a):
    c, s = math.cos(a), math.sin(a)
    return np.array({"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]], "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axis])


def surface_z(tree, x, y):
    """Front surface of the head at x,y."""
    from mathutils import Vector
    hit = tree.ray_cast(Vector((x, -3, y)), Vector((0, 1, 0)))
    return -hit[0].y


def accessories(kind, ob):
    from mathutils.bvhtree import BVHTree
    s, k, h = kind.s, kind.k, kind.s["head"]
    tree = BVHTree.FromObject(ob, bpy.context.evaluated_depsgraph_get())
    gloss, face, scarf, knot, crown = (Part("gloss", "gloss"), Part("face", "matte"), Part("scarf", "scarf"),
                                      Part("knot", "scarf"), Part("crown", "gold"))
    r = s["eyer"]
    iris = [(rgb(0x5E8F2E), rgb(0xE9CC4E)), (rgb(0x5A2E16), rgb(0xB9723A)), (rgb(0x5B2A3A), rgb(0xC06A74))][k]
    coat = rgb([0xF0963B, 0xD98637, 0xFFF4E8][k])
    lash = rgb(0x3A2018)
    for x, side in ((-1, "L"), (1, "R")):
        c = h + s["eye"] * v(x, 1, 1)
        yaw = rot("y", x * getattr(kind, 'yaws', [.30, .24, .42])[k])
        # eyeball: iris, pupil and limbal ring painted by angle from the gaze axis
        p, t = ball(48, 40)
        ang = np.degrees(np.arccos(np.clip(p[:, 2], -1, 1)))
        col = mix(np.tile(iris[1], (len(p), 1)), iris[0], step(-.55, .75, p[:, 1] + .15 * noise(p, 30, 2)))
        col = mix(col, rgb(0x130B10), step(43, 38, ang) if k else step(1.0, .86, np.hypot(p[:, 0] / .54, p[:, 1] / .66)))
        col = mix(col, rgb(0x1C1014), step(54, 62, ang))
        col = mix(col, rgb(0xFFFAF2), step(68, 73, ang))
        gloss.add(f"eye{side}", c + (p * r) @ yaw.T, t, col, p @ yaw.T)
        for dx, dy, size in ((-.36, .42, .235), (.34, -.34, .110)):
            d = unit(v(dx, dy, .82)) @ yaw.T
            f = unit(d); up = unit(v(0, 1, 0) - f * f[1]); right = np.cross(up, f)
            gloss.egg(f"head", c + d * r * .985, v(size * r * 1.05, size * r * 1.2, .010), v(1, 1, 1), 16, 10, np.stack([right, up, f], 1))
        # eyelids: two caps that turn about the eye's own x axis, open at rest
        for bone, sign, open_ in ((f"lid{side}", 1, 70), (f"low{side}", -1, 74)):
            P, T, C = [], [], []
            N, M = 28, 12
            for a in range(M + 1):
                for b in range(N + 1):
                    lat = math.radians(open_ + (118 - 0) * a / M)       # 0 = straight ahead, going over the top
                    lon = math.radians(-90 + 180 * b / N)
                    q = v(math.sin(lon), math.cos(lon) * math.sin(lat) * sign, math.cos(lon) * math.cos(lat))
                    P.append(q * r * (1.055 + (.02 if a == 0 else 0)))
                    C.append(lash if a == 0 and sign > 0 else (coat if sign > 0 or k == 2 else mix(coat, rgb(0xFFF3DE), .5)))
            for a in range(M):
                for b in range(N):
                    q = a * (N + 1) + b
                    T += [(q, q + 1, q + N + 1), (q + 1, q + N + 2, q + N + 1)]
            T = np.array(T)
            if sign < 0: T = T[:, ::-1]
            P = np.array(P)
            face.add(bone, c + P @ yaw.T, T, np.array(C), unit(P) @ yaw.T)
        # upper lash line, follows the upper lid
        pts = []
        for b in range(15):
            lon = math.radians(-72 + 144 * b / 14); lat = math.radians(68)
            pts.append(c + (v(math.sin(lon), math.cos(lon) * math.sin(lat), math.cos(lon) * math.cos(lat)) * r * 1.075) @ yaw.T)
        face.rope(f"lid{side}", pts, [.004 + .013 * math.sin(math.pi * min(1, .08 + i / 15)) for i in range(15)], lash, 6)
        # brow
        if k < 2:
            px, py = x * (s["eye"][0] - .02), s["eye"][1] + r + .13
            z = surface_z(tree, px, h[1] + py)
            face.egg("head", v(px, h[1] + py, z + .035), v(.062, .024, .022), rgb([0xA44E16, 0xFFF3E0][k]), 14, 8, rot("z", x * .16))
        # whiskers
        if k != 1:
            for q in (-1, 0, 1):
                a = v(x * (s["snout"][0] + .10), h[1] + s["snout"][1] + .03 + q * .035, 0)
                a[2] = surface_z(tree, a[0], a[1]) - .01
                pts = [a + v(x * .50 * u, q * .075 * u + .05 * math.sin(u * 2.4) - .05 * u * u, -.10 * u + .05 * math.sin(u * 3)) for u in np.linspace(0, 1, 9)]
                face.rope("head", pts, np.linspace(.0075, .0018, 9), rgb([0xFFFFFF, 0, 0xE9DCD2][k]), 5)
    # nose
    n = h + s["nose"]
    z = surface_z(tree, 0, n[1])
    size = [v(.078, .054, .050), v(.105, .076, .065), v(.062, .045, .040)][k]
    p, t = ball(26, 18)
    q = p.copy(); q[:, 0] *= 1 + .28 * q[:, 1]          # wider at the top
    gloss.add("head", v(0, n[1], z + size[2] * .30) + q * size, t, rgb([0xE07B76, 0x2A1A1C, 0xEE9A98][k]), unit(p / size))
    # mouth: a soft ω under the nose, and a jaw that opens
    y0 = n[1] - size[1] * .9
    ink = rgb([0x7A3A28, 0x3A211C, 0xA86A62][k])
    def on(x, y, lift=.006): return v(x, y, surface_z(tree, x, y) + lift)
    depth = [.070, .085, .060][k]
    face.rope("head", [on(0, y0 - depth * u) for u in np.linspace(0, 1, 5)], .009, ink, 6)
    for x in (-1, 1):
        w = [.115, .135, .090][k]
        face.rope("head", [on(x * w * u, y0 - depth - .040 * math.sin(math.pi * u) + .022 * u * u) for u in np.linspace(0, 1, 11)],
                  [.009 - .004 * i / 10 for i in range(11)], ink, 6)
    J = kind.rest["jaw"]
    yj = y0 - depth - .020
    J[:] = on(0, yj, .0)
    face.egg("jaw", J + v(0, -.062, .000), v([.070, .088, .055][k], .066, .030), rgb(0x6B2330), 20, 14)
    face.egg("jaw", J + v(0, -.092, .014), v([.047, .062, .038][k], .036, .026), rgb(0xF58A8A), 18, 12)
    # claws of light: toe creases
    for limb in ("arm", "leg"):
        for side in "LR":
            a = kind.rest[f"{limb}{side}2"]
            lon = .10 if k == 2 and limb == "leg" else .035
            for q in (-1, 1):
                x = a[0] + q * s["paw"] * .32
                pts = []
                for y in np.linspace(.055, .135, 6):
                    pts.append(on_paw(tree, x, y, a[2] + (.62 if limb == "arm" else .50)))
                face.rope(f"{limb}{side}2", pts, [.003, .007, .008, .008, .006, .002], mix(rgb([0xD79A6C, 0xCFA98C, 0xD9BFB2][k]), rgb(0x8A5A44), .25), 6)
    # scarf: a soft ring round the neck with a small fold, plus the bell
    c = s["neck"] + v(0, [-.055, -.065, -.055][k], -.03); R1, R2 = [(.395, .375), (.405, .39), (.385, .37)][k]
    N, M = 56, 16
    P, T, C = [], [], []
    for i in range(N + 1):
        a = 2 * math.pi * i / N
        for j in range(M + 1):
            b = 2 * math.pi * j / M
            fold = 1 + .10 * math.sin(a * 5 + math.sin(b) * 2) * max(0, math.cos(b))
            rr = v(.078, .098)
            d = v(math.sin(a), 0, math.cos(a))
            P.append(c + d * v(R1, 0, R2) + d * math.cos(b) * rr[0] * fold + v(0, math.sin(b) * rr[1] * fold - .085 * math.cos(a), 0))
            C.append(v(1, 1, 1) * (.86 + .14 * math.cos(b)))
    for i in range(N):
        for j in range(M):
            q = i * (M + 1) + j
            T += [(q, q + M + 1, q + 1), (q + 1, q + M + 1, q + M + 2)]
    scarf.add("chest", P, T, np.array(C))
    front = c + v(0, -.085, R2 + .085)
    kind.rest["charm"][:] = front + v(0, .01, 0)
    for x in (-1, 1):
        knot.egg("chest", front + v(x * .135, .02, -.005), v(.135, .092, .058), v(1, 1, 1), 24, 14, rot("z", x * .32))
        knot.egg("charm", front + v(x * .070, -.165, -.018), v(.050, .135, .026), v(.9, .9, .9), 20, 14, rot("z", x * .26))
    knot.egg("chest", front + v(0, .02, .018), v(.058, .060, .055), v(.92, .92, .92), 18, 12)
    gold = rgb(0xFFC83D)
    bell = Part("bell", "gold")
    bell.egg("charm", front + v(0, -.085, .030), v(.082, .080, .080), gold, 28, 18)
    P = [front + v(math.sin(a) * .084, -.088, .030 + math.cos(a) * .082) for a in np.linspace(0, 2 * math.pi, 29)]
    bell.rope("charm", P, .012, rgb(0xE79B1E), 8)
    bell.egg("charm", front + v(0, -.128, .096), v(.017, .024, .012), rgb(0x5A3510), 12, 8)
    # crown for grown companions
    top = h + v(0, s["skull"][1] + .055, .10)
    ring = [top + v(math.sin(a) * .185, 0, math.cos(a) * .165) for a in np.linspace(0, 2 * math.pi, 41)]
    crown.rope("head", ring, .026, gold, 10)
    crown.rope("head", [q + v(0, .045, 0) for q in ring], .014, rgb(0xFFE07A), 8)
    for i in range(5):
        a = 2 * math.pi * i / 5
        o = top + v(math.sin(a) * .188, 0, math.cos(a) * .168)
        pts = [o + v(math.sin(a) * .03 * u, .165 * u, math.cos(a) * .03 * u) for u in np.linspace(0, 1, 7)]
        crown.rope("head", pts, np.linspace(.040, .012, 7), gold, 10)
        crown.egg("head", pts[-1] + v(0, .012, 0), v(.026, .026, .026), [rgb(0xE8453C), rgb(0x2FB57C), rgb(0x3D8BEA)][i % 3], 14, 10)
    if k == 2:   # a marigold by the right ear
        at, F, e = kind.frames["R"]
        o = at + F[1] * .10 + F[2] * .135 + F[0] * -.03
        for i in range(8):
            a = i * math.pi / 4
            d = F[0] * math.cos(a) + F[1] * math.sin(a)
            face.egg("earR0", o + d * .085, v(.056, .056, .024), rgb(0xFFC93F), 14, 10, np.stack([F[0], F[1], F[2]], 1))
        face.egg("earR0", o + F[2] * .018, v(.050, .050, .034), rgb(0xF08A1D), 16, 10, np.stack([F[0], F[1], F[2]], 1))
    return [face, gloss, scarf, knot, bell, crown]


def on_paw(tree, x, y, z):
    from mathutils import Vector
    hit = tree.ray_cast(Vector((x, -z, y)), Vector((0, 1, 0)))
    return v(x, y, -hit[0].y + .004)


def furmesh(kind):
    ob = sculpt(kind)
    me = ob.data
    select(ob)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.quads_convert_to_tris()
    bpy.ops.uv.smart_project(angle_limit=math.radians(70), island_margin=.002)
    bpy.ops.object.mode_set(mode="OBJECT")
    ao = occlusion(ob)
    nv = len(me.vertices)
    p = np.empty(nv * 3); me.vertices.foreach_get("co", p); p = to_app(p.reshape(-1, 3))
    n = np.empty(nv * 3); me.vertices.foreach_get("normal", n); n = to_app(n.reshape(-1, 3))
    e = np.empty(len(me.edges) * 2, int); me.edges.foreach_get("vertices", e); e = e.reshape(-1, 2)
    loops = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", loops)
    uv = np.empty(len(me.loops) * 2); me.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
    j, w = weights(kind, p, e)
    near = np.full((nv, len(BONES)), 1e6)
    for b, c, r, F in kind.blobs:
        near[:, b] = np.minimum(near[:, b], np.linalg.norm(((p - c) @ F.T) / r, axis=1))
    col, length, flow, blush = paint(kind, p, n, near.argmin(1))
    col = col * mix(np.tile(v(.66, .58, .56), (nv, 1)), v(1, 1, 1), step(.05, .85, ao))
    key = np.concatenate([loops[:, None], np.round(uv * 65535).astype(int)], 1)
    uniq, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    src = uniq[:, 0]
    return ob, dict(name="fur", material="fur", p=p[src], n=n[src], c=col[src], j=j[src], w=w[src], uv=uniq[:, 1:] / 65535,
                    fur=length[src], flow=flow[src], blush=blush[src], t=inv.reshape(-1, 3))


def write(kind, parts, path):
    blob = bytearray()
    meshes = []
    for m in parts:
        nv = len(m["p"])
        assert nv < 65536
        z = np.zeros((nv, 1))
        rec = np.zeros(nv, dtype=[("p", "<i2", 3), ("fur", "u1"), ("blush", "u1"), ("n", "i1", 3), ("x", "u1"), ("flow", "i1", 3), ("y", "u1"),
                                  ("c", "u1", 3), ("a", "u1"), ("uv", "<u2", 2), ("j", "u1", 4), ("w", "u1", 4)])
        rec["p"] = np.round(m["p"] * 8192)
        rec["n"] = np.round(m["n"] * 127)
        rec["c"] = np.round(np.clip(m["c"], 0, 1) * 255)
        rec["a"] = 255
        rec["j"], rec["w"] = m["j"], m["w"]
        if "uv" in m:
            rec["uv"] = np.round(m["uv"] * 65535)
            rec["fur"] = np.round(m["fur"] * 1000)
            rec["flow"] = np.round(m["flow"] * 127)
            rec["blush"] = np.round(m["blush"] * 255)
        idx = m["t"].astype("<u2")
        meshes.append(dict(name=m["name"], material=m["material"], vertices=nv, indices=int(idx.size), offset=len(blob)))
        blob += rec.tobytes() + idx.tobytes()
        while len(blob) % 4: blob += b"\0"
    head = dict(kind=kind.k, eyeYaw=getattr(kind, 'yaws', [.30, .24, .42])[kind.k], stride=rec.dtype.itemsize, shells=SHELLS, meshes=meshes,
                bones=[dict(name=b, parent=ID[PARENT[b]] if PARENT[b] else -1, rest=[round(float(q), 5) for q in kind.rest[b]]) for b in BONES])
    text = json.dumps(head, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(path, "wb") as f:
        f.write(b"VPET" + struct.pack("<I", len(text)) + text + blob)
    print(path, os.path.getsize(path), [(m["name"], m["vertices"], m["indices"] // 3) for m in meshes])


def furatlas(path):
    """Nine slices through one patch of hair, 3 x 3, luminance is the strand tint."""
    from PIL import Image
    size, grid = 682, 3
    r = np.random.default_rng(7)
    height = np.zeros((size, size), np.float32)
    tint = np.zeros((size, size), np.float32)
    count = 95000
    X, Y = r.uniform(0, size, count), r.uniform(0, size, count)
    H = r.uniform(.45, 1.0, count) ** .8
    # hairs gather in small tufts
    cx, cy = r.uniform(0, size, 5200), r.uniform(0, size, 5200)
    from scipy.spatial import cKDTree
    d, i = cKDTree(np.stack([cx, cy], 1)).query(np.stack([X, Y], 1))
    X += (cx[i] - X) * .30; Y += (cy[i] - Y) * .30
    H *= np.clip(1.12 - d / 13, .5, 1)
    S = r.uniform(.86, 1.0, count)
    rad = 2
    for x, y, h, s in zip(X, Y, H, S):
        ix, iy = int(x), int(y)
        for a in range(-rad, rad + 1):
            for b in range(-rad, rad + 1):
                q = math.hypot(ix + a - x + .5, iy + b - y + .5) / 1.95
                if q < 1:
                    z = h * (1 - q ** 1.6)
                    u, w = (iy + b) % size, (ix + a) % size
                    if z > height[u, w]: height[u, w] = z; tint[u, w] = s
    img = np.zeros((size * grid, size * grid, 2), np.uint8)
    for k in range(SHELLS):
        lo = k / SHELLS * .88
        a = np.clip((height - lo) / .11, 0, 1)
        if k == 0: a = np.maximum(a, .75)
        row, col = divmod(k, grid)
        img[row * size:(row + 1) * size, col * size:(col + 1) * size, 0] = np.where(tint > 0, tint, .93) * 255
        img[row * size:(row + 1) * size, col * size:(col + 1) * size, 1] = a * 255
    Image.fromarray(img, "LA").save(path)
    print(path, os.path.getsize(path))


def armature(kind, ob):
    """Only for the .blend file, so the pet can be posed by hand."""
    arm = bpy.data.armatures.new("rig"); rig = bpy.data.objects.new("rig", arm)
    bpy.context.scene.collection.objects.link(rig)
    select(rig)
    bpy.ops.object.mode_set(mode="EDIT")
    for b in BONES:
        q = to_blender(kind.rest[b][None])[0]
        e = arm.edit_bones.new(b); e.head = q; e.tail = q + v(0, 0, .12)
        if PARENT[b]: e.parent = arm.edit_bones[PARENT[b]]
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def make(k, keep=None):
    reset()
    kind = Kind(k)
    ob, fur = furmesh(kind)
    parts = [fur] + [p.data() for p in accessories(kind, ob)]
    os.makedirs(OUT, exist_ok=True)
    write(kind, parts, os.path.join(OUT, f"Pet{k}.vpet"))
    if keep:
        rig = armature(kind, ob)
        bpy.data.objects.remove(ob)
        for m in parts:
            o = add_mesh(m["name"], m["p"], m["t"])
            a = o.data.color_attributes.new("coat", "BYTE_COLOR", "POINT")
            a.data.foreach_set("color_srgb", np.concatenate([m["c"], np.ones((len(m["c"]), 1))], 1).ravel())
            mat = bpy.data.materials.new(m["name"]); mat.use_nodes = True
            nt = mat.node_tree; q = nt.nodes.new("ShaderNodeVertexColor"); q.layer_name = "coat"
            nt.links.new(q.outputs[0], nt.nodes["Principled BSDF"].inputs["Base Color"])
            o.data.materials.append(mat); o.data.shade_smooth()
            for b, name in enumerate(BONES):
                sel = [(int(i), float(m["w"][i, q]) / 255) for i, q in zip(*np.nonzero(m["j"] == b)) if m["w"][i, q]]
                if sel:
                    g = o.vertex_groups.new(name=name)
                    for i, w in sel: g.add([i], w, "ADD")
            o.modifiers.new("rig", "ARMATURE").object = rig; o.parent = rig
        os.makedirs(keep, exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(os.path.join(keep, kind.s["name"] + ".blend")), compress=True)


if __name__ == "__main__":
    keep = sys.argv[sys.argv.index("--blend") + 1] if "--blend" in sys.argv else None
    only = [int(a) for a in sys.argv[1:] if a.isdigit()] or [0, 1, 2]
    for k in only: make(k, keep)
    if "--fur" in sys.argv or not os.path.exists(os.path.join(OUT, "Fur.png")): furatlas(os.path.join(OUT, "Fur.png"))
