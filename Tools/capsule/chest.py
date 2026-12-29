"""Render the lacquer chest of the family time capsule, from closed to open, with a clear background.

python chest.py OUT [frame ...]   (needs the bpy package; frame 0 is closed, 13 is open)
"""
import math, os, sys
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
FRAMES = 14
W, D, H, T = 2.2, 1.35, 0.92, 0.07      # width, depth, height of the body, wall
out = sys.argv[1]
wanted = [int(n) for n in sys.argv[2:]] or range(FRAMES)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def material(name, color, rough=.35, metal=0., coat=0., glow=0.):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Coat Weight"].default_value = coat
    b.inputs["Coat Roughness"].default_value = .06
    if glow:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = glow
    return m


lacquer = material("lacquer", (.40, .006, .009), .32, 0, .45)
dark = material("dark", (.13, .004, .006), .45, 0, .4)
gold = material("gold", (.95, .58, .17), .24, 1)
oldgold = material("oldgold", (.70, .36, .08), .38, 1)
paper = material("paper", (.93, .87, .74), .7)
red = material("red", (.68, .02, .02), .5)
silk = material("silk", (.80, .42, .09), .6)
glow = material("glow", (1, .62, .22), .5, 0, 0, 1)

lid = bpy.data.objects.new("lid", None); scene.collection.objects.link(lid)
HINGE = Vector((0, D / 2, H)); lid.location = HINGE


def put(ob, mat, parent=None, bevel=0., smooth=True):
    ob.data.materials.append(mat)
    if ob.name not in scene.collection.objects: scene.collection.objects.link(ob)
    if parent: ob.parent = parent; ob.location = ob.location - HINGE
    if bevel:
        b = ob.modifiers.new("b", "BEVEL"); b.width = bevel; b.segments = 4; b.limit_method = "ANGLE"
    if smooth and ob.type == "MESH":
        for p in ob.data.polygons: p.use_smooth = True
        if bevel:
            n = ob.modifiers.new("n", "WEIGHTED_NORMAL"); n.keep_sharp = True
    return ob


def solid(verts, faces, mat, parent=None, bevel=0., at=(0, 0, 0), smooth=True):
    me = bpy.data.meshes.new("m"); me.from_pydata(verts, [], faces); me.update()
    ob = bpy.data.objects.new("o", me); ob.location = at
    return put(ob, mat, parent, bevel, smooth)


def box(size, at, mat, parent=None, bevel=.012):
    x, y, z = (s / 2 for s in size)
    v = [(a * x, b * y, c * z) for c in (-1, 1) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    f = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return solid(v, f, mat, parent, bevel, at)


def ball(at, scale, mat, parent=None, turn=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, location=at, rotation=turn)
    ob = bpy.context.object; ob.scale = scale
    return put(ob, mat, parent)


def disc(at, r, depth, mat, parent=None, turn=(math.pi / 2, 0, 0), bevel=.015):
    bpy.ops.mesh.primitive_cylinder_add(vertices=96, radius=r, depth=depth, location=at, rotation=turn)
    return put(bpy.context.object, mat, parent, bevel)


def ring(at, r, thick, mat, parent=None, turn=(math.pi / 2, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_segments=96, minor_segments=20, major_radius=r, minor_radius=thick, location=at, rotation=turn)
    return put(bpy.context.object, mat, parent)


def wire(points, r, mat, parent=None, closed=False):
    c = bpy.data.curves.new("w", "CURVE"); c.dimensions = "3D"; c.bevel_depth = r; c.bevel_resolution = 6; c.use_fill_caps = True
    s = c.splines.new("NURBS"); s.points.add(len(points) - 1); s.use_endpoint_u = True; s.order_u = 4; s.resolution_u = 10; s.use_cyclic_u = closed
    for p, q in zip(s.points, points): p.co = (*q, 1)
    return put(bpy.data.objects.new("w", c), mat, parent, smooth=False)


def blossom(at, size, frame=None, parent=None, spin=0., mat=gold):
    """Five petals lying on a plane. frame gives the two axes of that plane."""
    u, v = frame or (Vector((1, 0, 0)), Vector((0, 0, 1)))
    n = u.cross(v)
    from mathutils import Matrix
    for i in range(5):
        a = spin + i * math.tau / 5 + math.pi / 2
        way = u * math.cos(a) + v * math.sin(a)
        side = n.cross(way)
        m = Matrix((way, side, n)).transposed()
        ob = ball((0, 0, 0), (size * .30, size * .27, size * .085), mat)
        ob.matrix_world = Matrix.Translation(Vector(at) + way * size * .36) @ m.to_4x4() @ Matrix.Diagonal((size * .30, size * .27, size * .085, 1))
        if parent: ob.location -= HINGE; ob.parent = parent
    ball(Vector(at) + n * size * -.02, (size * .12,) * 3, oldgold if mat is gold else gold, parent)


# Body: four walls and a floor, lined with silk
F = -D / 2
box((W, T, H), (0, F + T / 2, H / 2), lacquer, bevel=.03)
box((W, T, H), (0, -F - T / 2, H / 2), lacquer, bevel=.03)
for s in (-1, 1): box((T, D - .04, H), (s * (W / 2 - T / 2), 0, H / 2), lacquer, bevel=.03)
box((W - T, D - T, .06), (0, 0, .05), dark)
box((W - 2 * T, .012, H - .1), (0, -F - T - .006, H / 2 + .03), silk, bevel=0)
for s in (-1, 1): box((.012, D - 2 * T, H - .1), (s * (W / 2 - T - .006), 0, H / 2 + .03), silk, bevel=0)

# Gold rims, plinth and feet
def rim(z, h, out_, mat=gold, parent=None):
    for y in (F - out_ / 2 + .004, -F + out_ / 2 - .004): box((W + 2 * out_, out_, h), (0, y, z), mat, parent, .008)
    for s in (-1, 1): box((out_, D + .01, h), (s * (W / 2 + out_ / 2 - .004), 0, z), mat, parent, .008)
rim(H - .035, .05, .022)
rim(.05, .10, .035, dark); rim(.112, .022, .028)
for a in (-1, 1):
    for b in (-1, 1):
        ball((a * (W / 2 - .13), b * (D / 2 - .13), -.045), (.115, .115, .085), gold)

# Corner plates with a scalloped inner edge
for a in (-1, 1):
    for z, up in ((.125, 1), (H - .062, -1)):
        r = .24
        pts = [(0, 0), (r, 0)] + [(r * (1 - .52 * math.sin(t * math.pi / 2)) * 1.0, r * (.52 * (1 - math.cos(t * math.pi / 2)) + .0) + r * .48 * t) for t in (0.2, .4, .6, .8)] + [(0, r)]
        v = [(-a * x, 0, up * y) for x, y in pts] + [(-a * x, -.018, up * y) for x, y in pts]
        k = len(pts); f = [tuple(range(k)), tuple(range(2 * k - 1, k - 1, -1))] + [(i, (i + 1) % k, (i + 1) % k + k, i + k) for i in range(k)]
        ob = solid(v, f, gold, None, .006, (a * (W / 2 + .004), F, z), smooth=False)
        import bmesh
        bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(ob.data); bm.free()
        ball((a * (W / 2 - .06), F - .018, z + up * .06), (.022, .012, .022), oldgold)

# Branches of apricot blossom inlaid on the front
y0 = F - .006
for s in (-1, 1):
    wire([(s * x, y0, z) for x, z in ((.98, .20), (.80, .27), (.66, .38), (.48, .42), (.36, .55))], .011, gold)
    wire([(s * x, y0, z) for x, z in ((.76, .30), (.80, .46), (.72, .60), (.76, .72))], .008, gold)
    wire([(s * x, y0, z) for x, z in ((.60, .40), (.56, .52), (.60, .64))], .007, gold)
    wire([(s * x, y0, z) for x, z in ((.62, .39), (.50, .32), (.42, .24))], .007, gold)
    for x, z, k, r in ((.80, .29, .19, .2), (.735, .60, .17, .8), (.53, .43, .20, .5), (.60, .66, .12, .1), (.42, .235, .13, .9), (.92, .47, .10, .4), (.38, .57, .09, .3)):
        blossom((s * x, y0 - .004, z), k, spin=r * s)
    for x, z in ((.77, .75), (.47, .60), (.33, .30), (.93, .20), (.66, .24), (.88, .62)): ball((s * x, y0, z), (.017, .010, .024), gold)

# Lid: a shallow barrel with gold straps
RISE, LIP = .34, .13
def arch(grow, n=28):
    pts = []
    for i in range(n + 1):
        a = math.pi * i / n
        # A flattened arc, softer than a half circle
        y = -math.cos(a); z = math.sin(a) ** .82
        pts.append((y * (D / 2 + grow), H + LIP + z * (RISE + grow)))
    return [(-(D / 2 + grow), H + .004)] + pts + [((D / 2 + grow), H + .004)]
def barrel(x0, x1, grow, thick, mat, bevel=.0):
    a, b = arch(grow), arch(grow - thick)
    loop = a + b[::-1]; k = len(loop)
    v = [(x0, y, z) for y, z in loop] + [(x1, y, z) for y, z in loop]
    n = len(a); f = []
    for i in range(k): f.append((i, (i + 1) % k, (i + 1) % k + k, i + k))
    for i in range(n - 1): f.append((i, k - 1 - i, k - 2 - i, i + 1)); f.append((i + k, i + 1 + k, 2 * k - 2 - i, 2 * k - 1 - i))
    ob = solid(v, f, mat, lid, bevel)
    bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(ob.data); bm.free()
    m = ob.modifiers.new("e", "EDGE_SPLIT"); m.split_angle = math.radians(40)
    return ob
barrel(-W / 2 + .02, W / 2 - .02, 0, T, lacquer)
for s in (-1, 1):                                    # end walls of the lid
    a = arch(-.01); k = len(a); x = s * (W / 2 - T / 2 - .01)
    v = [(x - T / 2, y, z) for y, z in a] + [(x + T / 2, y, z) for y, z in a]
    f = [tuple(range(k)), tuple(range(2 * k - 1, k - 1, -1))] + [(i, (i + 1) % k, (i + 1) % k + k, i + k) for i in range(k)]
    ob = solid(v, f, lacquer, lid)
    bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(ob.data); bm.free()
    ob.modifiers.new("e", "EDGE_SPLIT").split_angle = math.radians(40)
barrel(-W / 2 + T, W / 2 - T, -T - .002, .01, silk)
for x, w in ((-W / 2 + .05, .075), (W / 2 - .05, .075), (-.62, .10), (.62, .10)):
    barrel(x - w / 2, x + w / 2, .016, .03, gold, .006)
    for i in (4, 8, 12, 16, 20, 24):
        y, z = arch(.018)[i + 1]
        ball((x, y, z), (.020, .020, .020), oldgold, lid)
rim(H + .034, .05, .022, gold, lid)

# Blossoms on the lid follow its curve
def on_lid(t, x):
    a = arch(.004); i = 1 + t * 28; j = int(i); p, q = Vector((x, *a[j])), Vector((x, *a[j + 1]))
    way = (q - p).normalized(); return p.lerp(q, i - j), (Vector((1, 0, 0)), way)
for x, t, k, r in ((-.30, .33, .24, .3), (0, .40, .30, 0), (.30, .33, .24, .9), (-.17, .24, .13, .6), (.17, .24, .13, .2), (-.86, .33, .17, .3), (.86, .33, .17, .7), (-.42, .46, .11, .1), (.42, .46, .11, .5)):
    p, fr = on_lid(t, x); blossom(p, k, fr, lid, r)
for s in (-1, 1): wire([on_lid(t, s * x)[0] for x, t in ((.05, .38), (.14, .30), (.24, .35), (.34, .38), (.45, .47))], .008, gold, lid)

# Round clasp: the plate sits on the body, the hasp comes down from the lid
disc((0, F - .014, .60), .215, .03, oldgold); disc((0, F - .026, .60), .185, .03, gold)
ring((0, F - .03, .60), .20, .014, gold)
box((.15, .03, .36), (0, F - .052, H - .10), oldgold, lid, .012)
disc((0, F - .066, .66), .115, .035, gold, lid); blossom((0, F - .088, .66), .17, None, lid, 0, oldgold)
ring((0, F - .06, .485), .062, .013, gold, lid)

# What waits inside: photographs and red envelopes that rise as the lid lifts
inside = []
def sheet(size, at, lean, spin, art=None, mat=paper):
    ob = box((size[0], .012, size[1]), at, mat, None, .004); ob.rotation_euler = (lean, spin, 0)
    parts = [ob]
    if art:
        me = bpy.data.meshes.new("p"); x, z = size[0] / 2 - .035, size[1] / 2 - .035
        me.from_pydata([(-x, -.0075, -z + .06), (x, -.0075, -z + .06), (x, -.0075, z), (-x, -.0075, z)], [], [(0, 1, 2, 3)])
        uv = me.uv_layers.new()
        for l, c in zip(uv.data, ((0, 0), (1, 0), (1, 1), (0, 1))): l.uv = c
        m = bpy.data.materials.new("photo"); m.use_nodes = True; nt = m.node_tree
        im = bpy.data.images.load(art); t = nt.nodes.new("ShaderNodeTexImage"); t.image = im
        # Crop the landscape to the shape of the print
        w, h = im.size; k = (2 * x) / (2 * z - .06) * h / w
        mp = nt.nodes.new("ShaderNodeMapping"); tc = nt.nodes.new("ShaderNodeTexCoord")
        mp.inputs["Scale"].default_value = (min(1, k), min(1, 1 / k), 1); mp.inputs["Location"].default_value = ((1 - min(1, k)) / 2, (1 - min(1, 1 / k)) / 2, 0)
        nt.links.new(tc.outputs["UV"], mp.inputs[0]); nt.links.new(mp.outputs[0], t.inputs[0])
        b = nt.nodes["Principled BSDF"]; nt.links.new(t.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = .35
        p = bpy.data.objects.new("p", me); scene.collection.objects.link(p); me.materials.append(m); p.parent = ob
    else:
        c = disc((0, -.010, 0), .085, .012, gold); c.parent = ob
        for i in range(4):
            q = box((.018, .008, .018), (math.cos(i * math.pi / 2) * .055, -.018, math.sin(i * math.pi / 2) * .055), red, None, .002); q.parent = ob
    inside.append((ob, at[2])); return ob
def art(folder, name):
    d = os.path.join(ROOT, folder, name + ".imageset")
    return os.path.abspath(os.path.join(d, next(f for f in sorted(os.listdir(d)) if f.lower().endswith((".jpg", ".png", ".jpeg", ".heic")))))
sheet((.62, .56), (-.55, .33, .52), -.14, -.13, art("Shared/Art.xcassets", "HoiAn"))
sheet((.60, .60), (.52, .36, .56), -.12, .11, art("Shared/Art.xcassets", "Rice"))
sheet((.36, .56), (-.02, .27, .55), -.16, .03, None, red)
sheet((.56, .48), (.18, .08, .42), -.20, -.06, art("Shared/Art.xcassets", "TrangAn"))
sheet((.32, .50), (-.36, .05, .42), -.20, -.16, None, red)
sheet((.32, .50), (.72, .10, .40), -.18, .15, None, red)
sheet((.44, .34), (-.70, -.12, .36), -.26, .07, None, paper)

# Light
def lamp(at, size, power, color, to=(0, 0, .5)):
    l = bpy.data.lights.new("l", "AREA"); l.size = size; l.energy = power; l.color = color
    o = bpy.data.objects.new("l", l); scene.collection.objects.link(o); o.location = at
    o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
lamp((-3.4, -3.6, 4.4), 2.2, 170, (1, .90, .78)); lamp((3.8, -2.4, 2.6), 1.6, 60, (1, .72, .52)); lamp((.6, 3.4, 3.6), 2.0, 70, (1, .80, .66)); lamp((-1.6, -5.2, .3), 1.4, 16, (1, .8, .62))
world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True
env = world.node_tree.nodes.new("ShaderNodeTexEnvironment"); env.image = bpy.data.images.load(os.path.abspath(os.path.join(ROOT, "App/Pets/Studio.hdr")))
world.node_tree.links.new(env.outputs[0], world.node_tree.nodes["Background"].inputs[0]); world.node_tree.nodes["Background"].inputs[1].default_value = .07
fire = bpy.data.lights.new("fire", "POINT"); fire.color = (1, .60, .22); fire.shadow_soft_size = .22
fo = bpy.data.objects.new("fire", fire); scene.collection.objects.link(fo); fo.location = (0, -.12, .42)

bpy.ops.mesh.primitive_plane_add(size=14, location=(0, 0, -.13)); bpy.context.object.is_shadow_catcher = True
cam = bpy.data.cameras.new("c"); cam.lens = 72
co = bpy.data.objects.new("c", cam); scene.collection.objects.link(co); co.location = (1.55, -7.1, 3.15)
co.rotation_euler = (Vector((0, .1, .92)) - co.location).to_track_quat("-Z", "Y").to_euler(); scene.camera = co

scene.render.engine = "CYCLES"; scene.cycles.samples = int(os.environ.get("SAMPLES", 56)); scene.cycles.use_denoising = True; scene.cycles.device = "CPU"
side = int(os.environ.get("SIDE", 800)); scene.render.resolution_x = scene.render.resolution_y = side
scene.render.film_transparent = True; scene.render.image_settings.file_format = "PNG"; scene.render.image_settings.color_mode = "RGBA"
scene.view_settings.view_transform = "Standard"; scene.view_settings.exposure = 0
for i in wanted:
    t = i / (FRAMES - 1)
    # The hasp lets go first, then the lid swings and settles
    swing = 1 - (1 - t) ** 2.2
    lid.rotation_euler = (-math.radians(112) * swing, 0, 0)
    fire.energy = 55 * min(1, t * 2.2)
    for n, (ob, z) in enumerate(inside):
        late = max(0, min(1, (t - .25 - .03 * n) / .55)); ob.location.z = z - .10 + (.62 if n < 3 else .40) * (late * late * (3 - 2 * late))
    scene.render.filepath = os.path.join(out, f"{i:02d}.png")
    bpy.ops.render.render(write_still=True)
