"""Small mesh kit for the memory house: every function returns points in metres, y up, z towards the viewer."""
import math
import numpy as np


def v(*a): return np.array(a, float)
def unit(a):
    a = np.asarray(a, float); return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)
def rgb(h): return np.array([(h >> 16) & 255, (h >> 8) & 255, h & 255], float) / 255
def rot(axis, a):
    c, s = math.cos(a), math.sin(a)
    return np.array({"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]], "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axis], float)
def aim(d, up=(0, 1, 0)):
    """A turn that takes the y axis to d."""
    y = unit(d); x = np.cross(y, [0, 0, 1.]) if abs(y[2]) < .9 else np.cross(y, [1., 0, 0]); x = unit(x)
    return np.stack([x, y, np.cross(x, y)], 1)


class Mesh:
    """Points, normals, colours, texture places and triangles of one material in one group."""
    def __init__(self): self.p, self.n, self.c, self.u, self.t, self.count = [], [], [], [], [], 0
    def add(self, p, n, c, u, t, turn=None, at=(0, 0, 0)):
        p = np.asarray(p, float); n = np.asarray(n, float)
        if turn is not None: p = p @ np.asarray(turn).T; n = n @ np.asarray(turn).T
        t = np.asarray(t, int); q = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]); wrong = (q * n[t].sum(1)).sum(1) < 0; t = np.where(wrong[:, None], t[:, ::-1], t)
        c = np.asarray(c, float); c = np.tile(c, (len(p), 1)) if c.ndim == 1 else c
        self.p.append(p + np.asarray(at, float)); self.n.append(n); self.c.append(c)
        self.u.append(np.asarray(u, float)); self.t.append(t + self.count); self.count += len(p)
    def data(self):
        return [np.concatenate(a) for a in (self.p, self.n, self.c, self.u, self.t)]


def cuts(h, b, step):
    k = max(1, int(math.ceil(2 * (h - b) / step))); return np.linspace(-h + b, h - b, k + 1)


def rbox(w, h, d, bevel=.012, step=.35, scale=1.0, long=None):
    """A box with softened edges. Texture runs along its longest side, in metres times scale."""
    H = np.array([w, h, d]) / 2; b = min(bevel, H.min() * .45); L = [cuts(H[i], b, step) for i in range(3)]
    P, N, U, T, ids = [], [], [], [], {}
    axis = int(np.argmax(H)) if long is None else long; n = 0
    for a in range(3):
        i, j = (a + 1) % 3, (a + 2) % 3
        for s in (-1, 1):
            g = np.arange(len(L[i]) * len(L[j])).reshape(len(L[i]), len(L[j])) + n; ids[a, s] = g
            A, B = np.meshgrid(L[i], L[j], indexing="ij"); q = np.zeros((A.size, 3)); q[:, i] = A.ravel(); q[:, j] = B.ravel(); q[:, a] = s * H[a]
            m = np.zeros_like(q); m[:, a] = s; P.append(q); N.append(m); n += len(q)
            along = axis if axis != a else i; other = [k for k in (i, j) if k != along][0]
            U.append(np.stack([q[:, other] + .37 * a, q[:, along]], 1) * scale)
            for x in range(len(L[i]) - 1):
                for y in range(len(L[j]) - 1):
                    f = [g[x, y], g[x + 1, y], g[x + 1, y + 1], g[x, y + 1]]
                    if s < 0: f = f[::-1]
                    T += [(f[0], f[1], f[2]), (f[0], f[2], f[3])]
    P, N, U = np.concatenate(P), np.concatenate(N), np.concatenate(U)
    def face(q):
        c = np.cross(P[q[1]] - P[q[0]], P[q[2]] - P[q[0]])
        return q if c @ N[list(q)].sum(0) > 0 else (q[0], q[2], q[1])
    def row(a, s, j, e):                                     # border of face a next to face j on side e, along the third axis
        g = ids[a, s]; k = 0 if e < 0 else -1
        return g[k, :] if (a + 1) % 3 == j else g[:, k]
    for a, j in ((0, 1), (1, 2), (2, 0)):
        for s in (-1, 1):
            for e in (-1, 1):
                r, q = row(a, s, j, e), row(j, e, a, s)
                for k in range(len(r) - 1): T += [face((r[k], r[k + 1], q[k + 1])), face((r[k], q[k + 1], q[k]))]
    at = lambda a, s, e: ids[a, s][0 if e[(a + 1) % 3] < 0 else -1, 0 if e[(a + 2) % 3] < 0 else -1]
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1): e = (x, y, z); T.append(face((at(0, x, e), at(1, y, e), at(2, z, e))))
    return P, N, U, T


def lathe(profile, seg=24, step=None, scale=1.0, sharp=35):
    """Turn (radius, height) points, bottom to top on the outside, into a closed skin."""
    pr = [np.array(q, float) for q in profile]
    if step:
        out = [pr[0]]
        for q in pr[1:]:
            k = max(1, int(np.linalg.norm(q - out[-1]) // step)); a = out[-1]; out += [a + (q - a) * i / k for i in range(1, k + 1)]
        pr = out
    P, N, U, T = [], [], [], []; n = 0
    seg_n = [unit(v(b[1] - a[1], a[0] - b[0])) for a, b in zip(pr, pr[1:])]; run = np.r_[0, np.cumsum([np.linalg.norm(b - a) for a, b in zip(pr, pr[1:])])]
    rows = []                                                # split a ring where the outline has a corner
    for i in range(len(pr)):
        l = seg_n[i - 1] if i else seg_n[0]; r = seg_n[i] if i < len(seg_n) else seg_n[-1]
        if 0 < i < len(pr) - 1 and l @ r < math.cos(math.radians(sharp)): rows += [(i, l), (i, r)]
        else: rows.append((i, unit(l + r)))
    for i, m in rows:
        a = np.linspace(0, 2 * math.pi, seg + 1); s, c = np.sin(a), np.cos(a)
        P.append(np.stack([pr[i][0] * s, np.full(seg + 1, pr[i][1]), pr[i][0] * c], 1)); N.append(np.stack([m[0] * s, np.full(seg + 1, m[1]), m[0] * c], 1))
        U.append(np.stack([a * max(.05, max(q[0] for q in pr)), np.full(seg + 1, run[i])], 1) * scale)
    for k in range(len(rows) - 1):
        if rows[k][0] == rows[k + 1][0]: continue
        for i in range(seg):
            q = k * (seg + 1) + i; w = q + seg + 1; T += [(q, q + 1, w + 1), (q, w + 1, w)]
    return np.concatenate(P), np.concatenate(N), np.concatenate(U), T


def tube(path, radius, seg=10, scale=1.0, cap=True):
    """A skin around a path; radius may change along it."""
    p = np.array(path, float); r = np.broadcast_to(np.asarray(radius, float), (len(p),))
    d = unit(np.gradient(p, axis=0)); x = unit(np.cross(d[0], [0, 0, 1.] if abs(d[0][2]) < .9 else [1., 0, 0])); X = []
    for q in d: x = unit(x - q * (x @ q)); X.append(x)
    X = np.array(X); Y = np.cross(d, X); a = np.linspace(0, 2 * math.pi, seg + 1); run = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    n = np.cos(a)[None, :, None] * X[:, None] + np.sin(a)[None, :, None] * Y[:, None]
    P = (p[:, None] + n * r[:, None, None]).reshape(-1, 3); U = np.stack(np.broadcast_arrays(a[None] * r.mean(), run[:, None]), -1).reshape(-1, 2) * scale; T = []
    for i in range(len(p) - 1):
        for j in range(seg): q = i * (seg + 1) + j; w = q + seg + 1; T += [(q, q + 1, w + 1), (q, w + 1, w)]
    N = n.reshape(-1, 3)
    if cap:
        for i, s in ((0, -1), (len(p) - 1, 1)):
            b = len(P); P = np.r_[P, p[i][None], P[i * (seg + 1):(i + 1) * (seg + 1)]]; N = np.r_[N, np.tile(d[i] * s, (seg + 2, 1))]; U = np.r_[U, np.zeros((seg + 2, 2))]
            T += [(b, b + 1 + j, b + 2 + j) if s > 0 else (b, b + 2 + j, b + 1 + j) for j in range(seg)]
    return P, N, U, T


def sphere(r=(1, 1, 1), seg=16, rings=10):
    r = np.broadcast_to(np.asarray(r, float), (3,)); a, b = np.meshgrid(np.linspace(0, 2 * math.pi, seg + 1), np.linspace(-math.pi / 2, math.pi / 2, rings + 1))
    d = np.stack([np.cos(b) * np.sin(a), np.sin(b), np.cos(b) * np.cos(a)], -1).reshape(-1, 3); T = []
    for i in range(rings):
        for j in range(seg): q = i * (seg + 1) + j; w = q + seg + 1; T += [(q, q + 1, w + 1), (q, w + 1, w)]
    return d * r, unit(d / r), np.stack([a, b], -1).reshape(-1, 2), T


def grid(f, nu, nv, scale=1.0):
    """A sheet from f(u, v) with u and v from 0 to 1; its front is where u turns into v counter-clockwise."""
    a, b = np.meshgrid(np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1)); P = f(a, b).reshape(-1, 3); q = P.reshape(nv + 1, nu + 1, 3)
    N = unit(np.cross(np.gradient(q, axis=1), np.gradient(q, axis=0))).reshape(-1, 3); T = []
    for i in range(nv):
        for j in range(nu): k = i * (nu + 1) + j; w = k + nu + 1; T += [(k, k + 1, w + 1), (k, w + 1, w)]
    return P, N, np.stack([a, b], -1).reshape(-1, 2) * scale, T


def fbm(p, f=1.0, seed=0, octaves=3):
    """Cheap smooth noise from -1 to 1."""
    r = np.random.default_rng(seed); s = np.zeros(len(p)); k = 1.0; w = 0
    for _ in range(octaves):
        for _ in range(3): d = unit(r.normal(size=3)) * f * 2.2; s += k * np.sin(p @ d + r.uniform(0, 7)) * np.cos(p @ np.roll(d, 1) * .8 + r.uniform(0, 7)); w += k * .6
        f *= 2.1; k *= .5
    return np.clip(s / w, -1, 1)
