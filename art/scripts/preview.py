"""blender -b -P preview.py -- <model.glb> <out prefix>   Renders the exported file itself: turnaround, pose, faces."""
import math
import sys

import bpy
from mathutils import Euler, Vector

src, out, only = sys.argv[sys.argv.index("--") + 1:][:3]  # only: turnaround | pose | faces
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene


def load(x, turn, y=0.0):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=src)
    new = [o for o in bpy.data.objects if o not in before]
    arm = next(o for o in new if o.type == "ARMATURE")
    e = bpy.data.objects.new("pivot", None)
    sc.collection.objects.link(e)
    for o in new:
        if o.parent is None:
            o.parent = e
    e.location, e.rotation_euler = (x, y, 0), (0, 0, turn)
    return arm, new


def bend(arm, name, x=0, y=0, z=0):
    """Rotates a bone about the character's own axes (degrees)."""
    b = arm.pose.bones.get(name)
    if b is None:
        return  # not every snack has a headband
    r = b.bone.matrix_local.to_3x3()
    q = Euler([math.radians(v) for v in (x, y, z)]).to_matrix()
    b.rotation_mode = "QUATERNION"
    b.rotation_quaternion = (r.inverted() @ q @ r).to_quaternion()


faces = []
for i, t in enumerate((0, -90, 180) if only == "turnaround" else ()):
    load(i * 2.3, math.radians(t))
if only == "pose":
    arm, new = load(20, math.radians(28))
    bend(arm, "body", 8, 6, 0)
    bend(arm, "arm_L", 0, -35, -75)
    bend(arm, "forearm_L", 0, -20, -20)
    bend(arm, "arm_R", 0, 8, 45)
    bend(arm, "forearm_R", -48, 0, 10)
    bend(arm, "leg_L", 0, -24, 0)
    bend(arm, "foot_L", 0, 24, 15)
    bend(arm, "leg_R", 0, 24, 0)
    bend(arm, "foot_R", 0, -24, -10)
    bend(arm, "tail1_b", 0, 25, 0)
    bend(arm, "wing", 0, -14, 0)
for i, n in enumerate(("angry", "shout", "pain", "surprised", "happy", "dizzy") if only == "faces" else ()):
    a, new = load(40 + i * 2.1, 0)
    f = next(o for o in new if o.type == "MESH" and o.data.shape_keys)
    for k in f.data.shape_keys.key_blocks[1:]:
        assert k.value == 0, "expressions must load switched off"
        k.value = 1.0 if k.name == n else 0.0
    if i == 0:
        print("MORPHS", [k.name for k in f.data.shape_keys.key_blocks], "BONES", len(a.data.bones))
for o in list(bpy.data.objects):
    if o.name.startswith("Icosphere"):
        o.hide_render = True  # importer's bone gizmo

m = bpy.data.materials.new("floor")
m.use_nodes = True
m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.035, .03, .038, 1)
m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = .8
bpy.ops.mesh.primitive_plane_add(size=300)
bpy.context.object.data.materials.append(m)
w = bpy.data.worlds.new("w")
sc.world = w
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (.5, .47, .5, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = .55
for rot, e, c in (((52, 0, -38), 3.2, (1, .95, .88)), ((60, 0, 150), 2.2, (1, .8, .7))):
    l = bpy.data.lights.new("sun", "SUN")
    l.energy, l.color, l.angle = e, c, .15
    o = bpy.data.objects.new("sun", l)
    o.rotation_euler = [math.radians(v) for v in rot]
    sc.collection.objects.link(o)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
sc.camera = cam
sc.render.engine = "BLENDER_EEVEE"
sc.eevee.taa_render_samples = 48
sc.view_settings.view_transform = "Standard"
sc.render.image_settings.file_format = "PNG"


def shot(tag, x, z, dist, lens, size, high=.35):
    cam.data.lens = lens
    cam.location = (x, -dist, z + high)
    cam.rotation_euler = (Vector((x, 0, z)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.resolution_x, sc.render.resolution_y = size
    sc.render.filepath = f"{out}_{tag}.png"
    bpy.ops.render.render(write_still=True)


if only == "turnaround":
    shot("turnaround", 2.3, .93, 12, 58, (1500, 520))
if only == "pose":
    shot("pose", 20, .92, 7, 88, (1000, 900), .5)
if only == "faces":
    shot("faces", 45.25, 1.0, 14, 40, (1800, 380), .2)
print("RENDERED")
