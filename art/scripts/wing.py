"""blender -b -P wing.py -- <out.glb>   Wing, sculpted after img/model/wing.png"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from parts import *

OUT = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
reset()
M = palette()

SHO, ELB, WRI, G = (Vector(v) for v in ((.27, .02, 1.12), (.50, .04, 1.02), (.60, -.03, .86), (.63, -.05, .72)))
HIP, KNE, ANK = (Vector(v) for v in ((.12, 0, .74), (.20, -.02, .47), (.26, .02, .2)))


def feather(base, ang, ln, wide, thin, y=0.0):
    """Flat plume leaving base at ang degrees from straight up (positive = toward the fighter's right, -X)."""
    a = math.radians(ang)
    d = Vector((-math.sin(a), 0, math.cos(a)))
    return (Vector(base) + d * ln * .5 + Vector((0, y, 0)), (wide, thin, ln * .55), (0, -a, 0))


blobs = [((0, 0, 1.12), (.36, .32, .36), (0, 0, 0)), ((0, 0, .92), (.27, .25, .30), (0, 0, 0)), ((0, .02, 1.40), (.24, .23, .22), (0, 0, 0))]
# one broad leaf sweeping up and back, its outer edge stepped with short overlapping plumes
AX = Vector((-math.sin(math.radians(24)), 0, math.cos(math.radians(24))))
OUTW = Vector((-AX.z, 0, AX.x))
W = Vector((-.05, .15, 1.22))
blobs += [feather(W, 24, .86, .175, .095), feather(W + AX * .42, 17, .48, .088, .07), feather(W + AX * .12 + OUTW * .06, 33, .62, .15, .09)]
for k, (up, ang, ln) in enumerate(((.46, 36, .40), (.32, 45, .40), (.18, 54, .38), (.05, 64, .35))):
    blobs.append(feather(W + AX * up + OUTW * .05, ang, ln, .085, .06, .02 + k * .012))
for s in (1, -1):
    blobs += [((s * .35, .02, 1.095), (.15, .10, .10), (0, s * .4, 0)), ((s * .48, .03, 1.02), (.12, .095, .095), (0, s * .7, 0)), ((s * .565, 0, .925), (.088, .088, .11), (0, -s * .4, 0))]
    for k, (ang, ln) in enumerate(((92, .37), (106, .33), (121, .28))):   # plumes trailing off the elbow
        blobs.append(feather((s * .44, .07 + k * .015, 1.05 - k * .045), -s * ang, ln, .082, .052))
body = crust_shape(blobs, (.25, 1.12, .24), .72, 4.0, 4, .015)


def crest(c):
    rel = c - Vector((-.16, .15, 1.48))
    t = rel.dot(Vector((-.45, 0, .9)))
    k = max(0, min(1, t / .24))
    return ("wing", k * k * (3 - 2 * k)) if t > 0 and c.y > -.02 else None


arm_weights(body, SHO, ELB, WRI, .33, crest, .09)
core = tree_of(rigid(fuse("core", blobs[:3], M["dark"], .02, 4), "body"))   # the band ignores the plumes
gear = [band(core, 1.37, 0, .068, M["cloth"], thick=1.7)]
bpy.data.objects.remove(bpy.data.objects["core"])
hit = core.ray_cast(Vector((2, .08, 1.37)), Vector((-1, 0, 0)))[0]
t_obs, t_bones = tails(hit + Vector((.035, 0, 0)), [(.22, .10, .42), (.44, .12, .24)], M["cloth"], .06, .17)
gear += t_obs
d = (G - WRI).normalized()
cuff = tube("cuff", [WRI + d * t for t in (-.055, -.038, 0, .038, .055)], [.095, .122, .127, .122, .095], M["white"], 20)
gear += both(rigid(join("hand_L", [boxing_glove(G, WRI, M["glove"], .82), cuff]), "hand_L"), "hand")
gear += legs(HIP, KNE, ANK, .05, M["dark"]) + both(sneaker((.27, -.05), M), "foot")
face = faces(body, M, .13, 1.15, .98, .92)
t_bones["wing"] = ((-.14, .15, 1.42), (-.42, .18, 1.95), "body")
arm = skeleton(SHO, ELB, WRI, G, HIP, KNE, ANK, t_bones, .7)
finish(arm, [body, join("Gear", gear), face], OUT)
