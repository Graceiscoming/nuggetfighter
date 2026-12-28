"""blender -b -P pop.py -- <out.glb>   Popcorn chicken: a clump of little fried balls in a striped paper cup"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from parts import *

OUT = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
reset()
M = palette()
CUP = material("CupRed", "#cf1d26", .45, .1)
YEL = material("GloveYellow", "#f3a81c", .34, .2)

SHO, ELB, WRI, G = (Vector(v) for v in ((.33, .02, 1.06), (.50, .03, .95), (.58, -.03, .80), (.61, -.05, .67)))
HIP, KNE, ANK = (Vector(v) for v in ((.14, 0, .50), (.20, -.015, .35), (.26, .02, .2)))

# one big ball with the face, small pops stuck all round its crown and shoulders
core_blobs = [((0, 0, 1.06), (.375, .335, .36), (0, 0, 0)), ((0, .02, 1.28), (.30, .27, .20), (0, 0, 0))]
pops = [((-.17, .02, 1.50), .165), ((.10, .06, 1.56), .185), ((.27, .04, 1.42), .125), ((-.03, -.10, 1.50), .125), ((-.05, .22, 1.44), .16),
        ((-.31, .10, 1.28), .135), ((.33, .13, 1.20), .125), ((.12, .28, 1.20), .17), ((-.18, .27, 1.10), .16)]
blobs = core_blobs + [(c, (r, r * .94, r * .97), (0, 0, 0)) for c, r in pops]
for s in (1, -1):
    blobs += [((s * .36, .02, 1.05), (.12, .105, .105), (0, s * .5, 0)), ((s * .47, .03, .97), (.105, .095, .095), (0, s * .65, 0)), ((s * .55, 0, .86), (.085, .085, .10), (0, -s * .4, 0))]
body = crust_shape(blobs, (.26, 1.07, .22), .85, 6.0, 3)
arm_weights(body, SHO, ELB, WRI, .38)

core = tree_of(rigid(fuse("core", core_blobs, M["dark"], .02, 4), "body"))
gear = [band(core, 1.325, .015, .058, M["cloth"], thick=1.6)]
bpy.data.objects.remove(bpy.data.objects["core"])
hit = core.ray_cast(Vector((-2, .10, 1.325)), Vector((1, 0, 0)))[0]
t_obs, t_bones = tails(hit + Vector((-.05, 0, 0)), [(-.40, .14, .16), (-.38, .16, -.12)], M["cloth"], .05, .15)
gear += t_obs

# paper cup worn like shorts: pleated wall, alternating stripes, scalloped lip
N, STRIPES, L = 112, 14, 9


def cup(k, j, inset):
    a = math.tau * k / N
    u = (k % (N // STRIPES)) / (N // STRIPES)
    lip = .80 + .035 * math.sin(math.pi * u)
    t = j / L
    z = .455 + (lip - .455) * t
    r = .285 + .125 * t - inset + .006 * math.sin(math.pi * u)
    return Vector((math.cos(a) * r, math.sin(a) * r * .92, z))


vs = [cup(k, j, 0) for j in range(L + 1) for k in range(N)] + [cup(k, j, .02) for j in range(L, -1, -1) for k in range(N)]
R = 2 * (L + 1)
fs = [(j * N + k, j * N + (k + 1) % N, (j + 1) * N + (k + 1) % N, (j + 1) * N + k) for j in range(R - 1) for k in range(N)]
fs.append(tuple(range(N - 1, -1, -1)))
wall = mesh_obj("cup", vs, fs, CUP)
wall.data.materials.append(M["white"])
for p in wall.data.polygons[:-1]:
    p.material_index = (p.index % N) // (N // STRIPES) % 2
wall.data.polygons[-1].use_smooth = False
gear.append(rigid(wall, "root"))

d = (G - WRI).normalized()
cuff = tube("cuff", [WRI + d * t for t in (-.055, -.038, 0, .038, .055)], [.088, .112, .117, .112, .088], M["white"], 20)
gear += both(rigid(join("hand_L", [boxing_glove(G, WRI, YEL, .84), cuff]), "hand_L"), "hand")
gear += legs(HIP, KNE, ANK, .058, M["dark"]) + both(sneaker((.27, -.05), M), "foot")
face = faces(body, M, .125, 1.09, .94, .90)
arm = skeleton(SHO, ELB, WRI, G, HIP, KNE, ANK, t_bones)
finish(arm, [body, join("Gear", gear), face], OUT)
