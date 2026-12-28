"""Wardrobe shared by the snack fighters: sneakers, gloves, bands, faces, crust from any shape, skeleton."""
from snack import *

FLIP = Vector((-1, 1, 1))


def palette():
    return {"glove": material("GloveRed", "#c9151f", .32, .25), "cloth": material("Cloth", "#c21a22", .7),
            "shoe": material("ShoeRed", "#bd1c25", .5), "white": material("Rubber", "#f1e7e0", .5),
            "dark": material("Limb", "#3b2826", .65), "ink": material("Ink", "#2a120a", .45),
            "tongue": material("Tongue", "#d8453a", .5), "bone": material("Bone", "#f0cf9c", .55)}


def sneaker(at, M, scale=(1.12, 1.12, 1.08)):
    """High-top for the left foot, sole centred under `at`."""
    S = Vector((at[0], at[1], 0))

    def ring(k, grow, z):
        a = math.tau * k / 40
        c, s = math.cos(a), math.sin(a)
        return S + Vector((math.copysign(abs(c) ** .85, c) * (.115 - .018 * s + grow), math.copysign(abs(s) ** .85, s) * (.215 + grow), z))
    lv = [(-.02, 0), (0, .008), (.012, .02), (.012, .055), (.004, .066), (-.03, .068)]
    vs = [ring(k, g, z) for g, z in lv for k in range(40)]
    fs = [(i * 40 + k, i * 40 + (k + 1) % 40, i * 40 + 40 + (k + 1) % 40, i * 40 + 40 + k) for i in range(5) for k in range(40)]
    fs += [tuple(range(39, -1, -1)), tuple(range(200, 240))]
    o = [mesh_obj("sole", vs, fs, M["white"])]
    o.append(fuse("upper", [(S + Vector((0, .085, .13)), (.112, .125, .125), (0, 0, 0)), (S + Vector((0, -.02, .105)), (.118, .15, .095), (.35, 0, 0)),
                            (S + Vector((0, -.09, .07)), (.122, .12, .075), (0, 0, 0))], M["shoe"], .009, 5, .3, .05))
    o.append(fuse("toe", [(S + Vector((0, -.125, .068)), (.127, .098, .088), (0, 0, 0))], M["white"], .009, 3, .3, .05))
    o.append(fuse("tongue", [(S + Vector((0, .01, .215)), (.066, .026, .075), (-.35, 0, 0))], M["white"], .008, 3, .4))
    o.append(tube("collar", [S + Vector((math.cos(a) * .078, .088 + math.sin(a) * .085, .225)) for a in [math.tau * i / 24 for i in range(25)]], [.036] * 25, M["white"], 10))
    for j in range(3):
        o.append(tube("lace", [S + Vector((x * .075, -.06 + j * .04 + .012 * x * x, .196 + j * .022 - .045 * x * x)) for x in [-1 + i / 5 for i in range(11)]], [.0135] * 11, M["white"], 8, .8))
    ob = join("shoe_L", o)
    ob.data.transform(Matrix.Translation(S) @ Matrix.Diagonal((*scale, 1)) @ Matrix.Translation(-S))
    return rigid(ob, "foot_L")


def boxing_glove(G, wrist, mat, k=1.0, cuff_mat=None):
    G = Vector(G)
    c0 = Vector((-.085, .035, .165))
    m = Matrix.Translation(G) @ c0.rotation_difference(Vector(wrist) - G).to_matrix().to_4x4() @ Matrix.Scale(k, 4)
    g = fuse("glove", [(Vector((0, 0, 0)), (.185, .20, .195), (0, 0, 0)), (Vector((.01, -.075, -.045)), (.165, .155, .15), (0, 0, 0)),
                       (Vector((-.115, -.115, .05)), (.085, .125, .085), (.35, 0, -.3)), (Vector((-.055, .03, .135)), (.115, .115, .085), (0, -.7, 0))], mat, .011, 4, .22)
    c = fuse("cuff", [(c0, (.128, .128, .05), (0, -.62, 0))], cuff_mat or mat, .011, 3, .3)
    o = join("glove_L", [g, c])
    o.data.transform(m)
    return rigid(o, "hand_L")


def band(tree, z, tilt, half, mat, centre=(0, 0), thick=1.0, name="band"):
    """Cloth ring hugging whatever outline the body has at height z."""
    N, rad = 72, []
    for i in range(N):
        a = math.tau * i / N
        d = Vector((math.cos(a), math.sin(a), 0))
        r = 0
        for dz in (-half * .8, 0, half * .8):
            c = Vector((*centre, z + dz + tilt * d.x))
            hit = tree.ray_cast(c + d * 2, -d)[0]
            r = max(r, (hit - c).dot(d) if hit else 0)
        rad.append(r)
    for _ in range(3):  # clip lone spikes such as an arm crossing the ring
        rad = [min(rad[i], sorted((rad[i - 6], rad[i], rad[(i + 6) % N]))[1] * 1.12) for i in range(N)]
    for _ in range(6):
        rad = [(rad[i - 1] + rad[i] * 2 + rad[(i + 1) % N]) / 4 for i in range(N)]
    pr = [(-.004, -.95), (.018, -1), (.030, -.85), (.034, 0), (.030, .85), (.018, 1), (-.004, .95), (-.03, 0)]
    vs = [(centre[0] + math.cos(math.tau * i / N) * (rad[i] + o * thick), centre[1] + math.sin(math.tau * i / N) * (rad[i] + o * thick),
           z + q * half + tilt * math.cos(math.tau * i / N)) for i in range(N) for o, q in pr]
    fs = [(i * 8 + k, ((i + 1) % N) * 8 + k, ((i + 1) % N) * 8 + (k + 1) % 8, i * 8 + (k + 1) % 8) for i in range(N) for k in range(8)]
    ob = mesh_obj(name, vs, fs, mat)
    ob.modifiers.new("s", "SUBSURF").levels = 1
    return rigid(bake_mods(ob), "body")


def tails(K, ends, mat, w0=.06, w1=.19):
    """Knot at K with two streaming tails, each on a two-bone chain. Returns (objects, bones)."""
    K = Vector(K)
    obs = [rigid(fuse("knot", [(K, (.055, .06, .07), (0, .2, 0)), (K + Vector(ends[0]).normalized() * .03, (.045, .05, .05), (0, 0, 0))], mat, .012, 4, .5), "body")]
    bones = {}
    for i, e in enumerate(ends):
        e = Vector(e)
        side = e.cross(Vector((0, 1, 0))).normalized()
        pts = [K + e * t + side * (.05 * math.sin(t * math.pi) + .025 * math.sin(t * 6 + i)) + Vector((0, .05 * math.sin(t * 5 + i), 0)) for t in [j / 8 for j in range(9)]]
        r = ribbon("tail", pts, [w0 + (w1 - w0) * (j / 8) ** .8 for j in range(9)], [side + Vector((0, .35 * math.sin(j / 2 + i), 0)) for j in range(9)], mat)
        limb_weights(r, pts[0], pts[4], pts[8], (f"tail{i + 1}_a", f"tail{i + 1}_b"), .09)
        obs.append(r)
        bones[f"tail{i + 1}_a"] = (K, K + e * .5, "body")
        bones[f"tail{i + 1}_b"] = (K + e * .5, K + e, f"tail{i + 1}_a")
    return obs, bones


def faces(body, M, ex, ez, mz, k=1.0, hide=(0, .1, 1.0)):
    F = Face(body, hide)
    for s in (-1, 1):
        F.oval("eyes", (s * ex, ez), (.060 * k, .100 * k))
        F.stroke("brows", [(s * (ex + .11 * k), ez + .155 * k), (s * (ex + .015 * k), ez + .112 * k), (s * (ex - .095 * k), ez + .056 * k)], .062 * k, taper=(.7, 1.1), lift=.044)
        F.oval("wide", (s * ex, ez + .01), (.062 * k, .108 * k))
        F.stroke("squint", [(s * (ex + .07 * k), ez + .075 * k), (s * (ex - .065 * k), ez), (s * (ex + .07 * k), ez - .075 * k)], .046 * k)
        F.stroke("smile_eyes", [(s * ex + .07 * k * math.cos(a), ez - .02 + .085 * k * math.sin(a)) for a in [math.pi * i / 10 for i in range(11)]], .044 * k)
        F.stroke("spiral", [(s * ex + (.016 + .0052 * i) * k * math.cos(i * .62), ez + (.016 + .0052 * i) * k * math.sin(i * .62)) for i in range(17)], .021 * k)
    F.stroke("frown", [(-.045 * k, mz - .008), (0, mz + .012), (.045 * k, mz - .008)], .028 * k)
    F.oval("mouth", (0, mz - .012), (.062 * k, .050 * k))
    F.oval("mouth_tongue", (0, mz - .032 * k), (.038 * k, .021 * k), mat=1, lift=.05)
    F.oval("ooh", (0, mz - .02), (.036 * k, .05 * k))
    F.stroke("grin", [(.06 * k * math.cos(a), mz + .015 + .042 * k * math.sin(a)) for a in [math.pi + math.pi * i / 10 for i in range(11)]], .026 * k)
    return rigid(F.build([M["ink"], M["tongue"]], {
        "angry": {"eyes", "brows", "frown"}, "shout": {"eyes", "brows", "mouth", "mouth_tongue"}, "pain": {"squint", "mouth", "mouth_tongue"},
        "surprised": {"wide", "ooh"}, "happy": {"smile_eyes", "grin"}, "dizzy": {"spiral", "ooh"}}), "body")


def crust_shape(blobs, face=None, amp=1.0, seed=2.0, smooth=5, low=.017, high=.0062):
    """Melts ellipsoids together, batters them and bakes. face: (x half, z centre, z half) kept calm."""
    out = []
    for vox, fine in ((low, False), (high, True)):
        # smoothing passes scale with resolution so both meshes keep the same silhouette
        o = fuse("Hi" if fine else "Body", blobs, bpy.data.materials.new("tmp"), vox, smooth if not fine else int(smooth * (low / high) ** 2 * .8))
        me = o.data
        nor = [v.normal.copy() for v in me.vertices]
        cols = []
        for v, n in zip(me.vertices, nor):
            h = crust_height(v.co, seed, fine) * amp
            cols += crust_color(h / max(amp, .5), v.co)
            calm = math.exp(-((v.co.x / face[0]) ** 4 + ((v.co.z - face[1]) / face[2]) ** 4)) if face and n.y < 0 else 0
            v.co += n * h * (1 - .8 * calm)
        if fine:
            me.color_attributes.new("col", "FLOAT_COLOR", "POINT").data.foreach_set("color", cols)
        out.append(o)
    bake_crust(out[0], out[1], "Crust")
    return out[0]


def arm_weights(ob, sho, elb, wri, start, extra=None, top=.19):
    """Body skin whose arms follow the arm bones beyond |x| = start. extra(v) -> (bone, weight) or None."""
    ob.vertex_groups.clear()
    names = ["body"] + [f"{b}_{s}" for s in "LR" for b in ("arm", "forearm")]
    g = {n: ob.vertex_groups.new(name=n) for n in names}
    st = lambda t: max(0, min(1, t)) ** 2 * (3 - 2 * max(0, min(1, t)))
    ax = (elb - sho).normalized()
    ax2 = (wri - elb).normalized()
    for v in ob.data.vertices:
        s = "L" if v.co.x > 0 else "R"
        c = Vector((abs(v.co.x), v.co.y, v.co.z))
        e = extra(v.co) if extra else None
        if e:
            if e[0] not in g:
                g[e[0]] = ob.vertex_groups.new(name=e[0])
            g[e[0]].add([v.index], e[1], "REPLACE")
            g["body"].add([v.index], 1 - e[1], "REPLACE")
            continue
        a = st((c.x - start) / .09 + .5) * st((sho.z + top - c.z) / .08 + .5)  # fades out above the shoulder
        f = st((c - elb).dot((ax + ax2).normalized()) / .12 + .5) * a
        for n, w in (("body", 1 - a), (f"arm_{s}", a - f), (f"forearm_{s}", f)):
            if w > .001:
                g[n].add([v.index], w, "REPLACE")


def legs(hip, kne, ank, r, mat):
    hip, kne, ank = map(Vector, (hip, kne, ank))
    l = tube("leg_L", [hip.lerp(kne, i / 5) for i in range(6)] + [kne.lerp(ank, i / 5) for i in range(1, 6)], [r] * 11, mat, 16)
    limb_weights(l, hip, kne, ank, ("leg_L", "shin_L"))
    q = mirror_x(l, "leg_R")
    limb_weights(q, hip * FLIP, kne * FLIP, ank * FLIP, ("leg_R", "shin_R"))
    return [l, q]


def tube_arms(sho, elb, wri, r, mat):
    sho, elb, wri = map(Vector, (sho, elb, wri))
    l = tube("arm_L", [sho.lerp(elb, i / 5) for i in range(6)] + [elb.lerp(wri, i / 5) for i in range(1, 6)], [r] * 11, mat, 16)
    limb_weights(l, sho, elb, wri, ("arm_L", "forearm_L"))
    q = mirror_x(l, "arm_R")
    limb_weights(q, sho * FLIP, elb * FLIP, wri * FLIP, ("arm_R", "forearm_R"))
    return [l, q]


def both(ob, bone):
    return [ob, rigid(mirror_x(ob, ob.name + "_R"), bone + "_R")]


def skeleton(sho, elb, wri, hand, hip, kne, ank, extra=None, waist=.5):
    b = {"root": ((0, 0, 0), (0, 0, .2), None), "body": ((0, 0, waist), (0, 0, 1.4), "root")}
    for s, m in (("L", Vector((1, 1, 1))), ("R", FLIP)):
        j = [Vector(v) * m for v in (sho, elb, wri, hand, hip, kne, ank)]
        b[f"arm_{s}"] = (j[0], j[1], "body")
        b[f"forearm_{s}"] = (j[1], j[2], f"arm_{s}")
        b[f"hand_{s}"] = (j[2], j[3], f"forearm_{s}")
        b[f"leg_{s}"] = (j[4], j[5], "root")
        b[f"shin_{s}"] = (j[5], j[6], f"leg_{s}")
        b[f"foot_{s}"] = (j[6], j[6] + Vector((0, -.2, -.1)), f"shin_{s}")
    b.update(extra or {})
    return armature(b)


def tree_of(ob):
    return BVHTree.FromObject(ob, bpy.context.evaluated_depsgraph_get())
