"""Render exported pets with Cycles, straight from the .vpet files the app loads.

A pose is {"kind":0,"bones":[[x,y,z, qx,qy,qz,qw, sx,sy,sz], ...local...],"hide":["crown"],"scarf":[r,g,b]}.
"""
import json, os, struct, sys
import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
PETS = os.path.join(HERE, "..", "..", "App", "Pets")
REC = np.dtype([("p", "<i2", 3), ("fur", "u1"), ("blush", "u1"), ("n", "i1", 3), ("x", "u1"), ("flow", "i1", 3), ("y", "u1"),
                ("c", "u1", 3), ("a", "u1"), ("uv", "<u2", 2), ("j", "u1", 4), ("w", "u1", 4)])
SCARF = [(0x15, 0xa4, 0x8b), (0xe2, 0x39, 0x37), (0xfb, 0xb1, 0x33)]


def load(k):
    raw = open(os.path.join(PETS, f"Pet{k}.vpet"), "rb").read()
    n = struct.unpack("<I", raw[4:8])[0]
    head = json.loads(raw[8:8 + n]); base = 8 + n
    for m in head["meshes"]:
        m["v"] = np.frombuffer(raw, REC, m["vertices"], base + m["offset"])
        m["t"] = np.frombuffer(raw, "<u2", m["indices"], base + m["offset"] + m["vertices"] * REC.itemsize).reshape(-1, 3).astype(int)
    return head


def linear(c): return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)


def matrices(head, bones):
    rest = np.array([b["rest"] for b in head["bones"]])
    out = []
    for i, b in enumerate(head["bones"]):
        p = b["parent"]
        if bones is None:
            q = np.eye(4); q[:3, 3] = rest[i] - (rest[p] if p >= 0 else 0)
        else:
            t = bones[i]; x, y, z, w = t[3:7]
            r = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                          [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
            q = np.eye(4); q[:3, :3] = r * np.array(t[7:10]); q[:3, 3] = t[:3]
        out.append(q if p < 0 else out[p] @ q)
    for i in range(len(out)):
        s = np.eye(4); s[:3, 3] = -rest[i]
        out[i] = out[i] @ s
    return np.array(out)


def skin(M, v, p, n):
    w = v["w"] / 255.0
    A = np.einsum("ij,ijkl->ikl", w, M[v["j"]])
    return np.einsum("ijk,ik->ij", A[:, :3, :3], p) + A[:, :3, 3], np.einsum("ijk,ik->ij", A[:, :3, :3], n)


def mesh(name, p, n, t, c, uv, mat):
    me = bpy.data.meshes.new(name)
    q = np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1)
    me.vertices.add(len(q)); me.vertices.foreach_set("co", q.astype("f").ravel())
    me.loops.add(t.size); me.loops.foreach_set("vertex_index", t.ravel().astype("i"))
    me.polygons.add(len(t)); me.polygons.foreach_set("loop_start", np.arange(0, t.size, 3, dtype="i"))
    me.update(calc_edges=True)
    a = me.color_attributes.new("coat", "FLOAT_COLOR", "POINT")
    a.data.foreach_set("color", np.concatenate([c, np.ones((len(c), 1))], 1).astype("f").ravel())
    if uv is not None:
        me.uv_layers.new(name="uv").data.foreach_set("uv", uv[t.ravel()].astype("f").ravel())
    me.polygons.foreach_set("use_smooth", np.ones(len(t), bool))
    nb = np.stack([n[:, 0], -n[:, 2], n[:, 1]], 1); nb /= np.maximum(np.linalg.norm(nb, axis=1, keepdims=True), 1e-9)
    me.normals_split_custom_set_from_vertices(nb.tolist())
    ob = bpy.data.objects.new(name, me); me.materials.append(mat)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def material(kind):
    m = bpy.data.materials.new(kind); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    col = nt.nodes.new("ShaderNodeVertexColor"); col.layer_name = "coat"
    b.inputs["Roughness"].default_value = {"gloss": .08, "gold": .28, "scarf": .8}.get(kind, .75)
    b.inputs["Metallic"].default_value = .75 if kind == "gold" else 0
    if kind == "fur":
        img = nt.nodes.new("ShaderNodeTexImage"); img.image = bpy.data.images.load(os.path.join(PETS, "Fur.png"), check_existing=True)
        img.image.colorspace_settings.name = "Non-Color"
        mul = nt.nodes.new("ShaderNodeMixRGB"); mul.blend_type = "MULTIPLY"; mul.inputs[0].default_value = 1
        nt.links.new(col.outputs[0], mul.inputs[1]); nt.links.new(img.outputs[0], mul.inputs[2])
        nt.links.new(mul.outputs[0], b.inputs["Base Color"]); nt.links.new(img.outputs[1], b.inputs["Alpha"])
        b.inputs["Specular IOR Level"].default_value = .15
        b.inputs["Roughness"].default_value = .9
    else:
        nt.links.new(col.outputs[0], b.inputs["Base Color"])
    return m


class Stage:
    def __init__(self, size=(480, 480), samples=24):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        sc = self.sc = bpy.context.scene
        sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = samples
        sc.cycles.use_denoising = True; sc.cycles.denoiser = "OPENIMAGEDENOISE"
        sc.cycles.transparent_max_bounces = 40; sc.cycles.max_bounces = 3
        sc.render.film_transparent = True
        sc.view_settings.view_transform = "Standard"
        sc.render.resolution_x, sc.render.resolution_y = size
        w = sc.world = bpy.data.worlds.new("w"); w.use_nodes = True
        w.node_tree.nodes["Background"].inputs[0].default_value = (.93, .96, 1, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .95
        for e, size_, at, tint in ((520, 4, (-4, -6, 7), (1, .95, .87)), (260, 3, (4, 4, 5), (.80, .90, 1)), (90, 5, (4, -6, 2), (1, .93, .9))):
            l = bpy.data.lights.new("l", "AREA"); l.energy, l.size, l.color, l.shape = e, size_, tint, "DISK"
            o = bpy.data.objects.new("l", l); o.location = at; sc.collection.objects.link(o)
            from mathutils import Vector
            o.rotation_euler = (Vector((0, 0, 1)) - o.location).to_track_quat("-Z", "Y").to_euler()
        cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"
        self.cam = bpy.data.objects.new("c", cam); sc.collection.objects.link(self.cam); sc.camera = self.cam
        self.mats = {k: material(k) for k in ("fur", "gloss", "matte", "scarf", "gold")}
        self.pets = {}; self.obs = []
        self.frame()

    def frame(self, target=(0, 1.32, 0), span=3.3, pitch=16):
        import math
        a = math.radians(pitch); d = 12
        self.cam.data.ortho_scale = span
        self.cam.location = (target[0], -target[2] - d * math.cos(a), target[1] + d * math.sin(a))
        self.cam.rotation_euler = (math.pi / 2 - a, 0, 0)

    def clear(self):
        for o in self.obs:
            me = o.data; bpy.data.objects.remove(o); bpy.data.meshes.remove(me)
        self.obs = []

    def pose(self, k, bones=None, hide=("crown", "knot"), scarf=None, offset=(0, 0, 0), yaw=0):
        import math
        head = self.pets.setdefault(k, None) or load(k); self.pets[k] = head
        if bones is None:
            M = matrices(head, None); j = [b["name"] for b in head["bones"]].index("jaw"); M[j][:3, :3] *= .02
            M[j][:3, 3] = np.array(head["bones"][j]["rest"]) * .98 - np.array([0, 0, .06])
        else: M = matrices(head, bones)
        c_, s_ = math.cos(yaw), math.sin(yaw)
        G = np.array([[c_, 0, s_, offset[0]], [0, 1, 0, offset[1]], [-s_, 0, c_, offset[2]], [0, 0, 0, 1]])
        M = G @ M
        tint = linear(np.array(scarf or SCARF[k]) / 255)
        for m in head["meshes"]:
            if m["name"] in hide: continue
            v = m["v"]; p = v["p"] / 8192; n = v["n"] / 127; c = v["c"] / 255; c = linear(c + (np.array([1, .55, .52]) - c) * (v["blush"] / 255 * .45)[:, None])
            if m["material"] == "scarf": c = c * tint
            if m["material"] != "fur":
                q, r = skin(M, v, p, n); self.obs.append(mesh(m["name"], q, r, m["t"], c, None, self.mats[m["material"]])); continue
            S = head["shells"]; L = v["fur"][:, None] / 1000; flow = v["flow"] / 127; uv = v["uv"] / 65535
            P, N, C, U, T = [], [], [], [], []
            for i in range(S):
                h = i / (S - 1)
                q, r = skin(M, v, p + (n * h * (1 - .25 * h) + flow * h * h * .75) * L, n)
                P.append(q); N.append(r); C.append(c * (.80 + .22 * h))
                U.append(np.stack([(i % 3 + uv[:, 0]) / 3, 1 - (i // 3 + uv[:, 1]) / 3], 1)); T.append(m["t"] + i * len(v))
            base, bn = skin(M, v, p, n)
            self.obs.append(mesh("skin", base - .004 * bn, bn, m["t"], c * .78, None, self.mats["matte"]))
            self.obs.append(mesh("fur", np.concatenate(P), np.concatenate(N), np.concatenate(T), np.concatenate(C), np.concatenate(U), self.mats["fur"]))

    def shoot(self, path):
        self.sc.render.filepath = os.path.abspath(path)
        self.sc.render.image_settings.file_format = "PNG"
        self.sc.render.image_settings.color_mode = "RGBA"
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":     # quick look: three pets from three sides
    out = sys.argv[1]
    st = Stage((1120, 640), 8)
    for k in ([int(a) for a in sys.argv[2:]] or [0, 1, 2]):
        st.clear()
        for i, yaw in enumerate((-.3, .9)): st.pose(k, offset=((i - .5) * 2.8, 0, 0), yaw=yaw)
        st.frame((0, 1.5, 0), 5.6)
        st.shoot(f"{out}{k}.png")
