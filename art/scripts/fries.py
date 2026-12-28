"""blender -b -P fries.py -- <out.glb>   French fries, sculpted after img/model/fried.png"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from parts import *

OUT = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
reset()
M = palette()

CARTON = material("Carton", "#d31f26", .42, .1)
YEL = material("GloveYellow", "#f3a81c", .34, .2)
FRY = [material(f"Fry{i}", c, .55) for i, c in enumerate(("#f7b733", "#f0a526", "#fbc654"))]
SHO, ELB, WRI, G = (Vector(v) for v in ((.30, .02, 1.20), (.50, .03, 1.03), (.57, -.03, .84), (.60, -.05, .69)))
HIP, KNE, ANK = (Vector(v) for v in ((.13, 0, .76), (.20, -.02, .47), (.26, .02, .2)))
Z0, ZT = .66, 1.52


def outline(z, inset=0.0):
    """Rounded rectangle at height z, counter-clockwise."""
    t = (z - Z0) / (ZT - Z0)
    w, d, r = .265 + .155 * t - inset, .175 + .06 * t - inset, .035
    pts = []
    for cx, cy, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for k in range(6):
            a = math.radians(a0 + k * 18)
            pts.append((cx * (w - r) + math.cos(a) * r, cy * (d - r) + math.sin(a) * r))
        nx, ny = {(1, 1): (-1, 1), (-1, 1): (-1, -1), (-1, -1): (1, -1), (1, -1): (1, 1)}[(cx, cy)]
        a = math.radians(a0 + 90)
        p, q = pts[-1], (nx * (w - r) + math.cos(a) * r, ny * (d - r) + math.sin(a) * r)
        pts += [(p[0] + (q[0] - p[0]) * k / 14, p[1] + (q[1] - p[1]) * k / 14) for k in range(1, 14)]
    return pts


def rim(x, y):
    """Front scoops down in the middle, the corners stand proud, the back is almost level."""
    u = min(1, abs(x) / .40)
    return (1.33 + .19 * u ** 1.6) if y < -.1 else ((1.49 + .03 * u) if y > .1 else 1.50 + .02 * u)


n = len(outline(1))
vs, fs = [], []
L = 16
for j in range(L + 1):
    for x0, y0 in [(p[0], p[1]) for p in outline(ZT)]:
        k = len(vs) % n
        top = rim(x0, y0)
        base = Z0 + .035 * (1 - (x0 / .42) ** 2)      # bottom edge arches up in the middle
        z = base + (top - base) * j / L
        p = outline(z)[k]
        vs.append((p[0], p[1], z))
for z_in in (0, .06, .35):                             # folded lip, then the inside wall
    for k, (x0, y0) in enumerate(outline(ZT)):
        z = rim(x0, y0) - z_in
        p = outline(z, .02)[k]
        vs.append((p[0], p[1], z))
R = L + 4
for j in range(R - 1):
    for k in range(n):
        a, b = j * n + k, j * n + (k + 1) % n
        fs.append((a, b, b + n, a + n))
fs += [tuple(range(n - 1, -1, -1)), tuple(range((R - 1) * n, R * n))]
carton = mesh_obj("carton", vs, fs, CARTON)
carton.modifiers.new("b", "BEVEL").width = .006
bake_mods(carton)
rigid(carton, "body")

sticks = []
rows = [(.09, [(-.27, 1.80, -.20), (-.14, 1.93, -.08), (.0, 1.99, .02), (.14, 1.90, .10), (.27, 1.80, .22)]),
        (-.01, [(-.24, 1.76, -.17), (-.09, 1.90, -.05), (.07, 1.86, .05), (.22, 1.83, .15)]),
        (-.105, [(-.27, 1.63, -.20), (-.13, 1.80, -.09), (.01, 1.72, .02), (.15, 1.78, .09), (.28, 1.66, .20)])]
i = 0
for y, row in rows:
    for x, top, lean in row:
        ln = top - 1.02
        bpy.ops.mesh.primitive_cube_add(size=1)
        o = bpy.context.object
        o.data.transform(Matrix.Diagonal((.108, .104, ln, 1)))
        o.modifiers.new("b", "BEVEL").width = .016
        o.modifiers["b"].segments = 3
        bake_mods(o)
        for v in o.data.vertices:
            v.co += noise.noise_vector(v.co * 3 + Vector((i * 7, 0, 0))) * .012
            v.co.x += .03 * math.sin(i * 2.1) * (v.co.z / ln * 2) ** 2 * .5
        o.data.transform(Matrix.Translation((x * .62, y * .9, 1.02)) @ Matrix.Rotation(lean, 4, "Y") @ Matrix.Rotation(-y * .9, 4, "X") @ Matrix.Rotation(i * .37, 4, "Z") @ Matrix.Translation((0, 0, ln / 2)))
        o.data.materials.clear()
        o.data.materials.append(FRY[i % 3])
        sticks.append(o)
        i += 1
fries = rigid(join("Fries", sticks), "body")

gear = tube_arms(SHO, ELB, WRI, .047, M["dark"]) + legs(HIP, KNE, ANK, .052, M["dark"])
gear += both(boxing_glove(G, WRI, YEL, .86), "hand") + both(sneaker((.27, -.05), M), "foot")
face = faces(carton, M, .125, 1.09, .90, .92)
arm = skeleton(SHO, ELB, WRI, G, HIP, KNE, ANK, waist=.7)
carton.name = "Body"
finish(arm, [carton, fries, join("Gear", gear), face], OUT)
