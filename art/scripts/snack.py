"""Shared sculpting helpers for the snack fighters. Z up, characters face -Y (becomes +Z in glTF)."""
import math

import bpy
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in c) + (1.0,)


def material(name, color, rough=.5, coat=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = lin(color)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Coat Weight"].default_value = coat
    return m


def mesh_obj(name, verts, faces, mat=None, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    if mat:
        me.materials.append(mat)
    if smooth:
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    return ob


def only(ob, *others):
    bpy.ops.object.select_all(action="DESELECT")
    for o in (*others, ob):
        o.select_set(True)
    bpy.context.view_layer.objects.active = ob


def bake_mods(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), depsgraph=dg)
    ob.modifiers.clear()
    ob.data = me
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    return ob


def join(name, obs):
    only(obs[0], *obs[1:])
    if len(obs) > 1:
        bpy.ops.object.join()
    obs[0].name = obs[0].data.name = name
    return obs[0]


def ico(sub, name="ico"):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=1)
    ob = bpy.context.active_object
    ob.name = name
    ob.data.polygons.foreach_set("use_smooth", [True] * len(ob.data.polygons))
    return ob


def fuse(name, blobs, mat, voxel=.012, smooth=6, decimate=None, cut_z=None):
    """blobs: (centre, radii, rotation xyz) ellipsoids melted into one smooth skin."""
    obs = []
    for c, r, rot in blobs:
        o = ico(4)
        t = Matrix.Translation(c) @ Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X") @ Matrix.Diagonal((*r, 1))
        o.data.transform(t)
        obs.append(o)
    ob = join(name, obs)
    if cut_z is not None:
        for v in ob.data.vertices:
            v.co.z = max(v.co.z, cut_z)
    m = ob.modifiers.new("r", "REMESH")
    m.mode, m.voxel_size = "VOXEL", voxel
    m = ob.modifiers.new("s", "SMOOTH")
    m.factor, m.iterations = .5, smooth
    if decimate:
        ob.modifiers.new("d", "DECIMATE").ratio = decimate
    bake_mods(ob)
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    return ob


def tube(name, pts, radii, mat, seg=14, flat=1.0, caps=True):
    """Round tube through points."""
    pts = [Vector(p) for p in pts]
    vs, fs = [], []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        x = d.cross(Vector((0, 1, 0)) if abs(d.y) < .9 else Vector((1, 0, 0))).normalized()
        y = d.cross(x)
        for k in range(seg):
            a = math.tau * k / seg
            vs.append(p + (x * math.cos(a) + y * math.sin(a) * flat) * radii[i])
    for i in range(len(pts) - 1):
        for k in range(seg):
            a, b = i * seg + k, i * seg + (k + 1) % seg
            fs.append((a, a + seg, b + seg, b))
    if caps:
        fs += [tuple(range(seg)), tuple(range(len(vs) - 1, len(vs) - seg - 1, -1))]
    return mesh_obj(name, vs, fs, mat)


def ribbon(name, pts, widths, up, mat, thick=.022):
    """Cloth strip; `up` is the width direction per point."""
    vs, fs = [], []
    for p, w, u in zip(pts, widths, up):
        u = Vector(u).normalized()
        for s in (-1, -.5, 0, .5, 1):
            vs.append(Vector(p) + u * w * s * .5)
    for i in range(len(pts) - 1):
        for k in range(4):
            a = i * 5 + k
            fs.append((a, a + 1, a + 6, a + 5))
    ob = mesh_obj(name, vs, fs, mat)
    m = ob.modifiers.new("t", "SOLIDIFY")
    m.thickness, m.offset = thick, 0
    m = ob.modifiers.new("b", "BEVEL")
    m.width, m.segments = thick * .35, 2
    m = ob.modifiers.new("s", "SUBSURF")
    m.levels = 1
    return bake_mods(ob)


def mirror_x(ob, name):
    o = ob.copy()
    o.data = ob.data.copy()
    o.name = o.data.name = name
    bpy.context.scene.collection.objects.link(o)
    o.data.transform(Matrix.Diagonal((-1, 1, 1, 1)))
    o.data.flip_normals()
    return o


# ------------------------------------------------------------ fried batter

def crust_height(p, seed=0.0, fine=False):
    """Knobbly batter: rounded cells at two sizes, optional crumbs. Returns metres, about -0.03..0.05."""
    q = p + Vector((seed, seed * 1.7, -seed))
    warp = noise.noise_vector(q * 5) * .05
    d = noise.voronoi((q + warp) * 6.0)[0]
    big = max(0.0, 1 - (d[0] / .75) ** 2)
    d2 = noise.voronoi((q + warp) * 13.0 + Vector((9, 2, 4)))[0]
    mid = max(0.0, 1 - (d2[0] / .75) ** 2)
    h = big * .031 + mid * .012 - .019 + noise.noise(q * 2.2) * .02
    if fine:
        d3 = noise.voronoi(q * 34.0)[0]
        h += max(0.0, 1 - (d3[0] / .7) ** 2) * .0055 + noise.fractal(q * 60, 1.0, 2.0, 3) * .0016
    return h


def crust_color(h, p, dark="#c4660f", base="#e89428", light="#f9b850"):
    t = max(0.0, min(1.0, (h + .022) / .058)) + noise.noise(p * 7) * .12 + noise.noise(p * 40) * .06
    a, b, c = lin(dark), lin(base), lin(light)
    t = max(0.0, min(1.0, t))
    u, v, k = (a, b, t / .45) if t < .45 else (b, c, (t - .45) / .55)
    return tuple(u[i] + (v[i] - u[i]) * k for i in range(3)) + (1.0,)


def bake_crust(low, high, name, size=2048, rough=.62):
    """Transfers the high mesh's vertex colour and relief onto the low mesh's textures."""
    only(low)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=.008)
    bpy.ops.object.mode_set(mode="OBJECT")
    hm = bpy.data.materials.new("hi")
    hm.use_nodes = True
    nt = hm.node_tree
    nt.nodes.clear()
    at, em, out = (nt.nodes.new(t) for t in ("ShaderNodeVertexColor", "ShaderNodeEmission", "ShaderNodeOutputMaterial"))
    at.layer_name = "col"
    nt.links.new(at.outputs[0], em.inputs[0])
    nt.links.new(em.outputs[0], out.inputs[0])
    high.data.materials.clear()
    high.data.materials.append(hm)
    m = material(name, "#dd8420", rough)
    low.data.materials.clear()
    low.data.materials.append(m)
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    img = {}
    for k in ("color", "normal"):
        im = bpy.data.images.new(f"{name}_{k}", size, size)
        if k == "normal":
            im.colorspace_settings.name = "Non-Color"
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = im
        img[k] = n
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 1
    only(low, high)
    for k, t in (("color", "EMIT"), ("normal", "NORMAL")):
        nt.nodes.active = img[k]
        bpy.ops.object.bake(type=t, use_selected_to_active=True, cage_extrusion=.03, max_ray_distance=.08, margin=12)
        img[k].image.pack()
    nt.links.new(img["color"].outputs[0], bsdf.inputs["Base Color"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(img["normal"].outputs[0], nm.inputs["Color"])
    nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])
    bpy.data.objects.remove(high)


# ------------------------------------------------------------ face decals

class Face:
    """Raised dark features laid on the body's front. One mesh; each expression is a morph target."""

    def __init__(self, body, hide):
        dg = bpy.context.evaluated_depsgraph_get()
        self.tree = BVHTree.FromObject(body, dg)
        self.hide = Vector(hide)
        self.v, self.f, self.mat, self.tag = [], [], [], []

    def y(self, x, z):
        ys = []
        for dx, dz in ((0, 0), (.03, 0), (-.03, 0), (0, .03), (0, -.03)):
            hit = self.tree.ray_cast(Vector((x + dx, -3, z + dz)), Vector((0, 1, 0)))[0]
            if hit:
                ys.append(hit.y)
        return min(ys) * .5 + sum(ys) / len(ys) * .5 if ys else 0

    def grid(self, fn, nu, nv, tag, mat, closed, lift):
        o = len(self.v)
        for i in range(nu):
            for k in range(nv):
                x, z, h = fn(i, k)
                self.v.append(Vector((x, self.y(x, z) + .012 - h * lift, z)))
                self.tag.append(tag)
        for i in range(nu - 1):
            for k in range(nv if closed else nv - 1):
                a, b = o + i * nv + k, o + i * nv + (k + 1) % nv
                self.f.append((a, a + nv, b + nv, b) if closed else (a, b, b + nv, a + nv))
                self.mat.append(mat)

    def oval(self, tag, c, r, rot=0.0, mat=0, lift=.03):
        def fn(i, k):
            q, a = max(i / 7, .001), -math.tau * k / 28
            x, z = r[0] * q * math.cos(a), r[1] * q * math.sin(a)
            return c[0] + x * math.cos(rot) - z * math.sin(rot), c[1] + x * math.sin(rot) + z * math.cos(rot), math.sqrt(1 - q * q)
        self.grid(fn, 8, 28, tag, mat, True, lift)

    def stroke(self, tag, pts, w, mat=0, taper=(1, 1), lift=.032):
        n = 22
        pts = [Vector(p) for p in pts]
        ls = [(b - a).length for a, b in zip(pts, pts[1:])]

        def at(t):
            d = t * sum(ls)
            for a, b, l in zip(pts, pts[1:], ls):
                if d <= l + 1e-6:
                    return a.lerp(b, min(1, d / l)), (b - a).normalized()
                d -= l
            return pts[-1], (pts[-1] - pts[-2]).normalized()

        def fn(i, k):
            t = i / (n - 1)
            p, d = at(t)
            end = min(1, math.sqrt(max(0.0, 1 - (1 - min(t, 1 - t) / .1) ** 2)) if min(t, 1 - t) < .1 else 1)
            s = -1 + 2 * k / 6
            q = p + Vector((-d.y, d.x)) * s * w * .5 * max(end, .02) * (taper[0] + (taper[1] - taper[0]) * t)
            return q.x, q.y, math.sqrt(max(0, 1 - s * s)) * end
        self.grid(fn, n, 7, tag, mat, False, lift)

    def build(self, mats, expressions):
        """expressions: name -> set of tags shown. The first one is the resting face."""
        names = list(expressions)
        pos = lambda e: [v if t in expressions[e] else self.hide for v, t in zip(self.v, self.tag)]
        ob = mesh_obj("Face", self.v, self.f)
        for m in mats:
            ob.data.materials.append(m)
        ob.data.polygons.foreach_set("material_index", self.mat)
        ob.shape_key_add(name="Basis")
        for p, c in zip(ob.data.shape_keys.key_blocks[0].data, pos(names[0])):
            p.co = c
        for v, c in zip(ob.data.vertices, pos(names[0])):
            v.co = c
        for e in names[1:]:
            k = ob.shape_key_add(name=e, from_mix=False)
            k.value = 0.0  # new keys default to fully on
            for p, c in zip(k.data, pos(e)):
                p.co = c
        return ob


# ------------------------------------------------------------ rig

def rigid(ob, bone):
    ob.vertex_groups.clear()
    ob.vertex_groups.new(name=bone).add(range(len(ob.data.vertices)), 1.0, "REPLACE")
    return ob


def limb_weights(ob, a, b, c, bones, blend=.05):
    """Splits a limb a-b-c between two bones with a soft joint at b."""
    a, b, c = Vector(a), Vector(b), Vector(c)
    ob.vertex_groups.clear()
    g = [ob.vertex_groups.new(name=n) for n in bones]
    axis = (c - a).normalized()
    for v in ob.data.vertices:
        w = max(0, min(1, .5 + (v.co - b).dot(axis) / (2 * blend)))
        g[0].add([v.index], 1 - w, "REPLACE")
        g[1].add([v.index], w, "REPLACE")


def armature(bones):
    """bones: name -> (head, tail, parent)."""
    arm = bpy.data.objects.new("Rig", bpy.data.armatures.new("Rig"))
    bpy.context.scene.collection.objects.link(arm)
    only(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    for n, (h, t, p) in bones.items():
        b = arm.data.edit_bones.new(n)
        b.head, b.tail = h, t
        if p:
            b.parent = arm.data.edit_bones[p]
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def finish(arm, obs, path):
    for o in obs:
        o.parent = arm
        o.modifiers.new("Rig", "ARMATURE").object = arm
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True, export_apply=False,
                              export_morph=True, export_skins=True, export_image_format="JPEG", export_image_quality=92)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in obs)
    print("EXPORTED", path, "tris", tris, "bones", len(arm.data.bones), "meshes", [o.name for o in obs])
