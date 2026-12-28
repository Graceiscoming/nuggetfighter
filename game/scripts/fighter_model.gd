class_name FighterModel
extends Node3D
## A rigged snack driven by pose targets. Poses are hand/foot positions in fighter space:
## x = forward, y = up, z = toward the camera. Bones are posed directly each frame, and arms and legs
## stretch like rubber to reach their target, so poses do not have to respect limb length.

const RED := Color(0.72, 0.03, 0.03)
## Second player colours, by material name.
const ALT := {
	"nugget": {"Crust": Color(0.62, 0.5, 0.46), "Cloth": Color(0.03, 0.16, 0.7), "GloveRed": Color(0.03, 0.2, 0.8), "ShoeRed": Color(0.03, 0.16, 0.6)},
	"fries": {"Carton": Color(0.02, 0.3, 0.42), "GloveYellow": Color(0.9, 0.88, 0.85), "ShoeRed": Color(0.02, 0.26, 0.38)},
	"drumstick": {"Crust": Color(0.62, 0.5, 0.46), "Cloth": Color(0.03, 0.16, 0.7), "GloveRed": Color(0.03, 0.2, 0.8), "ShoeRed": Color(0.03, 0.16, 0.6)},
	"pop": {"Crust": Color(0.62, 0.5, 0.46), "Cloth": Color(0.03, 0.16, 0.7), "GloveYellow": Color(0.9, 0.88, 0.85), "ShoeRed": Color(0.03, 0.16, 0.6), "CupRed": Color(0.03, 0.2, 0.75)},
	"wing": {"Crust": Color(0.62, 0.5, 0.46), "Cloth": Color(0.03, 0.16, 0.7), "GloveRed": Color(0.03, 0.2, 0.8), "ShoeRed": Color(0.03, 0.16, 0.6)},
}
## Bites in model space: x, y, z, radius. Stage 1 takes the first two, stage 2 all of them.
const BITES := {
	"nugget": [Vector4(0.24, 1.76, 0.1, 0.27), Vector4(-0.42, 0.52, 0.32, 0.27), Vector4(0.45, 0.62, 0.3, 0.25), Vector4(-0.3, 1.72, 0.05, 0.2)],
	"drumstick": [Vector4(-0.36, 0.76, 0.28, 0.21), Vector4(0.38, 0.78, 0.28, 0.2), Vector4(0.26, 1.58, 0.05, 0.19), Vector4(0.02, 0.68, 0.42, 0.17)],
	"pop": [Vector4(0.12, 1.62, 0.02, 0.2), Vector4(-0.27, 0.98, 0.22, 0.17), Vector4(-0.2, 1.55, 0.02, 0.17), Vector4(0.28, 1.0, 0.2, 0.16)],
	"wing": [Vector4(-0.32, 2.05, -0.14, 0.23), Vector4(0.24, 0.76, 0.26, 0.2), Vector4(-0.26, 0.78, 0.28, 0.2), Vector4(-0.58, 1.75, -0.15, 0.18)],
}
const NO_LINE := ["Ink", "Tongue"]
const SHAPES := ["shout", "pain", "surprised", "happy", "dizzy"]
const PALM := 0.13  # wrist to the middle of the glove

static var damage_cache := {}

var ch := "nugget"
var skel: Skeleton3D
var bones := {}
var rest := {}  # bone name -> rest pose in model space
var mats: Array[StandardMaterial3D] = []
var face: MeshInstance3D
var hurt_mesh: MeshInstance3D  # the part that loses chunks
var stages: Array[Mesh] = []
var stars := Node3D.new()
var aura: OmniLight3D
var cur := {}
var yaw := 1.0
var turn_full := 0.95  # how far the body turns from the camera toward the way it faces
var clock := 0.0
var squash := 0.0
var flash := 0.0
var damage_stage := -1
var armed := ""  # adventure weapon in hand
var held_things: Array[Node] = []


static func pose(o := {}) -> Dictionary:
	var d := {"b": Vector2(0, 1.02), "lean": 0.08, "sq": 1.0, "roll": 0.0, "spin": 0.0, "whirl": 0.0,
		"hr": Vector3(0.42, 0.85, 0.55), "hl": Vector3(0.7, 1.05, -0.3),
		"fr": Vector3(-0.3, 0.1, 0.24), "fl": Vector3(0.28, 0.1, -0.2)}
	d.merge(o, true)
	return d


func _init(c: String, alt: bool) -> void:
	ch = c
	var scene: Node = (load("res://models/%s.glb" % ch) as PackedScene).instantiate()
	add_child(scene)
	skel = scene.find_children("*", "Skeleton3D", true, false)[0]
	for i in skel.get_bone_count():
		bones[skel.get_bone_name(i)] = i
		rest[skel.get_bone_name(i)] = skel.get_bone_global_rest(i)
	# every bone is placed in model space, so a stretched arm does not skew its hand
	for i in skel.get_bone_count():
		skel.set_bone_parent(i, -1)
	var own := {}
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 4.0
		for s in mi.mesh.get_surface_count():
			var src: StandardMaterial3D = mi.mesh.surface_get_material(s)
			var n := src.resource_name
			if not own.has(n):
				own[n] = _material(src, ALT[ch].get(n) if alt else null)
			mi.set_surface_override_material(s, own[n])
		if mi.name == "Face":
			face = mi
		elif mi.name == ("Fries" if ch == "fries" else "Body"):
			hurt_mesh = mi
	if not damage_cache.has(ch):
		var m: Mesh = hurt_mesh.mesh
		damage_cache[ch] = [m, _fewer(m, 1), _fewer(m, 2)] if ch == "fries" else [m, _bitten(m, BITES[ch].slice(0, 2)), _bitten(m, BITES[ch])]
	for m in damage_cache[ch]:
		stages.append(m)
	add_child(stars)
	for i in 4:
		var s := Kit.add(stars, Kit.ball(0.07), Kit.glow(Color(1, 0.85, 0.2), 2.5))
		s.position = Vector3(cos(i * TAU / 4), 0, sin(i * TAU / 4)) * 0.5
	stars.visible = false
	aura = OmniLight3D.new()
	aura.light_color = Color(1, 0.35, 0.1)
	aura.omni_range = 4.0
	aura.light_energy = 0.0
	aura.position = Vector3(0, 1, 0.8)
	add_child(aura)
	cur = pose()


## Puts an adventure weapon in the right hand, or one in each for a pair. "" empties them.
func hold(k: String, trim := Color.WHITE) -> void:
	for n in held_things:
		n.queue_free()
	held_things.clear()
	armed = k
	if k == "":
		return
	for s: String in (["R", "L"] if k == "knives" else ["R"]):
		var at := BoneAttachment3D.new()
		at.bone_name = "hand_" + s
		skel.add_child(at)
		var w := Kit.weapon(k, trim)
		w.position.y = PALM
		at.add_child(w)
		held_things.append(at)


func _material(src: StandardMaterial3D, tint: Variant) -> StandardMaterial3D:
	var m: StandardMaterial3D = src.duplicate()
	if tint != null:
		m.albedo_color = tint
	elif src.resource_name == "Crust":
		m.albedo_color = Color(0.9, 0.7, 0.52)  # keeps the fried orange under the stage lights
	m.rim_enabled = true
	m.rim = 0.12
	m.rim_tint = 0.6
	if src.resource_name not in NO_LINE:
		m.next_pass = Kit.outline(0.014)
	mats.append(m)
	return m


## Copy of the crust with bites scooped out as bowls lined with pale meat.
static func _bitten(src: Mesh, bites: Array) -> ArrayMesh:
	var a := src.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var gone := PackedByteArray()
	gone.resize(v.size())
	for i in v.size():
		if absf(v[i].x) > 0.56:
			continue  # arms
		for b: Vector4 in bites:
			var c := Vector3(b.x, b.y, b.z)
			if v[i].distance_to(c) >= b.w:
				continue
			var inward := (Vector3(0, clampf(c.y, 0.75, 1.3), 0) - c).normalized()
			var d := v[i] - c
			var flat := d - inward * d.dot(inward)
			v[i] = c + flat + inward * sqrt(maxf(0.0, b.w * b.w - flat.length_squared())) * 0.8
			n[i] = (c - v[i]).normalized()
			gone[i] = 1
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	var crust := PackedInt32Array()
	var meat := PackedInt32Array()
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for t in range(0, idx.size(), 3):
		var into := gone[idx[t]] + gone[idx[t + 1]] + gone[idx[t + 2]] == 3
		for k in 3:
			if into:
				meat.append(idx[t + k])
			else:
				crust.append(idx[t + k])
	var out := ArrayMesh.new()
	a[Mesh.ARRAY_INDEX] = crust
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	a[Mesh.ARRAY_INDEX] = meat
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.87, 0.66)
	m.roughness = 0.8
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	out.surface_set_material(1, m)
	return out


## Copy of the fries with `drop` out of every three missing. Each fry is one run of 188 triangles.
static func _fewer(src: Mesh, drop: int) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var a := src.surface_get_arrays(s)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var keep := PackedInt32Array()
		for f in idx.size() / 564:
			if (f + s) % 3 >= drop:
				keep.append_array(idx.slice(f * 564, (f + 1) * 564))
		a[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


# ---------------------------------------------------------------- pose choice

func _attack_pose(f: Sim.F) -> Dictionary:
	var m := f.m
	var s: int = m["s"]
	var act_end: int = s + (int(m.get("hits", 1)) - 1) * int(m.get("gap", 0)) + int(m["a"])
	var wind := f.t < s - 2
	var out := f.t < act_end + 5
	var far: float = m.get("arm", m["box"][1])
	if not wind and not out:
		return pose({"b": Vector2(0, 0.95)}) if not f.air else _air_pose(f)
	if armed != "":
		var swing := _armed_pose(f, wind, far)
		if not swing.is_empty():
			return swing
	var special := _special_pose(f, wind, far)
	if not special.is_empty():
		return special
	match f.move:
		"L":
			if wind: return pose({"hl": Vector3(0.1, 1.2, -0.35), "lean": -0.05})
			return pose({"hl": Vector3(far, 1.22, 0.05), "lean": 0.25, "b": Vector2(0.14, 1.0)})
		"dL":
			if wind: return pose({"b": Vector2(-0.05, 0.68), "sq": 0.8, "hr": Vector3(0.4, 0.8, 0.5)})
			return pose({"b": Vector2(-0.1, 0.66), "sq": 0.8, "lean": -0.25, "fr": Vector3(far, 0.14, 0.15), "hr": Vector3(0.1, 0.8, 0.6)})
		"H":
			if wind: return pose({"hr": Vector3(-0.75, 1.15, 0.5), "lean": -0.3, "b": Vector2(-0.12, 0.98), "spin": -0.7})
			return pose({"hr": Vector3(far, 1.2, 0.1), "hl": Vector3(-0.2, 1.0, -0.5), "lean": 0.42, "b": Vector2(0.25, 0.94), "spin": 0.6, "fr": Vector3(-0.55, 0.1, 0.24)})
		"dH":
			if wind: return pose({"b": Vector2(0.05, 0.62), "sq": 0.75, "hr": Vector3(0.35, 0.25, 0.4), "lean": 0.35})
			return pose({"b": Vector2(0.2, 1.22), "sq": 1.22, "hr": Vector3(0.75, 2.35, 0.1), "hl": Vector3(-0.15, 0.7, -0.4), "lean": -0.22, "spin": 0.5, "fl": Vector3(0.3, 0.12, -0.2)})
		"S":
			if ch == "nugget":
				if wind: return pose({"hr": Vector3(-0.4, 0.8, 0.45), "hl": Vector3(-0.35, 0.95, 0.2), "b": Vector2(-0.1, 0.88), "spin": -0.6})
				return pose({"hr": Vector3(0.95, 1.05, 0.2), "hl": Vector3(0.95, 1.15, 0.0), "lean": 0.35, "b": Vector2(0.15, 0.9), "fr": Vector3(-0.6, 0.1, 0.24)})
			if wind: return pose({"hr": Vector3(-0.8, 1.1, 0.4), "lean": -0.3, "spin": -0.8})
			return pose({"hr": Vector3(far - 0.15, 1.1, 0.0), "lean": 0.35, "b": Vector2(0.2, 0.95), "spin": 0.5, "fr": Vector3(-0.6, 0.1, 0.24)})
		"fS":
			if ch == "nugget":
				if wind: return pose({"b": Vector2(-0.15, 0.8), "sq": 0.85, "lean": -0.15, "hr": Vector3(-0.2, 0.8, 0.5), "hl": Vector3(-0.1, 0.9, -0.4)})
				return pose({"b": Vector2(0.3, 0.92), "lean": 0.95, "hr": Vector3(0.95, 0.95, 0.25), "hl": Vector3(0.95, 1.05, -0.2), "fr": Vector3(-0.8, 0.25, 0.2), "fl": Vector3(-0.55, 0.1, -0.2)})
			if wind: return pose({"hr": Vector3(-0.6, 1.5, 0.4), "lean": -0.25})
			if f.contact == 0: return pose({"hr": Vector3(far - 0.2, 1.1, 0.0), "hl": Vector3(0.4, 1.1, -0.3), "lean": 0.3, "b": Vector2(0.15, 0.95)})
			return pose({"hr": Vector3(0.7, 1.05, 0.2), "lean": -0.3, "b": Vector2(-0.15, 0.95)})
		"dS":
			if ch == "nugget":
				if wind: return pose({"b": Vector2(0, 0.6), "sq": 0.7, "hr": Vector3(0.3, 0.3, 0.4)})
				return pose({"b": Vector2(0.1, 1.15), "sq": 1.2, "hr": Vector3(0.45, 2.3, 0.15), "hl": Vector3(-0.1, 0.8, -0.4), "spin": -f.t * 0.55, "fr": Vector3(-0.1, 0.25, 0.15), "fl": Vector3(0.3, 0.55, -0.15)})
			if wind: return pose({"b": Vector2(0, 0.62), "sq": 0.75})
			return pose({"b": Vector2(0, 0.62), "sq": 0.8, "spin": -(f.t - s) * 0.75, "whirl": 0.85, "fr": Vector3(far - 0.3, 0.14, 0.1), "hr": Vector3(-0.4, 0.8, 0.5)})
		"jL":
			return pose({"b": Vector2(0, 1.05), "hl": Vector3(far - 0.1, 1.05, 0.0), "lean": 0.35, "fr": Vector3(-0.3, 0.45, 0.2), "fl": Vector3(0.1, 0.4, -0.2)})
		"jH":
			if wind: return pose({"fr": Vector3(-0.3, 0.5, 0.2), "lean": 0.1, "fl": Vector3(0.1, 0.45, -0.2)})
			return pose({"b": Vector2(0, 1.1), "fr": Vector3(far - 0.1, 0.55, 0.1), "lean": -0.35, "fl": Vector3(0.05, 0.45, -0.2), "hr": Vector3(-0.3, 1.2, 0.5)})
		"jS":
			if wind: return pose({"b": Vector2(0, 1.15), "hr": Vector3(-0.3, 2.0, 0.25), "hl": Vector3(-0.3, 2.0, -0.2), "lean": -0.4, "fr": Vector3(-0.3, 0.5, 0.2), "fl": Vector3(-0.1, 0.5, -0.2)})
			return pose({"b": Vector2(0.1, 1.0), "hr": Vector3(far - 0.4, 0.3, 0.2), "hl": Vector3(far - 0.4, 0.35, -0.15), "lean": 0.8, "fr": Vector3(-0.5, 0.7, 0.2), "fl": Vector3(-0.4, 0.55, -0.2)})
		"throw":
			if wind: return pose({"hr": Vector3(0.2, 1.1, 0.5), "hl": Vector3(0.2, 1.1, -0.4)})
			return pose({"hr": Vector3(0.95, 1.1, 0.3), "hl": Vector3(0.95, 1.1, -0.25), "lean": 0.3})
		"super":
			if wind: return pose({"b": Vector2(0, 0.85), "sq": 0.9, "hr": Vector3(-0.3, 1.0, 0.5), "hl": Vector3(-0.3, 1.0, -0.4), "lean": 0.2})
			if ch == "nugget":
				return pose({"b": Vector2(0, 1.12), "spin": f.t * 0.85, "whirl": 1.15, "hr": Vector3(1.3, 1.3, 0.0), "hl": Vector3(-1.3, 1.0, 0.0), "lean": 0.0})
			return pose({"b": Vector2(0, 1.1), "sq": 1.1, "hr": Vector3(0.5, 2.2 + sin(f.t * 0.9) * 0.2, 0.4), "hl": Vector3(0.7, 2.1 - sin(f.t * 0.9) * 0.2, -0.3), "lean": -0.2})
	return pose()


## Blows that would otherwise be thrown with an empty hand or a foot. Empty for the rest.
func _armed_pose(f: Sim.F, wind: bool, far: float) -> Dictionary:
	match f.move:
		"L", "jL":
			var up := {"b": Vector2(0, 1.05), "fr": Vector3(-0.3, 0.45, 0.2), "fl": Vector3(0.1, 0.4, -0.2)} if f.move == "jL" else {}
			if armed == "knives" and f.atk_id % 2 == 0:
				return pose(up.merged({"hl": Vector3(0.1, 1.2, -0.35), "lean": -0.05} if wind else {"hl": Vector3(far, 1.22, 0.05), "lean": 0.25}))
			return pose(up.merged({"hr": Vector3(-0.1, 1.3, 0.5), "lean": -0.05, "spin": -0.3} if wind else {"hr": Vector3(far, 1.15, 0.05), "hl": Vector3(0.1, 1.0, -0.45), "lean": 0.25, "spin": 0.3}))
		"jH":
			if wind: return pose({"b": Vector2(0, 1.1), "hr": Vector3(-0.35, 1.9, 0.3), "hl": Vector3(-0.2, 1.8, -0.3), "lean": -0.3, "fr": Vector3(-0.3, 0.5, 0.2), "fl": Vector3(0.1, 0.45, -0.2)})
			return pose({"b": Vector2(0.05, 1.05), "hr": Vector3(far - 0.2, 0.65, 0.15), "hl": Vector3(far - 0.4, 0.75, -0.25) if armed == "knives" else Vector3(-0.2, 1.1, -0.5), "lean": 0.5, "fr": Vector3(-0.4, 0.5, 0.2), "fl": Vector3(-0.1, 0.45, -0.2)})
	return {}


## Specials of the two later characters. Empty when the shared poses below should be used.
func _special_pose(f: Sim.F, wind: bool, far: float) -> Dictionary:
	var beat := f.t / 3 % 2 == 0
	match ch + ":" + f.move:
		"drumstick:S", "drumstick:super":
			if wind: return pose({"b": Vector2(-0.05, 0.92), "lean": -0.15, "hr": Vector3(0.15, 1.5, 1.0), "hl": Vector3(0.15, 1.5, -0.9)})
			return pose({"b": Vector2(0.25, 0.9), "lean": 0.5, "hr": Vector3(far * 0.8, 1.05, 0.3), "hl": Vector3(far * 0.8, 1.1, -0.25), "fr": Vector3(-0.5, 0.1, 0.24)})
		"drumstick:fS":
			if wind: return pose({"b": Vector2(-0.25, 0.85), "sq": 0.88, "lean": -0.25, "hr": Vector3(-0.1, 0.8, 0.5), "hl": Vector3(0.1, 0.9, -0.4), "fr": Vector3(-0.5, 0.1, 0.24)})
			var step := sin(f.t * 1.3)
			return pose({"b": Vector2(0.25, 0.92), "lean": 0.75, "spin": 0.5, "hr": Vector3(0.25, 0.75, 0.55), "hl": Vector3(0.45, 0.8, -0.3), "fr": Vector3(step * 0.5 - 0.1, 0.15 + maxf(0, step) * 0.2, 0.2), "fl": Vector3(-step * 0.5 - 0.1, 0.15 + maxf(0, -step) * 0.2, -0.2)})
		"drumstick:dS":
			if wind: return pose({"b": Vector2(-0.05, 1.2), "sq": 1.1, "lean": -0.25, "fr": Vector3(0.45, 0.75, 0.2), "hr": Vector3(-0.1, 1.7, 0.6), "hl": Vector3(-0.1, 1.7, -0.5)})
			return pose({"b": Vector2(0.1, 0.72), "sq": 0.8, "lean": 0.35, "fr": Vector3(0.65, 0.1, 0.25), "fl": Vector3(-0.35, 0.1, -0.2), "hr": Vector3(0.75, 0.35, 0.55), "hl": Vector3(-0.3, 0.6, -0.5)})
		"drumstick:jS":
			if wind: return pose({"b": Vector2(0, 1.15), "lean": -0.3, "hr": Vector3(0.0, 1.9, 0.6), "hl": Vector3(0.0, 1.9, -0.5), "fr": Vector3(-0.1, 0.5, 0.2), "fl": Vector3(0.1, 0.5, -0.2)})
			return pose({"b": Vector2(0.15, 0.85), "sq": 0.85, "lean": 1.35, "hr": Vector3(0.5, 0.85, 0.95), "hl": Vector3(0.5, 0.85, -0.85), "fr": Vector3(-0.75, 0.75, 0.35), "fl": Vector3(-0.75, 0.75, -0.3)})
		"wing:S":
			if wind: return pose({"b": Vector2(-0.1, 1.0), "lean": -0.25, "fr": Vector3(0.1, 0.7, 0.2)})
			var kick := Vector3(far, 0.75 + sin(f.t * 1.9) * 0.45, 0.12) if beat else Vector3(0.45, 0.7, 0.2)
			return pose({"b": Vector2(-0.12, 1.02), "lean": -0.45, "fr": kick, "hr": Vector3(-0.3, 1.0, 0.55), "hl": Vector3(0.3, 1.35, -0.45), "spin": 0.3})
		"wing:fS":
			if wind: return pose({"b": Vector2(-0.1, 0.8), "sq": 0.85, "lean": 0.2, "fr": Vector3(-0.2, 0.2, 0.2)})
			return pose({"b": Vector2(0.05, 1.08), "lean": -0.75, "fr": Vector3(1.25, 0.95, 0.12), "fl": Vector3(0.25, 0.65, -0.2), "hr": Vector3(-0.55, 1.2, 0.5), "hl": Vector3(-0.35, 1.5, -0.45)})
		"wing:dS":
			if wind: return pose({"b": Vector2(0, 0.65), "sq": 0.75, "hr": Vector3(0.3, 0.35, 0.4)})
			return pose({"b": Vector2(0.05, 1.15), "sq": 1.15, "spin": -f.t * 0.7, "whirl": 0.95, "fr": Vector3(-0.1, 0.3, 0.15), "fl": Vector3(0.2, 0.55, -0.15), "lean": 0.0})
		"wing:super":
			if wind: return pose({"b": Vector2(-0.1, 0.9), "lean": -0.2, "hr": Vector3(-0.4, 1.1, 0.5), "hl": Vector3(-0.3, 1.2, -0.4)})
			var lift := sin(f.t * 1.7) * 0.4
			return pose({"b": Vector2(0.15, 1.05), "lean": 0.35, "hr": Vector3(far if beat else 0.3, 1.15 + lift, 0.25), "hl": Vector3(0.3 if beat else far, 1.2 - lift, -0.2),
				"fr": Vector3(-0.5, 0.1, 0.24), "fl": Vector3(1.1 if f.t / 6 % 2 == 0 else 0.3, 0.5 if f.t / 6 % 2 == 0 else 0.1, -0.2)})
		"pop:dH", "pop:dS":
			# both gloves dig under the target, then throw it over the head
			if wind: return pose({"b": Vector2(0.05, 0.6), "sq": 0.72, "lean": 0.6, "hr": Vector3(0.45, 0.15, 0.4), "hl": Vector3(0.55, 0.15, -0.3)})
			return pose({"b": Vector2(0.15, 1.2), "sq": 1.25, "lean": -0.4, "hr": Vector3(0.6, 2.2, 0.3), "hl": Vector3(0.4, 2.3, -0.25), "fl": Vector3(0.35, 0.3, -0.2)})
		"pop:S", "pop:jS":
			# left, right, left, right; the last one is an uppercut
			var up := f.move == "jS"
			var legs := {"fr": Vector3(-0.4, 0.45, 0.2), "fl": Vector3(0.05, 0.55, -0.2)} if up else {"fr": Vector3(-0.5, 0.1, 0.24)}
			var out := {"b": Vector2(-0.05, 0.95), "lean": -0.15, "hr": Vector3(-0.3, 1.0, 0.5), "hl": Vector3(-0.1, 1.15, -0.35)}
			if not wind:
				var k := maxi(0, f.t - int(f.m["s"])) / int(f.m["gap"])
				var hi := 1.0 + (k % 3) * 0.22
				if k >= int(f.m["hits"]) - 1:
					out = {"b": Vector2(0.2, 1.15), "sq": 1.18, "lean": -0.15, "spin": 0.6, "hr": Vector3(far * 0.75, 2.1, 0.15), "hl": Vector3(-0.2, 0.8, -0.4)}
				elif k % 2 == 0:
					out = {"b": Vector2(0.18, 1.0), "lean": 0.35, "spin": -0.45, "hl": Vector3(far, hi, 0.05), "hr": Vector3(-0.35, 0.95, 0.5)}
				else:
					out = {"b": Vector2(0.18, 1.0), "lean": 0.35, "spin": 0.55, "hr": Vector3(far, hi, 0.05), "hl": Vector3(-0.3, 1.05, -0.45)}
			out.merge(legs)
			return pose(out)
		"pop:fS":
			# curls up and rolls, cup and all
			if wind: return pose({"b": Vector2(-0.1, 0.75), "sq": 0.8, "lean": 0.35, "hr": Vector3(0.35, 0.8, 0.45), "hl": Vector3(0.4, 0.9, -0.35), "fr": Vector3(-0.1, 0.3, 0.2), "fl": Vector3(0.15, 0.3, -0.2)})
			return pose({"b": Vector2(0.15, 0.78), "sq": 0.9, "lean": 0.0, "roll": -(f.t - int(f.m["s"]) + 3) * 0.5, "hr": Vector3(0.5, 0.75, 0.4), "hl": Vector3(0.5, 0.85, -0.3), "fr": Vector3(0.25, 0.3, 0.2), "fl": Vector3(0.35, 0.35, -0.2)})
		"pop:super":
			if wind: return pose({"b": Vector2(0, 0.62), "sq": 0.65, "hr": Vector3(-0.1, 0.8, 0.5), "hl": Vector3(-0.1, 0.8, -0.4)})
			return pose({"b": Vector2(0, 1.15 + sin(f.t * 1.5) * 0.12), "sq": 1.1 + sin(f.t * 1.5) * 0.18, "spin": f.t * 0.7, "whirl": 1.2, "lean": 0.0})
	return {}


func _air_pose(f: Sim.F) -> Dictionary:
	if f.vy > 0.02:
		return pose({"b": Vector2(0, 1.1), "sq": 1.1, "fr": Vector3(-0.2, 0.3, 0.2), "fl": Vector3(0.25, 0.5, -0.2), "hr": Vector3(0.4, 1.3, 0.5), "hl": Vector3(0.3, 1.5, -0.4)})
	return pose({"b": Vector2(0, 1.02), "fr": Vector3(-0.3, 0.35, 0.2), "fl": Vector3(0.3, 0.3, -0.2), "hr": Vector3(0.3, 1.5, 0.6), "hl": Vector3(0.4, 1.6, -0.5)})


func _choose(f: Sim.F, sim: Sim) -> Dictionary:
	var bob := sin(clock * 7.0)
	if f.hp <= 0 and f.state == Sim.DOWN:
		return pose({"b": Vector2(0, 0.42), "roll": 1.57, "hr": Vector3(0.3, 1.9, 0.5), "hl": Vector3(-0.2, 1.8, -0.5), "fr": Vector3(-0.1, -0.48, 0.3), "fl": Vector3(0.15, -0.52, -0.25)})
	if sim.over and f.state == Sim.FREE and sim.winner == f.id and sim.over_t > 50:
		var h := absf(sin(clock * 6.0))
		return pose({"b": Vector2(0, 1.0 + h * 0.35), "sq": 0.95 + h * 0.15, "hr": Vector3(0.45, 2.0 + h * 0.4, 0.4), "hl": Vector3(-0.45, 2.0 + h * 0.4, -0.3),
			"fr": Vector3(-0.25, 0.1 + h * 0.3, 0.2), "fl": Vector3(0.25, 0.1 + h * 0.3, -0.2), "spin": -0.8, "lean": 0.0})
	match f.state:
		Sim.ATK:
			return _attack_pose(f)
		Sim.AIR:
			return _air_pose(f)
		Sim.LAND:
			return pose({"b": Vector2(0, 0.72), "sq": 0.78, "lean": 0.2})
		Sim.DASH:
			if f.run_dir == f.face:
				var r := f.t * 0.8
				return pose({"lean": 0.55, "b": Vector2(0.1, 0.92), "fr": Vector3(sin(r) * 0.55, 0.15 + maxf(0, cos(r)) * 0.3, 0.2), "fl": Vector3(-sin(r) * 0.55, 0.15 + maxf(0, -cos(r)) * 0.3, -0.2)})
			return pose({"lean": -0.35, "b": Vector2(-0.1, 1.05), "fr": Vector3(-0.3, 0.3, 0.2), "fl": Vector3(0.35, 0.25, -0.2)})
		Sim.ADASH:
			return pose({"lean": 1.0 if f.run_dir == f.face else -0.6, "b": Vector2(0.1, 1.05), "hr": Vector3(-0.6, 1.1, 0.75), "hl": Vector3(-0.6, 1.25, -0.65), "fr": Vector3(-0.75, 0.7, 0.2), "fl": Vector3(-0.6, 0.5, -0.2)})
		Sim.SDASH:
			return pose({"lean": 0.85, "b": Vector2(0.15, 0.85), "hr": Vector3(-0.7, 1.0, 0.5), "hl": Vector3(-0.6, 1.15, -0.4), "fr": Vector3(-0.7, 0.2, 0.2), "fl": Vector3(-0.3, 0.1, -0.2)})
		Sim.HIT:
			var low := f.t % 2 == 0
			return pose({"lean": -0.5, "b": Vector2(-0.18, 0.95), "hr": Vector3(0.5, 0.75 if low else 0.85, 0.6), "hl": Vector3(0.35, 0.95, -0.5), "spin": 0.35})
		Sim.AIRHIT:
			return pose({"roll": clampf(0.9 + f.vy * -2.5, 0.5, 1.9), "b": Vector2(0, 0.9), "lean": 0.0, "hr": Vector3(0.7, 1.5, 0.6), "hl": Vector3(0.6, 1.6, -0.5), "fr": Vector3(0.35, 0.05, 0.3), "fl": Vector3(0.5, 0.3, -0.25)})
		Sim.THROWN:
			return pose({"roll": -f.t * 0.2, "hr": Vector3(0.5, 1.7, 0.6), "hl": Vector3(-0.3, 1.7, -0.5)})
		Sim.THROW:
			var up := clampf((f.t - 6) * 0.08, 0.0, 1.0)
			var hold: int = f.grab.get("hold", 26)
			if hold > 40 and f.t < hold:
				var c := cos(f.t * 0.45)
				return pose({"spin": f.t * 0.45, "b": Vector2(0, 0.98), "lean": -0.15 * c, "hr": Vector3(c * 0.95, 1.75, 0.35), "hl": Vector3(c * 0.95, 1.75, -0.3)})
			if f.t < hold:
				return pose({"hr": Vector3(0.8, 1.1 + up, 0.3), "hl": Vector3(0.8, 1.1 + up, -0.3), "lean": -0.2 * up})
			return pose({"hr": Vector3(1.3, 0.8, 0.3), "hl": Vector3(1.3, 0.8, -0.3), "lean": 0.6})
		Sim.BLOCK:
			if f.crouch:
				return pose({"b": Vector2(-0.12, 0.66), "sq": 0.8, "lean": -0.15, "hr": Vector3(0.45, 0.75, 0.25), "hl": Vector3(0.5, 0.95, 0.0)})
			return pose({"b": Vector2(-0.12, 0.98), "lean": -0.18, "hr": Vector3(0.42, 1.05, 0.3), "hl": Vector3(0.46, 1.32, 0.05)})
		Sim.DIZZY:
			return pose({"b": Vector2(sin(clock * 5) * 0.12, 0.95), "lean": sin(clock * 5) * 0.25, "hr": Vector3(0.25, 0.5, 0.55), "hl": Vector3(0.3, 0.5, -0.45)})
		Sim.DOWN:
			return pose({"b": Vector2(0, 0.42), "roll": 1.57, "hr": Vector3(0.4, 1.7, 0.5), "hl": Vector3(-0.1, 1.8, -0.5), "fr": Vector3(-0.1, -0.48, 0.3), "fl": Vector3(0.15, -0.52, -0.25)})
		Sim.GETUP:
			return pose({"b": Vector2(0, 0.7), "sq": 0.8, "lean": 0.3, "hr": Vector3(0.4, 0.4, 0.4)})
		Sim.BURST:
			return pose({"b": Vector2(0, 1.15), "sq": 1.15, "hr": Vector3(0.9, 1.7, 0.7), "hl": Vector3(-0.9, 1.7, -0.5), "fr": Vector3(-0.5, 0.2, 0.3), "fl": Vector3(0.5, 0.2, -0.3), "lean": 0.0})
	if f.crouch:
		return pose({"b": Vector2(0, 0.66 + bob * 0.01), "sq": 0.8, "lean": 0.12, "hr": Vector3(0.45, 0.75, 0.45), "hl": Vector3(0.6, 0.95, -0.25)})
	if f.ix != 0:
		var w := clock * 11.0 * f.ix * f.face
		return pose({"b": Vector2(0, 1.0 + absf(sin(w)) * 0.05), "lean": 0.12 * f.ix * f.face, "fr": Vector3(-0.05 + sin(w) * 0.32, 0.1 + maxf(0, cos(w)) * 0.16, 0.24), "fl": Vector3(0.05 - sin(w) * 0.32, 0.1 + maxf(0, -cos(w)) * 0.16, -0.2)})
	return pose({"b": Vector2(0, 1.0 + bob * 0.035), "sq": 1.0 + bob * 0.025, "hr": Vector3(0.42, 0.82 + bob * 0.05, 0.55), "hl": Vector3(0.72, 1.05 - bob * 0.04, -0.3)})


# ---------------------------------------------------------------- update

func impact(power: float) -> void:
	squash = power
	flash = 1.0


func update(dt: float, f: Sim.F, sim: Sim) -> void:
	var frozen := sim.stop > 0 or (sim.freeze > 0 and f.move != "super" and f.state != Sim.BURST)
	var shake := Vector3.ZERO
	if frozen:
		if sim.stop > 0 and f.state in [Sim.HIT, Sim.AIRHIT, Sim.BLOCK, Sim.DIZZY]:
			shake.x = randf_range(-0.05, 0.05)
	else:
		clock += dt
	squash = lerpf(squash, 0.0, 1.0 - exp(-dt * 12.0))
	flash = maxf(0.0, flash - dt * 7.0)
	var target := _choose(f, sim)
	# strikes snap out on their first active tick so the hit lines up with the picture
	var rate := 60.0 if f.state == Sim.ATK else (34.0 if f.state in [Sim.HIT, Sim.AIRHIT, Sim.BLOCK, Sim.SDASH] else 18.0)
	var k := 1.0 - exp(-dt * rate)
	if frozen:
		k *= 0.25
	for key in target:
		if key in ["spin", "roll"] and f.state in [Sim.ATK, Sim.THROW] and absf(target[key]) > 1.0:
			cur[key] = target[key]
		else:
			if key == "spin" or (key == "roll" and absf(target[key]) < 2.0):
				cur[key] = wrapf(cur[key], -PI, PI)
			cur[key] = lerp(cur[key], target[key], k)
	yaw = lerpf(yaw, float(f.face), 1.0 - exp(-dt * 16.0))
	position = Vector3(f.x, f.y, 0) + shake
	_place(dt)
	_expression(f, sim)
	_damage_look(f)
	stars.visible = f.state == Sim.DIZZY
	stars.position = Vector3(0, 1.95, 0)
	stars.rotation.y += dt * 5.0
	aura.light_energy = lerpf(aura.light_energy, 4.0 if (f.move == "super" and f.state == Sim.ATK) or f.ex else (0.7 if f.meter >= 100.0 else 0.0), 0.2)
	var glow := flash > 0.01 or f.ex
	for m in mats:
		m.emission_enabled = glow
		m.emission = Color(1, 0.75, 0.5) if flash > 0.01 else Color(1, 0.3, 0.05)
		m.emission_energy_multiplier = flash * 0.6 if flash > 0.01 else 0.35


func _pt(v: Vector3) -> Vector3:
	# fighter space to model space, including the whole-body roll (knockdowns, tumbling)
	var c := Vector3(cur["b"].x, cur["b"].y, 0)
	var q := v - c
	var r: float = cur["roll"]
	q = Vector3(q.x * cos(r) - q.y * sin(r), q.x * sin(r) + q.y * cos(r), q.z) + c
	return Vector3(q.x * signf(yaw) * maxf(absf(yaw), 0.3), q.y, q.z)


func _place(_dt: float) -> void:
	var side := signf(yaw) if yaw != 0.0 else 1.0
	var center := _pt(Vector3(cur["b"].x, cur["b"].y, 0))
	var tilt: float = (-cur["lean"] + cur["roll"]) * side
	var spin: float = cur["spin"]
	var turn := Basis(Vector3.BACK, tilt) * Basis(Vector3.UP, yaw * turn_full + spin * side)
	var sq: float = cur["sq"] * (1.0 - squash * 0.35)
	var wide := 1.0 / sqrt(maxf(sq, 0.3))
	# body pose maps the rest model (centred one metre up) onto the current pose
	var body := Transform3D(turn * Basis.from_scale(Vector3(wide, sq, wide)), center) * Transform3D(Basis(), Vector3(0, -1, 0))
	_bone("root", body * rest["root"])  # drumstick's shorts hang on this one
	_bone("body", body * rest["body"])
	# "near" limbs (hr, fr) belong to whichever side faces the camera
	var near := "R" if side > 0.0 else "L"
	var far := "L" if side > 0.0 else "R"
	var whirl: bool = absf(spin) > 1.0 and cur.get("whirl", 0.0) > 0.0
	for i in 2:
		var s := near if i == 0 else far
		var arm: Transform3D = rest["arm_" + s]
		var shoulder := body * arm.origin
		var hand := _pt(cur["hr" if i == 0 else "hl"])
		if whirl:  # spinning moves fling the arms out sideways with the body
			hand = body * Vector3(signf(arm.origin.x) * float(cur["whirl"]), 1.1, 0.1)
		var out := (shoulder - center).normalized()
		_limb(["arm_" + s, "forearm_" + s, "hand_" + s], shoulder, hand, PALM, 0.62, Vector3(-0.35 * side, -1, 0) + out * 0.5, turn)
		var leg: Transform3D = rest["leg_" + s]
		var hip := body * leg.origin
		var ankle_rest: Transform3D = rest["foot_" + s]
		var foot := _pt(cur["fr" if i == 0 else "fl"])
		var ankle := foot + Vector3(-0.04 * side, ankle_rest.origin.y - 0.1, 0)
		var heading := Basis(Vector3.BACK, float(cur["roll"]) * side + clampf((cur["fr" if i == 0 else "fl"].y - 0.22) * 1.1, 0.0, 0.9) * side) * Basis(Vector3.UP, yaw * maxf(1.15, turn_full))
		_limb(["leg_" + s, "shin_" + s, ""], hip, ankle, 0.0, hip_len(s), Vector3(side, 0.2, 0), heading)
		_bone("foot_" + s, Transform3D(heading * ankle_rest.basis, ankle))
	if bones.has("wing"):
		# flaps in the air and flutters on the ground
		var flap := sin(clock * (26.0 if position.y > 0.05 else 5.0)) * (0.55 if position.y > 0.05 else 0.1)
		_bone("wing", Transform3D(turn * Basis(Vector3.FORWARD, flap) * rest["wing"].basis, body * rest["wing"].origin))
	for i in [1, 2]:
		var a := "tail%d_a" % i
		if not bones.has(a):
			continue
		var b := "tail%d_b" % i
		var sway := Basis(Vector3.UP, sin(clock * 6.0 + i * 1.7) * 0.3) * Basis(Vector3.BACK, sin(clock * 8.0 + i) * 0.22)
		var ta := Transform3D(turn * sway * rest[a].basis, body * rest[a].origin)
		_bone(a, ta)
		var tip := Basis(Vector3.UP, sin(clock * 6.0 + i * 1.7 - 0.9) * 0.4)
		_bone(b, Transform3D(turn * sway * tip * rest[b].basis, ta * (rest[a].affine_inverse() * rest[b].origin)))


func hip_len(s: String) -> float:
	return rest["leg_" + s].origin.distance_to(rest["foot_" + s].origin) * 1.12


func _bone(n: String, t: Transform3D) -> void:
	var i: int = bones[n]
	var sc := t.basis.get_scale()
	skel.set_bone_pose_position(i, t.origin)
	skel.set_bone_pose_rotation(i, t.basis.get_rotation_quaternion())
	skel.set_bone_pose_scale(i, sc)


## Two stretchy bones from a to b with a bend in the middle. `tip` is how far the end bone reaches past its origin.
func _limb(n: Array, a: Vector3, b: Vector3, tip: float, length: float, bend: Vector3, frame: Basis) -> void:
	var d := a.distance_to(b)
	var slack := sqrt(maxf(0.0, length * length - d * d)) * 0.5
	var mid := (a + b) * 0.5 + bend.normalized() * slack
	if ch == "drumstick" and n[2] != "":
		# its shoulders are part of the torso, so only the bony forearm stretches
		mid = a + (mid - a).limit_length(rest[n[0]].origin.distance_to(rest[n[1]].origin) * 1.1)
	var end := b - (b - mid).normalized() * minf(tip, b.distance_to(mid) * 0.6)
	var next: Vector3 = rest[n[2]].origin if n[2] != "" else rest[String(n[0]).replace("leg", "foot")].origin
	_stretch(n[0], a, mid, rest[n[0]].origin.distance_to(rest[n[1]].origin), frame)
	_stretch(n[1], mid, end, rest[n[1]].origin.distance_to(next), frame)
	if n[2] != "":
		_bone(n[2], Transform3D(_aim(n[2], (end - mid).normalized(), frame), end))


## Rest orientation of a bone, carried by `frame`, then swung the shortest way so it points along `dir`.
func _aim(n: String, dir: Vector3, frame: Basis) -> Basis:
	var b: Basis = (frame * rest[n].basis).orthonormalized()
	return Basis(Quaternion(b.y.normalized(), dir)) * b if b.y.dot(dir) > -0.999 else Basis(b.x, PI) * b


func _stretch(n: String, a: Vector3, b: Vector3, rest_len: float, frame: Basis) -> void:
	var l := maxf(a.distance_to(b), 0.02)
	var k := l / rest_len
	if ch == "drumstick" and n.begins_with("forearm") and k > 1.0:
		k = maxf(1.0, (l + 0.05) / (rest_len + 0.1))  # the bone runs on inside the glove; keep it there
	var thin := clampf(1.0 / sqrt(k), 0.62, 1.15)
	_bone(n, Transform3D(_aim(n, (b - a) / l, frame) * Basis.from_scale(Vector3(thin, k, thin)), a))


func _expression(f: Sim.F, sim: Sim) -> void:
	var want := ""
	if f.state == Sim.DIZZY or (f.hp <= 0 and f.state == Sim.DOWN):
		want = "dizzy"
	elif f.state in [Sim.HIT, Sim.AIRHIT, Sim.DOWN]:
		want = "pain"
	elif f.state == Sim.THROWN:
		want = "surprised"
	elif sim.over and sim.winner == f.id and sim.over_t > 50:
		want = "happy"
	elif f.state in [Sim.BURST, Sim.THROW] or (f.state == Sim.ATK and int(f.m["lv"]) >= 2):
		want = "shout"
	for s: String in SHAPES:
		var i := face.find_blend_shape_by_name(s)
		if i >= 0:
			face.set_blend_shape_value(i, lerpf(face.get_blend_shape_value(i), 1.0 if s == want else 0.0, 0.4))


func _damage_look(f: Sim.F) -> void:
	var left := float(f.hp) / f.max_hp
	var st := 0 if left > 0.6 else (1 if left > 0.28 else 2)
	if st == damage_stage:
		return
	damage_stage = st
	# material overrides belong to the instance, so they survive the mesh swap
	var keep := []
	for i in hurt_mesh.get_surface_override_material_count():
		keep.append(hurt_mesh.get_surface_override_material(i))
	hurt_mesh.mesh = stages[st]
	for i in mini(keep.size(), stages[st].get_surface_count()):
		if keep[i] != null:
			hurt_mesh.set_surface_override_material(i, keep[i])
