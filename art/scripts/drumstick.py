"""blender -b -P drumstick.py -- <out.glb>   Drumstick, sculpted after img/model/drumstick.png"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from parts import *

OUT = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
reset()
M = palette()

SHO, ELB, WRI, G = (Vector(v) for v in ((.33, 0, 1.10), (.53, 0, .97), (.63, -.04, .80), (.67, -.06, .65)))
HIP, KNE, ANK = (Vector(v) for v in ((.17, 0, .46), (.225, -.015, .33), (.27, .02, .2)))
blobs = [((0, 0, .92), (.44, .37, .38), (0, 0, 0)), ((0, 0, 1.12), (.36, .31, .36), (0, 0, 0)), ((.01, .01, 1.36), (.215, .20, .25), (0, 0, 0))]
for s in (1, -1):
    blobs += [((s * .36, 0, 1.075), (.17, .135, .135), (0, s * .5, 0)), ((s * .49, 0, .985), (.135, .115, .115), (0, s * .65, 0))]
body = crust_shape(blobs, (.27, 1.03, .24))
arm_weights(body, SHO, ELB, WRI, .40)
tree = tree_of(body)
B = Vector((.02, .01, 1.52))
bone = fuse("bone", [(B, (.085, .085, .13), (0, 0, 0)), (B + Vector((.004, 0, .10)), (.072, .072, .14), (0, .05, 0)), (B + Vector((.01, 0, .22)), (.075, .07, .09), (0, 0, 0)),
                     (B + Vector((-.075, 0, .30)), (.098, .088, .095), (0, 0, 0)), (B + Vector((.10, 0, .315)), (.10, .088, .098), (0, 0, 0))], M["bone"], .01, 6, .3)
gear = [rigid(bone, "body"), band(tree, 1.32, .02, .062, M["cloth"])]
hit = tree.ray_cast(Vector((-2, .12, 1.32)), Vector((1, 0, 0)))[0]
t_obs, t_bones = tails(hit + Vector((-.03, 0, 0)), [(-.40, .16, .12), (-.36, .18, -.16)], M["cloth"], .05, .15)
gear += t_obs

# shorts with white side stripes, belt tied in front
shorts = fuse("shorts", [((0, 0, .555), (.335, .285, .12), (0, 0, 0))] + [((s * .165, 0, .42), (.19, .235, .23), (0, 0, 0)) for s in (1, -1)], M["shoe"], .012, 5, .4, .345)
st = tree_of(shorts)
for s in (1, -1):
    pts = [st.ray_cast(Vector((s * 2, 0, z)), Vector((-s, 0, 0)))[0] + Vector((s * .004, 0, 0)) for z in [.60 - .035 * j for j in range(8)]]
    gear.append(rigid(ribbon("stripe", pts, [.075] * 8, [(0, 1, 0)] * 8, M["white"], .016), "root"))
gear.append(rigid(shorts, "root"))
both_tree = BVHTree.FromPolygons([v.co.copy() for v in body.data.vertices] + [v.co.copy() for v in shorts.data.vertices],
                                 [tuple(p.vertices) for p in body.data.polygons] + [tuple(i + len(body.data.vertices) for i in p.vertices) for p in shorts.data.polygons])
belt = band(both_tree, .625, 0, .042, M["white"], name="belt")
gear.append(rigid(belt, "root"))
f = min(v.co.y for v in belt.data.vertices if abs(v.co.x) < .05)
gear.append(rigid(fuse("beltknot", [((0, f - .012, .625), (.058, .04, .045), (0, 0, 0))], M["white"], .01, 3, .5), "root"))
for s in (1, -1):
    pts = [Vector((s * (.02 + .085 * t), f - .02 - .035 * math.sin(t * 2.2), .62 - .20 * t)) for t in [j / 6 for j in range(7)]]
    gear.append(rigid(ribbon("belttail", pts, [.05 + .035 * j / 6 for j in range(7)], [(1, 0, .4 * s)] * 7, M["white"]), "root"))

# bare bone forearms, wrapped fists with fingers showing
gear += tube_arms(ELB.lerp(SHO, .25), ELB.lerp(WRI, .3), G, .078, M["bone"])
d = (G - WRI).normalized()
wrap = tube("wrap", [WRI + d * t for t in (-.045, -.03, 0, .03, .045)], [.085, .108, .112, .108, .085], M["white"], 20)
fist = fuse("fist", [(G, (.135, .15, .135), (0, 0, 0)), (G - d * .07, (.115, .12, .09), (0, 0, 0))], M["glove"], .01, 5, .3)
fing = [fuse("finger", [(G + Vector((-.075 + i * .05, -.125 + .012 * abs(i - 1.5), -.055)), (.033, .055, .062), (.3, 0, 0))], M["bone"], .008, 2, .35) for i in range(4)]
fing.append(fuse("thumb", [(G + Vector((-.115, -.09, .035)), (.042, .085, .045), (.2, 0, -.5))], M["bone"], .008, 2, .35))
gear += both(rigid(join("fist_L", [fist, wrap] + fing), "hand_L"), "hand")
gear += legs(HIP, KNE, ANK, .088, M["bone"]) + both(sneaker((.28, -.05), M, (1.15, 1.15, 1.1)), "foot")
face = faces(body, M, .135, 1.07, .91, .92)
arm = skeleton(SHO, ELB, WRI, G, HIP, KNE, ANK, t_bones)
finish(arm, [body, join("Gear", gear), face], OUT)
