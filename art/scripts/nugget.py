"""blender -b -P nugget.py -- <out.glb>   Nugget, sculpted after img/model/nugget.png"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from snack import *

OUT = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
reset()
RED = material("GloveRed", "#c9151f", .32, .25)
CLOTH = material("Cloth", "#c21a22", .7)
SHOE = material("ShoeRed", "#bd1c25", .5)
WHITE = material("Rubber", "#f1e7e0", .5)
DARK = material("Leg", "#3b2826", .65)
INK = material("Ink", "#2a120a", .45)
TONGUE = material("Tongue", "#d8453a", .5)

CZ, H = 1.03, .73


def body_point(d, fine):
    """Unit direction to batter surface: rounded slab, wide foot, narrow domed top."""
    n = (abs(d.x) ** 3.3 + abs(d.y) ** 2.6 + abs(d.z) ** 3.0) ** (1 / 3.0)
    q = d / n
    t = max(0, min(1, (q.z + 1) / 2))
    w = .60 - .21 * t ** 1.15
    dep = .42 - .12 * t
    p = Vector((q.x * w, q.y * dep, q.z * H))
    p.x += .035 * t * t                       # leaning crown, not a perfect egg
    p.z -= .05 * abs(q.x) ** 2 * (1 - t)      # corners sag a little lower than the middle
    p *= 1 + noise.noise(d * 1.4 + Vector((3, 1, 7))) * .05
    h = crust_height(p, 2.0, fine)
    # calmer batter behind the face so the features sit cleanly
    face = math.exp(-((p.x / .36) ** 4 + ((p.z - .08) / .30) ** 4)) if p.y < 0 else 0
    return p + d * h * (1 - .75 * face) + Vector((0, 0, CZ)), h


SHO, ELB, WRI = Vector((.40, 0, .98)), Vector((.64, -.01, .84)), Vector((.78, -.05, .68))


def arm_point(d, fine):
    axis = (WRI - SHO)
    t = (d.z + 1) / 2
    c = SHO + axis * t + Vector((.02, 0, .05)) * math.sin(math.pi * t)
    z = axis.normalized()
    x = z.cross(Vector((0, 1, 0))).normalized()
    y = z.cross(x)
    r = .125 * (1 - t * .15) * math.sqrt(max(0, 1 - d.z ** 4))
    s = math.hypot(d.x, d.y) or 1
    n = (x * d.x + y * d.y) / s
    p = c + n * r
    h = crust_height(p, 5.0, fine) * .7
    return p + n * h, h


def crust(sub, sub_arm, fine):
    parts = []
    for fn, s, flip in ((body_point, sub, 1), (arm_point, sub_arm, 1), (arm_point, sub_arm, -1)):
        o = ico(s)
        cols = []
        for v in o.data.vertices:
            p, h = fn(v.co.normalized(), fine)
            cols += crust_color(h, p)
            v.co = Vector((p.x * flip, p.y, p.z))
        if flip < 0:
            o.data.flip_normals()
        if fine:
            o.data.color_attributes.new("col", "FLOAT_COLOR", "POINT").data.foreach_set("color", cols)
        elif fn is body_point:
            rigid(o, "body")
        else:
            m = Vector((flip, 1, 1))
            sd = "L" if flip > 0 else "R"
            limb_weights(o, SHO * m, ELB * m, WRI * m, (f"arm_{sd}", f"forearm_{sd}"), .07)
        parts.append(o)
    return join("Hi" if fine else "Body", parts)


low = crust(6, 4, False)
bake_crust(low, crust(8, 6, True), "Crust")
parts = [low]
tree = BVHTree.FromObject(low, bpy.context.evaluated_depsgraph_get())

# ---- headband: follows the body's outline at a slight tilt
N = 72
rad = []
for i in range(N):
    a = math.tau * i / N
    d = Vector((math.cos(a), math.sin(a), 0))
    best = 0
    for dz in (-.07, 0, .07):
        z = 1.42 + dz + .035 * d.x
        hit = tree.ray_cast(Vector((.03, 0, z)) + d * 2, -d)[0]
        best = max(best, (hit - Vector((.03, 0, z))).length)
    rad.append(best)
for _ in range(5):
    rad = [(rad[i - 1] + rad[i] * 2 + rad[(i + 1) % N]) / 4 for i in range(N)]
prof = [(-.004, -.088), (.018, -.092), (.030, -.078), (.034, 0), (.030, .078), (.018, .092), (-.004, .088), (-.03, 0)]
vs, fs = [], []
for i in range(N):
    a = math.tau * i / N
    for o, z in prof:
        r = rad[i] + o - z * .16
        vs.append((.03 + math.cos(a) * r, math.sin(a) * r, 1.42 + z + .035 * math.cos(a)))
for i in range(N):
    for k in range(8):
        a, b = i * 8 + k, i * 8 + (k + 1) % 8
        c, d = ((i + 1) % N) * 8 + k, ((i + 1) % N) * 8 + (k + 1) % 8
        fs.append((a, c, d, b))
band = mesh_obj("band", vs, fs, CLOTH)
band.modifiers.new("s", "SUBSURF").levels = 1
bake_mods(band)
K = Vector((-.44, .17, 1.40))  # knot, on the fighter's right and a little behind
knot = fuse("knot", [(K, (.055, .06, .075), (0, .2, 0)), (K + Vector((-.03, .01, -.01)), (.045, .05, .055), (0, 0, 0))], CLOTH, .012, 4, .5)
rigid(band, "body")
rigid(knot, "body")
parts += [band, knot]
for i, (e, drop) in enumerate(((Vector((-.36, .10, .06)), .05), (Vector((-.33, .12, -.30)), .06))):
    pts, wid, up = [], [], []
    for j in range(9):
        t = j / 8
        p = K + e * t + Vector((0, .05 * math.sin(t * 5 + i), drop * math.sin(t * math.pi) + .02 * math.sin(t * 6)))
        pts.append(p)
        wid.append(.06 + .13 * t ** .8)
        u = Vector((0, 0, 1)) if i == 0 else Vector((-.75, 0, .75))
        up.append(u + Vector((0, .35 * math.sin(t * 4 + i), 0)))
    r = ribbon(f"tail{i}", pts, wid, up, CLOTH)
    limb_weights(r, pts[0], pts[4], pts[8], (f"tail{i + 1}_a", f"tail{i + 1}_b"), .09)
    parts.append(r)

# ---- boxing gloves
G = Vector((.86, -.07, .57))
glove = fuse("glove_L", [
    (G, (.185, .20, .195), (0, 0, 0)),
    (G + Vector((.01, -.075, -.045)), (.165, .155, .15), (0, 0, 0)),
    (G + Vector((-.115, -.115, .050)), (.085, .125, .085), (.35, 0, -.3)),
    (G + Vector((-.055, .03, .135)), (.115, .115, .085), (0, -.7, 0)),
], RED, .011, 5, .22)
cuff = fuse("cuff_L", [(G + Vector((-.085, .035, .165)), (.128, .128, .05), (0, -.62, 0))], RED, .011, 3, .3)
rigid(glove, "hand_L")
rigid(cuff, "hand_L")
parts += [glove, cuff]
for o, n in ((glove, "glove_R"), (cuff, "cuff_R")):
    parts.append(rigid(mirror_x(o, n), "hand_R"))

# ---- legs and sneakers
HIP, KNE, ANK = Vector((.27, .0, .46)), Vector((.285, -.012, .31)), Vector((.30, .02, .16))
leg = tube("leg_L", [HIP.lerp(KNE, i / 5) for i in range(6)] + [KNE.lerp(ANK, i / 5) for i in range(1, 6)], [.092] * 5 + [.088] * 6, DARK, 18)
limb_weights(leg, HIP, KNE, ANK, ("leg_L", "shin_L"))
S = Vector((.31, -.05, 0))


def sole_ring(k, grow, z):
    a = math.tau * k / 40
    c, s = math.cos(a), math.sin(a)
    y = math.copysign(abs(s) ** .85, s) * .215
    w = .115 + .018 * (-s)
    return S + Vector((math.copysign(abs(c) ** .85, c) * (w + grow), y * (1 + grow / .215), z))


vs, fs = [], []
levels = [(-.02, 0), (0, .008), (.012, .02), (.012, .055), (.004, .066), (-.03, .068)]
for g, z in levels:
    vs += [sole_ring(k, g, z) for k in range(40)]
for i in range(len(levels) - 1):
    for k in range(40):
        a, b = i * 40 + k, i * 40 + (k + 1) % 40
        fs.append((a, b, b + 40, a + 40))
fs += [tuple(range(39, -1, -1)), tuple(range(200, 240))]
shoe = [mesh_obj("sole", vs, fs, WHITE)]
shoe.append(fuse("upper", [
    (S + Vector((0, .085, .13)), (.112, .125, .125), (0, 0, 0)),
    (S + Vector((0, -.02, .105)), (.118, .15, .095), (.35, 0, 0)),
    (S + Vector((0, -.09, .07)), (.122, .12, .075), (0, 0, 0)),
], SHOE, .009, 5, .3, .05))
shoe.append(fuse("toe", [(S + Vector((0, -.125, .068)), (.127, .098, .088), (0, 0, 0))], WHITE, .009, 3, .3, .05))
shoe.append(fuse("tongue", [(S + Vector((0, .01, .215)), (.066, .026, .075), (-.35, 0, 0))], WHITE, .008, 3, .4))
shoe.append(tube("collar", [S + Vector((math.cos(a) * .080, .088 + math.sin(a) * .088, .205 + math.sin(a) * .012)) for a in [math.tau * i / 24 for i in range(25)]], [.030] * 25, WHITE, 10))
for j in range(3):  # laces arc over the instep
    y, z = -.060 + j * .040, .178 + j * .022
    shoe.append(tube(f"lace{j}", [S + Vector((x * .075, y + .012 * x * x, z + .018 - .045 * x * x)) for x in [-1 + i / 5 for i in range(11)]], [.0135] * 11, WHITE, 8, .8))
shoe = join("shoe_L", shoe)
shoe.data.transform(Matrix.Translation(S) @ Matrix.Diagonal((1.2, 1.2, 1.12, 1)) @ Matrix.Translation(-S))
rigid(shoe, "foot_L")
parts += [leg, shoe]
legR = mirror_x(leg, "leg_R")
limb_weights(legR, *(v * Vector((-1, 1, 1)) for v in (HIP, KNE, ANK)), ("leg_R", "shin_R"))
parts += [legR, rigid(mirror_x(shoe, "shoe_R"), "foot_R")]

# ---- face: every expression from the sheet
F = Face(low, (0, .1, 1.0))
EX, EZ = .165, 1.17
for s in (-1, 1):
    F.oval("eyes", (s * EX, EZ), (.060, .100))
    F.stroke("brows", [(s * .275, EZ + .155), (s * .18, EZ + .112), (s * .07, EZ + .056)], .062, taper=(.7, 1.1), lift=.044)
    F.oval("wide", (s * EX, EZ + .01), (.062, .108))
    F.stroke("squint", [(s * .235, EZ + .075), (s * .10, EZ), (s * .235, EZ - .075)], .046)
    F.stroke("smile_eyes", [(s * EX + .07 * math.cos(a), EZ - .02 + .085 * math.sin(a)) for a in [math.pi * i / 10 for i in range(11)]], .044)
    F.stroke("spiral", [(s * EX + (.016 + .0052 * i) * math.cos(i * .62), EZ + (.016 + .0052 * i) * math.sin(i * .62)) for i in range(17)], .021)
F.stroke("frown", [(-.040, .980), (0, 1.0), (.032, .985)], .026)
F.oval("mouth", (0, .97), (.062, .046))
F.oval("mouth_tongue", (0, .952), (.038, .021), mat=1, lift=.05)
F.oval("ooh", (0, .955), (.036, .05))
F.stroke("grin", [(.06 * math.cos(a), .995 + .042 * math.sin(a)) for a in [math.pi + math.pi * i / 10 for i in range(11)]], .024)
face = F.build([INK, TONGUE], {
    "angry": {"eyes", "brows", "frown"},
    "shout": {"eyes", "brows", "mouth", "mouth_tongue"},
    "pain": {"squint", "mouth", "mouth_tongue"},
    "surprised": {"wide", "ooh"},
    "happy": {"smile_eyes", "grin"},
    "dizzy": {"spiral", "ooh"},
})
rigid(face, "body")

# ---- skeleton
up = Vector((0, 0, .12))
bones = {"root": ((0, 0, 0), (0, 0, .2), None), "body": ((0, 0, .5), (0, 0, 1.4), "root")}
for sd, m in (("L", Vector((1, 1, 1))), ("R", Vector((-1, 1, 1)))):
    bones[f"arm_{sd}"] = (SHO * m, ELB * m, "body")
    bones[f"forearm_{sd}"] = (ELB * m, WRI * m, f"arm_{sd}")
    bones[f"hand_{sd}"] = (WRI * m, G * m, f"forearm_{sd}")
    bones[f"leg_{sd}"] = (HIP * m, KNE * m, "root")
    bones[f"shin_{sd}"] = (KNE * m, ANK * m, f"leg_{sd}")
    bones[f"foot_{sd}"] = (ANK * m, (ANK + Vector((0, -.2, -.1))) * m, f"shin_{sd}")
for i, e in enumerate((Vector((-.36, .10, .06)), Vector((-.33, .12, -.30)))):
    bones[f"tail{i + 1}_a"] = (K, K + e * .5, "body")
    bones[f"tail{i + 1}_b"] = (K + e * .5, K + e, f"tail{i + 1}_a")
arm = armature(bones)
gear = join("Gear", parts[1:])
finish(arm, [low, gear, face], OUT)
