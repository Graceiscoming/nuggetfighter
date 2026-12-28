class_name AdvView
extends Node3D
## Adventure mode on screen: the giant kitchen counter, monsters, camera, input and saving. Rules live in Adv.

const MARK := "
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fill = 0.0;
uniform vec4 col : source_color = vec4(1.0, 0.2, 0.05, 1.0);
uniform float ring = 0.0;
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float edge = smoothstep(1.0, 0.97, r) * smoothstep(0.88, 0.93, r);
	float a = ring > 0.5 ? smoothstep(1.0, 0.96, r) * smoothstep(0.80, 0.94, r) : max(edge, step(r, fill) * 0.5 + step(r, 1.0) * 0.16);
	ALBEDO = col.rgb * 1.5;
	ALPHA = a * col.a;
}"
const PAD_KEYS := {"l": JOY_BUTTON_X, "h": JOY_BUTTON_Y, "s": JOY_BUTTON_B, "jump": JOY_BUTTON_A, "dash": JOY_BUTTON_RIGHT_SHOULDER, "heal": JOY_BUTTON_LEFT_SHOULDER}
const KEYMAP := {"l": [KEY_J, KEY_Z], "h": [KEY_K, KEY_X], "s": [KEY_L, KEY_C], "jump": [KEY_SPACE], "dash": [KEY_I, KEY_SHIFT], "sup": [KEY_O, KEY_V], "heal": [KEY_U, KEY_F]}

var g: Node  # main
var a: Adv
var model: FighterModel
var pivot := Node3D.new()
var vf := Sim.F.new()  # what the model is shown
var flags: Sim  # stop / freeze flags for the model
var fx: Fx
var cam := Camera3D.new()
var yaw := -PI / 2
var pitch := 0.52
var cold := false  # stage 2: the fridge
var coals := false  # stage 3: the charcoal stove
var vents: Array = []  # [data, mark material, flames, light]
var end_t := 0.0  # the closing card after the last boss
var portal_nodes := {}
var shot_nodes := {}
var cam_at := Vector3.ZERO
var zoom := 8.5
var shake := 0.0
var clock := 0.0
var held := {}
var using_pad := false
var in_hand := ""  # weapon and rarity the model is holding
var mobs := {}  # id -> {node, body, mats, mob, ...}
var marks := {}
var loot_nodes := {}
var bolt_nodes := {}
var bridges := {}
var hearth: OmniLight3D
var arrow := Node3D.new()
var mark_shader := Shader.new()
var numbers: Array = []  # floating texts: {pos, text, col, size, t}
var feed: Array = []  # recent loot and unlock lines: [text, colour, seconds left]
var zone_t := 0.0
var quest_flash := 0.0
var level_t := 0.0
var unlock_text := ""
var bot: AdvBot = null
var path := ""
var saved_t := 0.0
var last_quest := -1
var won := false
static var blobs := {}


static func save_path(ch: String) -> String:
	return "user://%sadventure_%s.json" % ["test_" if OS.get_cmdline_user_args().has("--capture") else "", ch]


## Empty when there is no usable save.
static func read_save(ch: String) -> Dictionary:
	for f in [save_path(ch), save_path(ch) + ".bak"]:
		if FileAccess.file_exists(f):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(f))
			if d is Dictionary and d.has("lv"):
				return d
	return {}


func _init(main: Node, ch: String, fresh: bool, keep: Adv = null) -> void:
	g = main
	a = keep if keep != null else Adv.new(ch)
	path = save_path(ch)
	if not fresh and keep == null:
		a.from_dict(read_save(ch))
	last_quest = a.quest
	cold = a.stage == 1
	coals = a.stage == 2
	yaw = AdvStages.ALL[a.stage]["yaw"]
	mark_shader.code = MARK
	flags = Sim.new(ch, ch)
	vf.ch = ch
	vf.moves = a.moves
	_light()
	if cold:
		_shelves()
		_fridge()
		_plate()
	elif coals:
		_hearths()
		_night()
		_board()
		for q: Array in AdvStages.ALL[2]["vents"]:
			_vent(q)
	else:
		_ground()
		_far()
		_stove()
	_bridges()
	for q: Array in a.props:
		_prop(q)
	_camp()
	model = FighterModel.new(ch, false)
	model.turn_full = 1.5
	add_child(pivot)
	pivot.add_child(model)
	fx = Fx.new()
	add_child(fx)
	_arrow()
	cam.fov = 52
	cam.far = 260
	add_child(cam)


func _ready() -> void:
	cam.make_current()
	cam_at = Vector3(a.p.pos.x, 1.3, a.p.pos.y)
	zone_t = 3.0


func save() -> void:
	# write beside the old file first, so a crash cannot lose both
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		_say("เซฟไม่สำเร็จ!", Hud.RED)
		return
	f.store_string(JSON.stringify(a.to_dict()))
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".bak"))
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path))
	saved_t = 2.0


func _say(s: String, col: Color, secs := 5.0) -> void:
	feed.push_front([s, col, secs])
	if feed.size() > 6:
		feed.pop_back()


# ---------------------------------------------------------------- world

func _light() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.09, 0.09, 0.19) if coals else (Color(0.36, 0.5, 0.62) if cold else Color(0.62, 0.4, 0.3))
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.82, 1.0) if coals else (Color(0.82, 0.92, 1.0) if cold else Color(1.0, 0.92, 0.86))
	e.ambient_light_energy = 0.34
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.glow_enabled = true
	e.glow_intensity = 0.6
	e.glow_hdr_threshold = 1.5
	e.ssao_enabled = true
	e.ssao_intensity = 1.4
	e.fog_enabled = true
	e.fog_light_color = Color(0.13, 0.1, 0.18) if coals else (Color(0.36, 0.5, 0.62) if cold else Color(0.6, 0.38, 0.28))
	e.fog_density = 0.005
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.95, -0.6, 0)
	sun.light_energy = 0.95
	sun.light_color = Color(1.0, 0.82, 0.62) if coals else (Color(0.93, 0.97, 1.0) if cold else Color(1.0, 0.93, 0.8))
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)
	var back := DirectionalLight3D.new()
	back.rotation = Vector3(-0.4, 2.4, 0)
	back.light_energy = 0.35
	back.light_color = Color(0.7, 0.8, 1.0)
	add_child(back)


func _slab(n: String, m: Material, thick := 1.2) -> MeshInstance3D:
	var r: Array = a.land[n]
	return Kit.add(self, Kit.box(r[2] - r[0], thick, r[3] - r[1]), m, Vector3((r[0] + r[2]) * 0.5, -thick * 0.5, (r[1] + r[3]) * 0.5))


func _frame(n: String, m: Material, w := 0.35, h := 0.35) -> void:
	# a low rim, left open where bridges join
	var r: Array = a.land[n]
	var gates := []
	for d: Array in a.doors:
		if a.zones[mini(d[0], 3)] == n or (d[1] < 4 and a.zones[d[1]] == n):
			gates.append(a.land[d[4]])
	for side in 4:
		var along_x := side < 2
		var fixed: float = [r[1], r[3], r[0], r[2]][side]
		var from: float = r[0] if along_x else r[1]
		var to: float = r[2] if along_x else r[3]
		var cuts := []
		for q: Array in gates:
			var lo: float = q[1] if along_x else q[0]
			var hi: float = q[3] if along_x else q[2]
			if fixed > lo and fixed < hi:
				cuts.append([q[0] if along_x else q[1], q[2] if along_x else q[3]])
		var at := from
		for c: Array in cuts + [[to, to]]:
			if c[0] - at > 0.2:
				var mid: float = (at + c[0]) * 0.5
				var size := Kit.box(c[0] - at, h, w) if along_x else Kit.box(w, h, c[0] - at)
				Kit.add(self, size, m, Vector3(mid, h * 0.3, fixed) if along_x else Vector3(fixed, h * 0.3, mid))
			at = c[1]


func _ground() -> void:
	var wood := Kit.mat(Color(0.5, 0.27, 0.11), 0.75, 0.0)
	var wood2 := Kit.mat(Color(0.34, 0.17, 0.07), 0.75, 0.0)
	_slab("camp", wood)
	for i in 8:
		Kit.add(self, Kit.box(18, 0.02, 0.06), wood2, Vector3(0, 0.01, -7 + i * 2))
	_frame("camp", wood2)
	var tray := Kit.mat(Color(0.2, 0.3, 0.42), 0.6, 0.0)
	tray.metallic = 0.2
	_slab("flour", tray)
	_frame("flour", Kit.mat(Color(0.3, 0.38, 0.47), 0.4, 0.0), 0.5, 0.7)
	_slab("spice", Kit.mat(Color(0.5, 0.09, 0.07), 0.95, 0.0))
	var white := Kit.mat(Color(0.72, 0.62, 0.5), 0.95, 0.0)
	var r: Array = a.land["spice"]
	for i in 9:  # gingham cloth
		Kit.add(self, Kit.box(1.4, 0.02, r[3] - r[1]), white, Vector3(r[0] + 2.0 + i * 3.3, 0.005, (r[1] + r[3]) * 0.5))
		Kit.add(self, Kit.box(r[2] - r[0], 0.02, 1.4), white, Vector3((r[0] + r[2]) * 0.5, 0.012, r[1] + 2.0 + i * 3.3))
	_frame("spice", white, 0.3, 0.15)
	_slab("sink", Kit.mat(Color(0.13, 0.27, 0.22), 0.6, 0.0))
	_frame("sink", Kit.mat(Color(0.2, 0.34, 0.28), 0.6, 0.0))
	r = a.land["sink"]
	for i in 6:
		for j in 5:
			if (i + j) % 2 == 0:
				Kit.add(self, Kit.box(4.33, 0.02, 4.6), Kit.mat(Color(0.2, 0.36, 0.29), 0.5, 0.0), Vector3(r[0] + 2.17 + i * 4.33, 0.01, r[1] + 2.3 + j * 4.6))
	# flour drifts and spice dust
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var flour := Kit.mat(Color(0.5, 0.47, 0.44), 1.0, 0.0)
	for i in 34:
		var d := Kit.add(self, Kit.ball(1.0, 0.1), flour, Vector3(rng.randf_range(16.5, 41.5), 0.0, rng.randf_range(-13.5, 13.5)))
		d.scale = Vector3(rng.randf_range(0.8, 2.6), rng.randf_range(0.5, 1.4), rng.randf_range(0.8, 2.6))
	for i in 26:
		var c: Color = [Color(0.85, 0.35, 0.05), Color(0.35, 0.45, 0.1), Color(0.2, 0.12, 0.08)][i % 3]
		var d := Kit.add(self, Kit.ball(1.0, 0.1), Kit.mat(c, 1.0, 0.0), Vector3(rng.randf_range(51, 79), 0.0, rng.randf_range(-16, 12)))
		d.scale = Vector3.ONE * rng.randf_range(0.3, 0.9)


func _bridges() -> void:
	# chopsticks and skewers in the kitchen, popsicle sticks in the fridge; they drop in with the quests
	for n: String in ["br0", "br1", "br2", "br3"]:
		var q: Array = a.land[n]
		var b := Node3D.new()
		b.position = Vector3((q[0] + q[2]) * 0.5, 0, (q[1] + q[3]) * 0.5)
		add_child(b)
		var lx: float = q[2] - q[0]
		var lz: float = q[3] - q[1]
		var along_z := lz > lx
		var stick := Kit.mat(Color(0.62, 0.65, 0.7) if n == "br3" and not cold else Color(0.85, 0.62, 0.32), 0.55, 0.0)
		for i in 5:
			var off := -2.0 + i * 1.0
			var t := Kit.tube(0.46, 0.46, maxf(lx, lz) + 0.4, 10)
			Kit.add(b, t, stick, Vector3(off, -0.44, 0) if along_z else Vector3(0, -0.44, off), Vector3(PI / 2, 0, 0) if along_z else Vector3(0, 0, PI / 2))
		bridges[n] = b
		b.visible = a.open(n)


func _far() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	# the kitchen far below and behind
	Kit.add(self, Kit.box(400, 1, 400), Kit.mat(Color(0.5, 0.27, 0.2), 0.9, 0.0), Vector3(50, -14, 0))
	var tiles := [Kit.mat(Color(0.6, 0.45, 0.33), 0.6, 0.0), Kit.mat(Color(0.48, 0.28, 0.18), 0.6, 0.0)]
	for i in 15:
		for j in 4:
			Kit.add(self, Kit.box(13.4, 13.4, 1), tiles[(i + j) % 2], Vector3(-45 + i * 14, -7 + j * 14, -78))
	var cols := [Color(0.8, 0.15, 0.1), Color(0.95, 0.72, 0.15), Color(0.25, 0.5, 0.25), Color(0.3, 0.45, 0.7), Color(0.9, 0.88, 0.8)]
	for i in 26:  # jars and bottles standing around the counter
		var x := -30.0 + i * 6.2 + rng.randf_range(-1.5, 1.5)
		var z := -62.0 + rng.randf_range(-6, 4) if i % 2 == 0 else 34.0 + rng.randf_range(0, 14)
		if x > 45 and x < 85 and i % 2 == 0:
			z = -66.0
		var h := rng.randf_range(14, 30)
		var w := rng.randf_range(2.5, 4.5)
		var m := Kit.mat(cols[rng.randi() % 5], 0.35, 0.0)
		Kit.add(self, Kit.tube(w, w * 0.92, h), m, Vector3(x, -14 + h * 0.5, z))
		Kit.add(self, Kit.tube(w * 0.5, w * 0.45, 4), m, Vector3(x, -12 + h, z))
		Kit.add(self, Kit.tube(w * 0.6, w * 0.6, 2), Kit.mat(Color(0.95, 0.93, 0.88), 0.5, 0.0), Vector3(x, -9.5 + h, z))


func _prop(q: Array) -> void:
	var n := Node3D.new()
	n.position = Vector3(q[0], 0, q[1])
	n.rotation.y = q[0] * 1.7
	add_child(n)
	var r: float = q[2]
	match q[3]:
		"salt":
			Kit.add(n, Kit.tube(r, r * 0.8, 3.0, 8), Kit.mat(Color(0.93, 0.95, 0.97), 0.25), Vector3(0, 1.5, 0))
			Kit.add(n, Kit.ball(r * 0.85, 0.8), Kit.mat(Color(0.6, 0.63, 0.68), 0.3), Vector3(0, 3.0, 0))
		"garlic":
			for i in 5:
				var c := Kit.add(n, Kit.ball(r * 0.6, 1.3), Kit.mat(Color(0.97, 0.92, 0.88), 0.6), Vector3(cos(i * TAU / 5), 0, sin(i * TAU / 5)) * r * 0.45 + Vector3(0, r * 0.65, 0))
				c.rotation = Vector3(sin(i * TAU / 5) * -0.25, 0, cos(i * TAU / 5) * 0.25)
			Kit.add(n, Kit.tube(0.28, 0.12, 1.0), Kit.mat(Color(0.85, 0.75, 0.55), 0.7), Vector3(0, r * 1.5, 0))
		"mug":
			var m := Kit.mat(Color(0.2, 0.45, 0.65), 0.3)
			Kit.add(n, Kit.tube(r, r * 1.05, 2.4), m, Vector3(0, 1.2, 0))
			Kit.add(n, Kit.tube(r * 0.88, r * 0.88, 0.1), Kit.mat(Color(0.25, 0.1, 0.05), 0.2, 0.0), Vector3(0, 2.4, 0))
			var t := TorusMesh.new()
			t.inner_radius = 0.42
			t.outer_radius = 0.7
			Kit.add(n, t, m, Vector3(r + 0.1, 1.3, 0), Vector3(PI / 2, 0, 0))
		"egg":
			Kit.add(n, Kit.ball(r, 1.3), Kit.mat(Color(0.93, 0.76, 0.6), 0.5), Vector3(0, r * 1.1, 0), Vector3(0.2, 0, 0.15))
		"sack":
			Kit.add(n, Kit.blob(Vector3(r, 1.6, r), 0.25, 9), Kit.mat(Color(0.8, 0.66, 0.46), 0.95), Vector3(0, 1.3, 0))
			Kit.add(n, Kit.tube(0.4, 0.75, 0.8), Kit.mat(Color(0.75, 0.6, 0.4), 0.95), Vector3(0, 3.0, 0))
			Kit.add(n, Kit.tube(0.48, 0.48, 0.18), Kit.mat(Color(0.7, 0.1, 0.08), 0.8), Vector3(0, 2.7, 0))
		"bottle":
			var m := Kit.mat([Color(0.8, 0.1, 0.06), Color(0.95, 0.75, 0.1)][int(q[0]) % 2], 0.3)
			Kit.add(n, Kit.tube(r, r * 0.95, 4.0), m, Vector3(0, 2.0, 0))
			Kit.add(n, Kit.tube(r * 0.95, 0.35, 1.0), m, Vector3(0, 4.5, 0))
			Kit.add(n, Kit.tube(0.34, 0.12, 1.4), Kit.mat(Color(0.95, 0.93, 0.88), 0.4), Vector3(0, 5.6, 0))
			Kit.add(n, Kit.tube(r * 1.02, r * 1.0, 1.7), Kit.mat(Color(0.98, 0.95, 0.88), 0.7, 0.0), Vector3(0, 1.9, 0))
		"ice":
			var ic := Kit.mat(Color(0.42, 0.66, 0.85), 0.1)
			Kit.add(n, Kit.box(r * 1.5, r * 1.4, r * 1.5), ic, Vector3(0, r * 0.7, 0), Vector3(0, 0.3, 0.04))
			Kit.add(n, Kit.box(r * 0.9, r * 0.9, r * 0.9), ic, Vector3(r * 0.15, r * 1.75, 0), Vector3(0.1, 1.0, 0.1))
			Kit.add(n, Kit.box(r * 1.0, 0.04, r * 1.0), Kit.mat(Color(0.75, 0.85, 0.92), 0.9, 0.0), Vector3(r * 0.15, r * 2.21, 0), Vector3(0.1, 1.0, 0.1))
		"can":
			var m := Kit.mat([Color(0.75, 0.1, 0.1), Color(0.1, 0.45, 0.3)][int(absf(q[0])) % 2], 0.3)
			var tin := Kit.mat(Color(0.6, 0.64, 0.7), 0.3)
			Kit.add(n, Kit.tube(r, r, r * 2.6), m, Vector3(0, r * 1.5, 0))
			Kit.add(n, Kit.tube(r, r * 0.82, 0.25), tin, Vector3(0, r * 2.8 + 0.12, 0))
			Kit.add(n, Kit.tube(r * 0.82, r, 0.25), tin, Vector3(0, 0.12, 0))
			Kit.add(n, Kit.tube(r * 1.01, r * 1.01, r * 0.7), Kit.mat(Color(0.85, 0.84, 0.8), 0.4, 0.0), Vector3(0, r * 1.5, 0))
		"lemon":
			var m := Kit.mat(Color(0.88, 0.72, 0.1), 0.5)
			Kit.add(n, Kit.ball(r * 0.95, 1.2), m, Vector3(0, r * 0.9, 0), Vector3(0, 0, PI / 2 - 0.1))
			Kit.add(n, Kit.ball(r * 0.25), m, Vector3(r * 1.1, r * 0.95, 0))
		"broccoli":
			var stem := Kit.mat(Color(0.5, 0.62, 0.3), 0.8)
			var top := Kit.mat(Color(0.14, 0.38, 0.13), 0.95)
			Kit.add(n, Kit.tube(r * 0.55, r * 0.4, r * 1.7), stem, Vector3(0, r * 0.85, 0))
			for i in 7:
				var an := i * TAU / 6
				var c := Vector3(cos(an), 0, sin(an)) * r * (0.62 if i < 6 else 0.0)
				Kit.add(n, _blob("floret", Vector3(0.6, 0.55, 0.6), 0.45, 5), top, c + Vector3(0, r * (1.75 if i < 6 else 2.2), 0), Vector3(0, i, 0)).scale = Vector3.ONE * r * 1.05
		"milk":
			_carton(n, r * 1.35, r * 2.2, Color(0.15, 0.35, 0.65))
		"cheese":
			var w := PrismMesh.new()
			w.size = Vector3(r * 2.0, r * 1.9, r * 1.2)
			w.left_to_right = 0.1
			var m := Kit.mat(Color(0.9, 0.62, 0.12), 0.6)
			Kit.add(n, w, m, Vector3(0, r * 0.6, 0), Vector3(-PI / 2, 0, 0))
			for i in 4:
				Kit.add(n, Kit.ball(0.2, 0.3), Kit.mat(Color(0.6, 0.36, 0.05), 0.8, 0.0), Vector3(-0.5 + i * 0.28, r * 1.2, 0.5 - (i % 2) * 0.35))
		"corn":
			Kit.add(n, Kit.ball(r * 0.75, 2.0), Kit.mat(Color(0.9, 0.66, 0.12), 0.45), Vector3(0, r * 1.5, 0))
			for i in 8:
				for j in 5:
					var an := i * TAU / 8 + j * 0.39
					var w := sqrt(1.0 - pow((j - 2) * 0.3, 2)) * r * 0.74
					Kit.add(n, Kit.ball(0.2, 0.8), Kit.mat(Color(0.95, 0.74, 0.2), 0.4, 0.0), Vector3(cos(an) * w, r * 1.5 + (j - 2) * r * 0.45, sin(an) * w))
			for i in 4:
				Kit.add(n, Kit.tube(r * 0.45, 0.0, r * 1.7, 5), Kit.mat(Color(0.3, 0.5, 0.15), 0.8), Vector3(cos(i * PI / 2) * r * 0.55, r * 0.7, sin(i * PI / 2) * r * 0.55), Vector3(sin(i * PI / 2) * 0.35, 0, -cos(i * PI / 2) * 0.35))
		"sausage":
			var m := Kit.mat(Color(0.62, 0.2, 0.1), 0.3)
			for i in 3:
				var cap := CapsuleMesh.new()
				cap.radius = r * 0.42
				cap.height = r * 2.6
				Kit.add(n, cap, m, Vector3(0, r * 0.42 if i < 2 else r * 1.15, (i - 0.5) * r * 0.9 if i < 2 else 0.0), Vector3(0, 0, PI / 2))
		"brick":
			for i in 5:
				var bm := Kit.mat(Color(0.5, 0.2, 0.13).lightened((i % 3) * 0.06), 0.95)
				Kit.add(n, Kit.box(r * 1.5, r * 0.5, r * 0.72), bm, Vector3((i % 2) * 0.1, r * 0.25 + (i / 2) * r * 0.52, ((i % 2) - 0.5) * r * 0.78 if i < 4 else 0.0), Vector3(0, 0.12 * (i % 3), 0))
		"tomato":
			Kit.add(n, Kit.ball(r, 0.85), Kit.mat(Color(0.88, 0.12, 0.06), 0.25), Vector3(0, r * 0.8, 0))
			for i in 5:
				Kit.add(n, Kit.box(0.7, 0.05, 0.2), Kit.mat(Color(0.2, 0.45, 0.12), 0.7, 0.0), Vector3(cos(i * TAU / 5) * 0.35, r * 1.62, -sin(i * TAU / 5) * 0.35), Vector3(0, i * TAU / 5, -0.25))


func _camp() -> void:
	# a sauce bowl that heals
	Kit.add(self, Kit.tube(0.9, 1.5, 0.6), Kit.mat(Color(0.95, 0.92, 0.85), 0.3), Vector3(0, 0.3, 0))
	Kit.add(self, Kit.tube(1.3, 1.3, 0.05), Kit.glow(Color(0.95, 0.12, 0.05), 0.5), Vector3(0, 0.58, 0))
	hearth = OmniLight3D.new()
	hearth.position = Vector3(0, 1.8, 0)
	hearth.light_color = Color(1, 0.45, 0.2)
	hearth.omni_range = 7
	add_child(hearth)
	var l := Label3D.new()
	l.text = "ซอสพักแรม"
	l.font_size = 90
	l.outline_size = 24
	l.pixel_size = 0.0038
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Hud.GOLD
	l.position = Vector3(0, 1.0, 0)
	add_child(l)


func _stove() -> void:
	var c := Vector3(a.arena.x, 0, a.arena.y)
	var black := Kit.mat(Color(0.13, 0.13, 0.15), 0.5, 0.0)
	Kit.add(self, Kit.tube(Adv.ARENA_R + 0.5, Adv.ARENA_R + 0.3, 1.2, 48), black, c + Vector3(0, -0.6, 0))
	for i in 3:
		var t := TorusMesh.new()
		t.inner_radius = 4.0 + i * 5.0
		t.outer_radius = 4.35 + i * 5.0
		t.rings = 64
		var ring := Kit.add(self, t, Kit.glow(Color(1.0, 0.28, 0.06), 1.4 - i * 0.3), c + Vector3(0, 0.0, 0))
		ring.scale.y = 0.15
	var iron := Kit.mat(Color(0.3, 0.3, 0.33), 0.5, 0.0)
	for i in 24:
		if i == 12:
			continue  # the way in
		var an := i * TAU / 24
		Kit.add(self, Kit.tube(0.3, 0.2, 1.5, 8), iron, c + Vector3(cos(an), 0, sin(an)) * (Adv.ARENA_R + 0.1) + Vector3(0, 0.6, 0))
		if i % 3 == 0:
			var f := CPUParticles3D.new()
			f.mesh = Kit.ball(0.22)
			f.material_override = Kit.glow(Color(1.0, 0.45, 0.1), 2.0)
			f.amount = 12
			f.lifetime = 0.7
			f.direction = Vector3.UP
			f.spread = 12
			f.initial_velocity_min = 1.5
			f.initial_velocity_max = 3.0
			f.gravity = Vector3.ZERO
			var cu := Curve.new()
			cu.add_point(Vector2(0, 1))
			cu.add_point(Vector2(1, 0))
			f.scale_amount_curve = cu
			f.position = c + Vector3(cos(an), 0, sin(an)) * (Adv.ARENA_R + 0.1) + Vector3(0, 1.4, 0)
			add_child(f)


## A gabled milk carton.
func _carton(n: Node3D, w: float, h: float, col: Color) -> void:
	var white := Kit.mat(Color(0.8, 0.82, 0.82), 0.5)
	Kit.add(n, Kit.box(w, h, w), white, Vector3(0, h * 0.5, 0))
	var roof := PrismMesh.new()
	roof.size = Vector3(w, w * 0.55, w)
	Kit.add(n, roof, white, Vector3(0, h + w * 0.27, 0))
	Kit.add(n, Kit.box(0.1, w * 0.25, w), white, Vector3(0, h + w * 0.62, 0))
	Kit.add(n, Kit.box(w * 1.01, h * 0.16, w * 1.01), Kit.mat(col, 0.5, 0.0), Vector3(0, h * 0.1, 0))
	Kit.add(n, Kit.box(w * 1.01, h * 0.1, w * 1.01), Kit.mat(col, 0.5, 0.0), Vector3(0, h * 0.94, 0))


func _shelves() -> void:
	var tray := Kit.mat(Color(0.78, 0.6, 0.2), 0.55, 0.0)
	_slab("butter", tray)
	_frame("butter", Kit.mat(Color(0.45, 0.55, 0.62), 0.3, 0.0), 0.5, 0.5)
	for i in 5:
		Kit.add(self, Kit.box(17.4, 0.02, 0.08), Kit.mat(Color(0.62, 0.44, 0.12), 0.6, 0.0), Vector3(0, 0.01, -6 + i * 3))
	_slab("frost", Kit.mat(Color(0.32, 0.47, 0.6), 0.5, 0.0))
	_frame("frost", Kit.mat(Color(0.5, 0.64, 0.74), 0.35, 0.0), 0.5, 0.7)
	_slab("veg", Kit.mat(Color(0.2, 0.36, 0.25), 0.6, 0.0))
	_frame("veg", Kit.mat(Color(0.42, 0.6, 0.55), 0.25, 0.0), 0.6, 1.0)
	var r: Array = a.land["veg"]
	for i in 9:  # drawer ribs
		Kit.add(self, Kit.box(0.5, 0.02, r[3] - r[1]), Kit.mat(Color(0.25, 0.43, 0.3), 0.6, 0.0), Vector3(r[0] + 2.6 + i * 3.1, 0.01, (r[1] + r[3]) * 0.5))
	_slab("dairy", Kit.mat(Color(0.42, 0.45, 0.52), 0.6, 0.0))
	_frame("dairy", Kit.mat(Color(0.55, 0.6, 0.68), 0.35, 0.0), 0.5, 0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var snow := Kit.mat(Color(0.42, 0.52, 0.61), 1.0, 0.0)
	for i in 30:  # frost drifts
		var d := Kit.add(self, Kit.ball(1.0, 0.1), snow, Vector3(rng.randf_range(-18.5, 14.5), 0.0, rng.randf_range(-43.5, -16.5)))
		d.scale = Vector3(rng.randf_range(0.7, 2.2), rng.randf_range(0.5, 1.4), rng.randf_range(0.7, 2.2))
	for i in 24:  # crumbled leaves
		var d := Kit.add(self, Kit.box(0.7, 0.03, 0.4), Kit.mat(Color(0.3, 0.55, 0.16), 0.8, 0.0), Vector3(rng.randf_range(25.5, 52.5), 0.03, rng.randf_range(-44.5, -15.5)), Vector3(0, rng.randf() * TAU, 0))
		d.scale = Vector3.ONE * rng.randf_range(0.6, 1.5)
	for i in 9:  # spilt milk
		var d := Kit.add(self, Kit.tube(1.0, 1.0, 0.03, 28), Kit.mat(Color(0.66, 0.67, 0.64), 0.2, 0.0), Vector3(rng.randf_range(27, 51), 0.01, rng.randf_range(-4, 16)))
		d.scale = Vector3(rng.randf_range(0.8, 2.4), 1, rng.randf_range(0.8, 2.0))
	for q: Array in AdvStages.ALL[a.stage]["slicks"]:
		_ice_patch(self, q[2]).position = Vector3(q[0], 0.06, q[1])


func _ice_patch(parent: Node3D, r: float) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var m := Kit.mat(Color(0.35, 0.72, 0.95, 0.75), 0.04, 0.0)
	m.metallic = 0.3
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	Kit.add(n, Kit.tube(1.0, 1.0, 0.02, 36), m).scale = Vector3(r, 1, r)
	var line := Kit.mat(Color(0.8, 0.92, 1.0), 0.3, 0.0)
	for i in 5:  # scratches
		Kit.add(n, Kit.box(r * 0.45, 0.01, 0.06), line, Vector3(cos(i * 2.2) * r * 0.5, 0.02, sin(i * 2.2) * r * 0.5), Vector3(0, i * 0.4 + 0.5, 0))
	return n


func _fridge() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var wall := Kit.mat(Color(0.5, 0.6, 0.68), 0.5, 0.0)
	var rib := Kit.mat(Color(0.4, 0.5, 0.6), 0.5, 0.0)
	Kit.add(self, Kit.box(400, 1, 400), Kit.mat(Color(0.25, 0.37, 0.47), 0.6, 0.0), Vector3(40, -16, 0))
	Kit.add(self, Kit.box(260, 80, 1), wall, Vector3(40, 12, -72))
	for i in 24:
		Kit.add(self, Kit.box(1.2, 80, 1), rib, Vector3(-70 + i * 10, 12, -71.4))
	for x in [-52.0, 128.0]:
		Kit.add(self, Kit.box(1, 80, 200), wall, Vector3(x, 12, 0))
	var wire := Kit.mat(Color(0.65, 0.7, 0.76), 0.3, 0.0)
	for i in 3:  # shelves on the back wall
		Kit.add(self, Kit.box(250, 0.8, 14), wire, Vector3(40, -1 + i * 17, -64))
	var cols := [Color(0.7, 0.12, 0.1), Color(0.85, 0.6, 0.1), Color(0.15, 0.42, 0.22), Color(0.2, 0.35, 0.62), Color(0.5, 0.25, 0.5), Color(0.78, 0.76, 0.7)]
	for i in 40:  # food standing around
		var on_shelf := i % 2 == 0
		var x := -44.0 + i * 4.2 + rng.randf_range(-1, 1)
		var z := -63.0 if on_shelf else 34.0 + rng.randf_range(0, 12)
		var y := (-0.6 + (i / 2 % 2) * 17.0) if on_shelf else -16.0
		var h := rng.randf_range(8, 13) if on_shelf else rng.randf_range(15, 24)
		var w := rng.randf_range(1.8, 3.0)
		var m := Kit.mat(cols[rng.randi() % 6], 0.35, 0.0)
		match rng.randi() % 3:
			0:
				Kit.add(self, Kit.tube(w, w * 0.92, h), m, Vector3(x, y + h * 0.5, z))
				Kit.add(self, Kit.tube(w * 0.5, w * 0.4, 3), m, Vector3(x, y + h + 1.4, z))
			1:
				var n := Node3D.new()
				n.position = Vector3(x, y, z)
				n.rotation.y = rng.randf_range(-0.5, 0.5)
				add_child(n)
				_carton(n, w * 1.9, h * 0.8, cols[rng.randi() % 5])
			_:
				Kit.add(self, Kit.box(w * 2.0, h * 0.6, w * 2.0), m, Vector3(x, y + h * 0.3, z), Vector3(0, rng.randf() * 0.6, 0))
	# the light at the back, and snow in the air
	Kit.add(self, Kit.ball(4.0), Kit.glow(Color(1.0, 0.92, 0.7), 1.3), Vector3(20, 34, -68))
	var fall := CPUParticles3D.new()
	fall.name = "Snow"
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fall.mesh = Kit.ball(0.03)
	fall.material_override = Kit.glow(Color(0.8, 0.9, 1.0), 0.6)
	fall.amount = 160
	fall.lifetime = 5.0
	fall.preprocess = 5.0
	fall.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fall.emission_box_extents = Vector3(18, 0.5, 18)
	fall.direction = Vector3(0.3, -1, 0.1)
	fall.gravity = Vector3.ZERO
	fall.initial_velocity_min = 1.2
	fall.initial_velocity_max = 2.4
	add_child(fall)


func _plate() -> void:
	var c := Vector3(a.arena.x, 0, a.arena.y)
	Kit.add(self, Kit.tube(Adv.ARENA_R - 1.0, Adv.ARENA_R + 0.5, 1.2, 48), Kit.mat(Color(0.4, 0.46, 0.58), 0.35, 0.0), c + Vector3(0, -0.6, 0))
	for i in 3:
		var t := TorusMesh.new()
		t.inner_radius = 4.0 + i * 5.0
		t.outer_radius = 4.3 + i * 5.0
		t.rings = 64
		Kit.add(self, t, Kit.glow([Color(0.9, 0.35, 0.55), Color(0.25, 0.7, 1.0), Color(0.9, 0.35, 0.55)][i], 0.7), c).scale.y = 0.15
	var ice := Kit.mat(Color(0.45, 0.72, 0.9), 0.1, 0.03)
	for i in 24:
		if i == 12:
			continue  # the way in
		var an := i * TAU / 24
		var h := 1.4 + (i * 7 % 5) * 0.45
		Kit.add(self, Kit.tube(0.5, 0.0, h, 5), ice, c + Vector3(cos(an), 0, sin(an)) * (Adv.ARENA_R + 0.2) + Vector3(0, h * 0.5 - 0.1, 0), Vector3(sin(an) * 0.2, an, -cos(an) * 0.2))


func _flame(r: float, amount: int, height := 1.0) -> CPUParticles3D:
	var f := CPUParticles3D.new()
	f.mesh = Kit.ball(0.17, 1.7)
	f.material_override = Kit.glow(Color(1.0, 0.3, 0.04), 0.9)
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.amount = amount
	f.lifetime = 0.65
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	f.emission_sphere_radius = r
	f.direction = Vector3.UP
	f.spread = 8
	f.gravity = Vector3.ZERO
	f.initial_velocity_min = 2.0 * height
	f.initial_velocity_max = 4.5 * height
	var cu := Curve.new()
	cu.add_point(Vector2(0, 1))
	cu.add_point(Vector2(1, 0))
	f.scale_amount_curve = cu
	return f


func _hearths() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	# camp: a woven mat
	_slab("mat", Kit.mat(Color(0.5, 0.4, 0.2), 0.9, 0.0))
	for i in 9:
		Kit.add(self, Kit.box(18, 0.02, 0.5), Kit.mat(Color(0.6, 0.5, 0.28) if i % 2 else Color(0.42, 0.18, 0.12), 0.9, 0.0), Vector3(0, 0.01, -7.2 + i * 1.8))
	_frame("mat", Kit.mat(Color(0.42, 0.14, 0.1), 0.9, 0.0), 0.4, 0.12)
	# a bed of ash with lumps of charcoal glowing through
	_slab("coals", Kit.mat(Color(0.2, 0.18, 0.18), 1.0, 0.0))
	_frame("coals", Kit.mat(Color(0.42, 0.17, 0.1), 0.9, 0.0), 0.9, 0.9)
	var ash := Kit.mat(Color(0.32, 0.3, 0.3), 1.0, 0.0)
	var coal := Kit.mat(Color(0.09, 0.08, 0.09), 0.9, 0.0)
	var red := Kit.glow(Color(1.0, 0.24, 0.05), 0.9)
	var lump := _blob("lump", Vector3(0.5, 0.35, 0.45), 0.5, 21)
	for i in 26:
		var d := Kit.add(self, Kit.ball(1.0, 0.08), ash, Vector3(rng.randf_range(19.5, 48.5), 0.0, rng.randf_range(-16.5, 12.5)))
		d.scale = Vector3(rng.randf_range(0.8, 2.4), 0.6, rng.randf_range(0.8, 2.4))
	for i in 70:  # half buried, so nobody trips over them
		var q := Vector3(rng.randf_range(19, 49), -0.12, rng.randf_range(-17, 13))
		Kit.add(self, lump, red if i % 3 == 0 else coal, q, Vector3(0, rng.randf() * TAU, 0)).scale = Vector3.ONE * rng.randf_range(0.5, 1.1) * Vector3(1, 0.6, 1)
	# the grill: iron bars over a red glow
	_slab("grill", Kit.mat(Color(0.24, 0.09, 0.07), 0.9, 0.0))
	var iron := Kit.mat(Color(0.3, 0.31, 0.35), 0.45, 0.0)
	var r: Array = a.land["grill"]
	for i in 24:
		Kit.add(self, Kit.box(0.5, 0.05, r[3] - r[1]), iron, Vector3(r[0] + 0.8 + i * 1.5, 0.0, (r[1] + r[3]) * 0.5))
	for i in 5:
		Kit.add(self, Kit.box(r[2] - r[0], 0.06, 0.6), iron, Vector3((r[0] + r[2]) * 0.5, 0.0, r[1] + 3.0 + i * 7.0))
	_frame("grill", Kit.mat(Color(0.2, 0.2, 0.23), 0.5, 0.0), 0.6, 0.7)
	# a big dark pan with broth round the rim
	_slab("pan", Kit.mat(Color(0.3, 0.25, 0.19), 0.45, 0.0))
	_frame("pan", Kit.mat(Color(0.55, 0.42, 0.2), 0.35, 0.0), 0.8, 0.8)
	r = a.land["pan"]
	for i in 7:
		for j in 7:
			Kit.add(self, Kit.box(0.9, 0.03, 0.2), Kit.mat(Color(0.18, 0.14, 0.11), 0.6, 0.0), Vector3(r[0] + 2.5 + i * 3.5, 0.0, r[1] + 2.5 + j * 3.8), Vector3(0, PI / 4 if (i + j) % 2 else -PI / 4, 0))
	for i in 12:  # slices of meat and leaves
		var c := Color(0.72, 0.36, 0.3) if i % 2 else Color(0.25, 0.5, 0.18)
		Kit.add(self, Kit.box(1.5, 0.05, 0.7), Kit.mat(c, 0.6, 0.0), Vector3(rng.randf_range(62, 84), 0.03, rng.randf_range(-57, -33)), Vector3(0, rng.randf() * TAU, 0))


func _night() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	Kit.add(self, Kit.box(500, 1, 500), Kit.mat(Color(0.1, 0.13, 0.12), 1.0, 0.0), Vector3(30, -16, -20))
	# embers far below, so the edges read against the dark
	for i in 60:
		var q := Vector3(rng.randf_range(-45, 105), -15.4, rng.randf_range(-90, 45))
		Kit.add(self, Kit.ball(rng.randf_range(0.8, 2.6), 0.4), Kit.glow(Color(0.8, 0.2, 0.05), 0.5), q)
	var cols := [Color(0.35, 0.22, 0.08), Color(0.12, 0.3, 0.16), Color(0.45, 0.1, 0.08), Color(0.5, 0.42, 0.2)]
	for i in 34:  # bottles, stools and pots standing round the party
		var side := i % 3
		var q := Vector3(-40 + i * 4.4, -16, 32 + rng.randf_range(0, 14)) if side == 0 else (Vector3(-40 + i * 4.4, -16, -84 - rng.randf_range(0, 14)) if side == 1 else Vector3(104 + rng.randf_range(0, 14), -16, -90 + i * 3.6))
		var h := rng.randf_range(14, 28)
		var w := rng.randf_range(2.2, 4.2)
		var m := Kit.mat(cols[rng.randi() % 4], 0.3, 0.0)
		Kit.add(self, Kit.tube(w, w * 0.9, h), m, q + Vector3(0, h * 0.5, 0))
		Kit.add(self, Kit.tube(w * 0.9, w * 0.3, 4), m, q + Vector3(0, h + 2, 0))
		Kit.add(self, Kit.tube(w * 0.3, w * 0.3, 5), m, q + Vector3(0, h + 6, 0))
	# strings of party lights
	var bulbs := [Kit.glow(Color(1.0, 0.75, 0.3), 1.6), Kit.glow(Color(1.0, 0.35, 0.25), 1.5), Kit.glow(Color(0.4, 0.8, 1.0), 1.3)]
	for line in 5:
		for i in 26:
			var k := i / 25.0
			Kit.add(self, Kit.ball(0.55), bulbs[(i + line) % 3], Vector3(-50 + k * 165, 20.0 - sin(k * PI * 3.0) * sin(k * PI * 3.0) * 5.0, -78 + line * 27))
	# sparks drifting up around the player
	var up := _flame(18.0, 50)
	up.name = "Sparks"
	up.mesh = Kit.ball(0.035)
	up.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	up.emission_box_extents = Vector3(17, 0.4, 17)
	up.lifetime = 4.0
	up.preprocess = 4.0
	up.initial_velocity_min = 0.6
	up.initial_velocity_max = 1.6
	add_child(up)


## The chef's round chopping board, ringed with knives and forks.
func _board() -> void:
	var c := Vector3(a.arena.x, 0, a.arena.y)
	Kit.add(self, Kit.tube(Adv.ARENA_R + 0.2, Adv.ARENA_R + 0.5, 1.4, 48), Kit.mat(Color(0.42, 0.25, 0.12), 0.75, 0.0), c + Vector3(0, -0.7, 0))
	for i in 4:
		var t := TorusMesh.new()
		t.inner_radius = 3.6 + i * 4.0
		t.outer_radius = 3.85 + i * 4.0
		t.rings = 64
		Kit.add(self, t, Kit.mat(Color(0.28, 0.15, 0.07), 0.8, 0.0), c).scale.y = 0.12
	for i in 18:  # knife scars
		var an := i * 2.4
		Kit.add(self, Kit.box(1.6 + i % 3, 0.02, 0.07), Kit.mat(Color(0.22, 0.12, 0.06), 0.9, 0.0), c + Vector3(cos(an), 0, sin(an)) * (3.0 + i * 0.7) + Vector3(0, 0.01, 0), Vector3(0, i * 1.3, 0))
	var steel := Kit.mat(Color(0.68, 0.7, 0.75), 0.25, 0.03)
	var grip := Kit.mat(Color(0.3, 0.12, 0.07), 0.6, 0.03)
	for i in 24:
		if i == 0:
			continue  # the way in
		var n := Node3D.new()
		var an := i * TAU / 24
		n.position = c + Vector3(cos(an), 0, sin(an)) * (Adv.ARENA_R + 0.1)
		n.rotation.y = -an
		add_child(n)
		if i % 4 == 2:  # torches
			Kit.add(n, Kit.tube(0.16, 0.2, 2.2), grip, Vector3(0, 1.0, 0))
			var f := _flame(0.12, 12, 0.7)
			f.position.y = 2.2
			n.add_child(f)
		elif i % 2 == 0:
			Kit.add(n, Kit.box(0.08, 1.7, 0.5), steel, Vector3(0, 0.8, 0))
			Kit.add(n, Kit.box(0.2, 0.9, 0.3), grip, Vector3(0, 2.0, 0))
		else:
			Kit.add(n, Kit.box(0.1, 1.4, 0.12), steel, Vector3(0, 0.6, 0))
			for k in 3:
				Kit.add(n, Kit.box(0.08, 0.7, 0.08), steel, Vector3(0, 1.6, (k - 1) * 0.18))


func _vent(q: Array) -> void:
	var n := Node3D.new()
	n.position = Vector3(q[0], 0.04, q[1])
	add_child(n)
	Kit.add(n, Kit.tube(q[2], q[2], 0.03, 32), Kit.mat(Color(0.06, 0.05, 0.05), 0.8, 0.0))
	var hot := Kit.glow(Color(1.0, 0.25, 0.05), 0.2)
	for i in 5:
		var z := (i - 2) * float(q[2]) * 0.36
		Kit.add(n, Kit.box(sqrt(maxf(0.1, q[2] * q[2] - z * z)) * 1.85, 0.05, 0.22), hot, Vector3(0, 0.03, z))
	var f := _flame(float(q[2]) * 0.62, 46, 1.2)
	f.emitting = false
	n.add_child(f)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.4, 0.1)
	l.omni_range = 8
	l.position.y = 1.5
	n.add_child(l)
	vents.append([q, hot, f, l])


func _make_portal(to: int) -> Node3D:
	var n := Node3D.new()
	var col: Color = [Color(1.0, 0.7, 0.25), Color(0.3, 0.75, 1.0), Color(1.0, 0.3, 0.15)][to]
	var t := TorusMesh.new()
	t.inner_radius = 1.25
	t.outer_radius = 1.45
	Kit.add(n, t, Kit.glow(col, 1.5), Vector3(0, 0.08, 0))
	var beam := StandardMaterial3D.new()
	beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.albedo_color = Color(col, 0.22)
	var tube := Kit.tube(1.25, 1.25, 3.4, 28)
	tube.cap_top = false
	tube.cap_bottom = false
	Kit.add(n, tube, beam, Vector3(0, 1.7, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var up := CPUParticles3D.new()
	up.mesh = Kit.box(0.08, 0.3, 0.08)
	up.material_override = Kit.glow(col, 2.0)
	up.amount = 14
	up.lifetime = 1.3
	up.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	up.emission_sphere_radius = 1.0
	up.direction = Vector3.UP
	up.spread = 0
	up.gravity = Vector3.ZERO
	up.initial_velocity_min = 1.5
	up.initial_velocity_max = 3.0
	n.add_child(up)
	var l := Label3D.new()
	l.text = "ไปด่าน %d\n%s" % [to + 1, AdvStages.ALL[to]["name"]]
	l.font_size = 80
	l.outline_size = 24
	l.pixel_size = 0.005
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = col.lightened(0.5)
	l.position = Vector3(0, 3.9, 0)
	n.add_child(l)
	return n


func _arrow() -> void:
	var m := Kit.glow(Color(1, 0.8, 0.2), 1.2)
	Kit.add(arrow, Kit.box(0.5, 0.05, 0.16), m, Vector3(0.0, 0, 0))
	Kit.add(arrow, Kit.tube(0.3, 0.0, 0.45, 3), m, Vector3(0.45, 0, 0), Vector3(0, 0, -PI / 2)).scale.z = 0.25
	add_child(arrow)


# ---------------------------------------------------------------- monsters

func _blob(key: String, size: Vector3, lump: float, s: int) -> Mesh:
	if not blobs.has(key):
		blobs[key] = Kit.blob(size, lump, s)
	return blobs[key]


func _eyes(n: Node3D, x: float, y: float, gap: float, r: float, angry := true) -> void:
	var white := Kit.mat(Color.WHITE, 0.3, 0.0)
	var dark := Kit.mat(Color(0.06, 0.02, 0.02), 0.3, 0.0)
	for s in [-1.0, 1.0]:
		Kit.add(n, Kit.ball(r), white, Vector3(x, y, s * gap))
		Kit.add(n, Kit.ball(r * 0.5), dark, Vector3(x + r * 0.72, y - r * 0.1, s * gap * 0.93))
		if angry:
			Kit.add(n, Kit.box(r * 0.5, r * 0.4, r * 2.2), dark, Vector3(x + r * 0.5, y + r * 1.0, s * gap), Vector3(s * -0.45, 0, 0))


func _make(m: Adv.Mob) -> Dictionary:
	var root := Node3D.new()
	var b := Node3D.new()
	root.add_child(b)
	add_child(root)
	var feet := []
	match m.kind:
		"dough", "giant":
			var k := 1.0 if m.kind == "dough" else 2.35
			var skin := Kit.mat(Color(0.88, 0.7, 0.45) if m.kind == "dough" else Color(0.72, 0.48, 0.26), 0.8)
			Kit.add(b, _blob("dough", Vector3(0.6, 0.55, 0.6), 0.3, 12), skin, Vector3(0, 0.55 * k, 0)).scale = Vector3.ONE * k
			_eyes(b, 0.5 * k, 0.72 * k, 0.2 * k, 0.12 * k)
			Kit.add(b, Kit.ball(0.12 * k, 0.6), Kit.mat(Color(0.35, 0.08, 0.06), 0.6, 0.0), Vector3(0.55 * k, 0.42 * k, 0))
			for s in [-1.0, 1.0]:
				feet.append(Kit.add(b, Kit.ball(0.17 * k, 0.7), skin, Vector3(0.05, 0.1 * k, s * 0.28 * k)))
				Kit.add(b, Kit.ball(0.16 * k), skin, Vector3(0.18 * k, 0.5 * k, s * 0.62 * k))
			if m.kind == "giant":  # a rolling pin through the head
				var w := Kit.mat(Color(0.75, 0.45, 0.2), 0.6)
				Kit.add(b, Kit.tube(0.34, 0.34, 2.4), w, Vector3(-0.1, 2.75, 0), Vector3(PI / 2, 0, 0))
				Kit.add(b, Kit.tube(0.14, 0.14, 3.5), Kit.mat(Color(0.8, 0.12, 0.08), 0.4), Vector3(-0.1, 2.75, 0), Vector3(PI / 2, 0, 0))
		"chilli":
			var red := Kit.mat(Color(0.86, 0.07, 0.04), 0.2)
			var green := Kit.mat(Color(0.2, 0.5, 0.1), 0.5)
			Kit.add(b, Kit.ball(0.44, 1.1), red, Vector3(0, 1.15, 0))
			Kit.add(b, Kit.tube(0.3, 0.43, 0.6), red, Vector3(0.0, 0.8, 0))
			Kit.add(b, Kit.tube(0.04, 0.3, 0.5), red, Vector3(-0.06, 0.32, 0), Vector3(0, 0, -0.25))
			Kit.add(b, Kit.tube(0.36, 0.2, 0.2, 6), green, Vector3(0, 1.58, 0))
			Kit.add(b, Kit.tube(0.08, 0.06, 0.45), green, Vector3(-0.06, 1.85, 0), Vector3(0, 0, 0.35))
			_eyes(b, 0.36, 1.2, 0.17, 0.12)
			for s in [-1.0, 1.0]:
				feet.append(Kit.add(b, Kit.ball(0.15, 0.7), Kit.mat(Color(0.95, 0.9, 0.85), 0.5), Vector3(0.05, 0.1, s * 0.22)))
				Kit.add(b, Kit.ball(0.12), green, Vector3(0.15, 0.85, s * 0.5))
		"ice":
			var ic := Kit.mat(Color(0.35, 0.62, 0.9), 0.1)
			Kit.add(b, Kit.box(0.85, 0.85, 0.85), ic, Vector3(0, 0.62, 0))
			Kit.add(b, Kit.box(0.88, 0.12, 0.88), Kit.mat(Color(0.75, 0.84, 0.9), 0.9, 0.0), Vector3(0, 1.04, 0))
			_eyes(b, 0.42, 0.72, 0.19, 0.12)
			Kit.add(b, Kit.box(0.04, 0.08, 0.3), Kit.mat(Color(0.05, 0.1, 0.25), 0.5, 0.0), Vector3(0.44, 0.42, 0))
			for s in [-1.0, 1.0]:
				feet.append(Kit.add(b, Kit.box(0.34, 0.2, 0.26), Kit.mat(Color(0.16, 0.32, 0.6), 0.4), Vector3(0.05, 0.1, s * 0.25)))
			# the frozen crust: spikes that fly off when a heavy blow cracks it
			var crust := Node3D.new()
			crust.name = "Crust"
			b.add_child(crust)
			var cm := Kit.mat(Color(0.7, 0.9, 1.0, 0.38), 0.05, 0.0)
			cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			Kit.add(crust, Kit.box(1.12, 1.1, 1.12), cm, Vector3(0, 0.66, 0))
			var sp := Kit.mat(Color(0.75, 0.92, 1.0), 0.1)
			for i in 6:
				var an := i * TAU / 6 + 0.5
				Kit.add(crust, Kit.tube(0.16, 0.0, 0.5, 5), sp, Vector3(cos(an) * 0.42, 1.36, sin(an) * 0.42), Vector3(sin(an) * 0.5, 0, -cos(an) * 0.5))
		"pea":
			var gr := Kit.mat(Color(0.32, 0.62, 0.14), 0.35)
			Kit.add(b, Kit.ball(0.46), gr, Vector3(0, 0.62, 0))
			Kit.add(b, Kit.tube(0.14, 0.2, 0.34, 12), gr, Vector3(0.5, 0.5, 0), Vector3(0, 0, -PI / 2))
			Kit.add(b, Kit.tube(0.13, 0.13, 0.02, 12), Kit.mat(Color(0.05, 0.15, 0.04), 0.8, 0.0), Vector3(0.68, 0.5, 0), Vector3(0, 0, -PI / 2))
			_eyes(b, 0.34, 0.85, 0.17, 0.12)
			for i in 3:  # frost cap and leaf
				Kit.add(b, Kit.ball(0.2, 0.5), Kit.mat(Color(0.72, 0.85, 0.92), 0.9, 0.0), Vector3(-0.08 + cos(i * 2.1) * 0.15, 1.04, sin(i * 2.1) * 0.15))
			Kit.add(b, Kit.tube(0.05, 0.03, 0.4), Kit.mat(Color(0.2, 0.42, 0.1), 0.6), Vector3(-0.1, 1.25, 0), Vector3(0, 0, 0.5))
			for s in [-1.0, 1.0]:
				feet.append(Kit.add(b, Kit.ball(0.15, 0.7), Kit.mat(Color(0.2, 0.42, 0.1), 0.5), Vector3(0.05, 0.1, s * 0.22)))
		"coal":
			var ck := Kit.mat(Color(0.12, 0.1, 0.11), 0.9)
			Kit.add(b, _blob("ember", Vector3(0.44, 0.42, 0.44), 0.1, 4), Kit.glow(Color(1.0, 0.27, 0.05), 1.3), Vector3(0, 0.55, 0))
			for i in 9:  # chunks with the glow showing between them
				var an := i * 2.4
				var hy := 0.28 + i * 0.07
				var w := sqrt(maxf(0.05, 0.2 - pow(hy - 0.55, 2)))
				Kit.add(b, _blob("chunk", Vector3(0.24, 0.2, 0.22), 0.5, 14), ck, Vector3(cos(an) * w, hy, sin(an) * w), Vector3(i, an, i * 0.5))
			_eyes(b, 0.46, 0.68, 0.17, 0.12)
			Kit.add(b, Kit.tube(0.05, 0.04, 0.4), Kit.mat(Color(0.75, 0.62, 0.4), 0.9), Vector3(-0.05, 1.12, 0), Vector3(0, 0, 0.3))
			var fz := _flame(0.04, 8, 0.5)
			fz.name = "Fuse"
			fz.position = Vector3(-0.12, 1.32, 0)
			fz.mesh = Kit.ball(0.07, 1.5)
			fz.local_coords = true
			b.add_child(fz)
			for s in [-1.0, 1.0]:
				feet.append(Kit.add(b, Kit.ball(0.15, 0.7), ck, Vector3(0.05, 0.1, s * 0.22)))
		"skewer":
			var wood := Kit.mat(Color(0.78, 0.6, 0.34), 0.7)
			Kit.add(b, Kit.tube(0.07, 0.07, 2.0), wood, Vector3(0, 1.05, 0))
			Kit.add(b, Kit.tube(0.08, 0.0, 0.45), Kit.mat(Color(0.85, 0.85, 0.9), 0.3), Vector3(0, 2.25, 0))
			for i in 3:
				Kit.add(b, _blob("meatball", Vector3(0.4, 0.33, 0.4), 0.2, 17), Kit.mat([Color(0.55, 0.28, 0.13), Color(0.66, 0.36, 0.16), Color(0.55, 0.28, 0.13)][i], 0.35), Vector3(0, 0.5 + i * 0.56, 0), Vector3(0, i * 1.3, 0))
			_eyes(b, 0.36, 1.14, 0.17, 0.12)
			for s in [-1.0, 1.0]:
				feet.append(Kit.add(b, Kit.ball(0.14, 0.7), Kit.mat(Color(0.4, 0.18, 0.08), 0.5), Vector3(0.05, 0.1, s * 0.2)))
				Kit.add(b, Kit.ball(0.12), Kit.mat(Color(0.2, 0.5, 0.15), 0.5), Vector3(0.1, 0.85, s * 0.5))
		"moo":
			var clay := Kit.mat(Color(0.62, 0.3, 0.16), 0.85, 0.04)
			var brass := Kit.mat(Color(0.75, 0.6, 0.3), 0.3, 0.04)
			brass.metallic = 0.4
			Kit.add(b, Kit.tube(0.85, 1.3, 1.3, 24), clay, Vector3(0, 0.9, 0))
			Kit.add(b, Kit.tube(1.75, 1.85, 0.25, 28), brass, Vector3(0, 1.65, 0))
			Kit.add(b, Kit.tube(1.6, 1.6, 0.06, 28), Kit.mat(Color(0.6, 0.35, 0.12), 0.1, 0.0), Vector3(0, 1.77, 0))
			Kit.add(b, Kit.ball(1.15, 0.75), brass, Vector3(0, 1.75, 0))
			for i in 8:  # pork on the dome
				var an := i * TAU / 8
				Kit.add(b, Kit.box(0.62, 0.09, 0.36), Kit.mat(Color(0.8, 0.42, 0.36) if i % 2 else Color(0.62, 0.3, 0.16), 0.5), Vector3(cos(an) * 0.72, 2.32, sin(an) * 0.72), Vector3(0, -an, -0.62))
			Kit.add(b, Kit.ball(0.2), Kit.mat(Color(0.95, 0.92, 0.8), 0.5), Vector3(0, 2.68, 0))
			_eyes(b, 1.1, 1.22, 0.42, 0.26)
			Kit.add(b, Kit.box(0.1, 0.26, 0.9), Kit.glow(Color(1.0, 0.35, 0.05), 1.3), Vector3(1.0, 0.68, 0))
			for s in [-1.0, 1.0]:
				feet.append(Kit.add(b, Kit.ball(0.36, 0.7), clay, Vector3(0.1, 0.2, s * 0.55)))
				var t := TorusMesh.new()
				t.inner_radius = 0.2
				t.outer_radius = 0.34
				Kit.add(b, t, brass, Vector3(0, 1.65, s * 1.95), Vector3(0, 0, PI / 2))
			var smoke := _flame(0.7, 10, 0.4)
			smoke.position.y = 2.5
			b.add_child(smoke)
		"chef":
			var skin := Kit.mat(Color(0.85, 0.55, 0.36), 0.6, 0.05)
			var coat := Kit.mat(Color(0.78, 0.76, 0.73), 0.75, 0.05)
			var apron := Kit.mat(Color(0.7, 0.1, 0.07), 0.7, 0.0)
			Kit.add(b, Kit.blob(Vector3(1.55, 1.45, 1.6), 0.04, 30), coat, Vector3(0, 1.75, 0))
			Kit.add(b, Kit.ball(1.5, 0.95), apron, Vector3(0.26, 1.5, 0)).scale = Vector3(1.0, 1.0, 0.8)
			for i in 3:
				for s in [-1.0, 1.0]:
					Kit.add(b, Kit.ball(0.1), Kit.mat(Color(0.85, 0.65, 0.2), 0.3, 0.0), Vector3(1.42 - absf(i - 1) * 0.1, 2.05 + i * 0.22, s * 0.24))
			Kit.add(b, Kit.tube(0.75, 0.62, 0.3), Kit.mat(Color(0.85, 0.65, 0.12), 0.6, 0.03), Vector3(0.1, 2.95, 0))
			Kit.add(b, Kit.ball(0.95, 0.9), skin, Vector3(0.1, 3.5, 0))
			_eyes(b, 0.88, 3.72, 0.34, 0.23)
			Kit.add(b, Kit.ball(0.24), Kit.mat(Color(0.9, 0.42, 0.3), 0.5), Vector3(1.08, 3.42, 0))
			for s in [-1.0, 1.0]:  # moustache
				var cap := CapsuleMesh.new()
				cap.radius = 0.14
				cap.height = 0.75
				Kit.add(b, cap, Kit.mat(Color(0.12, 0.06, 0.04), 0.7), Vector3(1.0, 3.17, s * 0.3), Vector3(PI / 2 + s * 0.45, 0, 0))
			Kit.add(b, Kit.box(0.1, 0.16, 0.5), Kit.mat(Color(0.3, 0.05, 0.05), 0.6, 0.0), Vector3(0.95, 2.95, 0))
			Kit.add(b, Kit.tube(0.82, 0.86, 0.7), coat, Vector3(0, 4.35, 0))  # the hat
			for i in 6:
				var an := i * TAU / 6
				Kit.add(b, Kit.ball(0.55), coat, Vector3(cos(an) * 0.6, 4.95, sin(an) * 0.6))
			Kit.add(b, Kit.ball(0.6), coat, Vector3(0, 5.2, 0))
			for s in [-1.0, 1.0]:
				feet.append(Kit.add(b, Kit.ball(0.5, 0.7), Kit.mat(Color(0.1, 0.09, 0.1), 0.4), Vector3(0.15, 0.32, s * 0.7)))
			Kit.add(b, Kit.ball(0.45, 1.3), coat, Vector3(0.25, 2.2, -1.6), Vector3(0.6, 0, 0))
			Kit.add(b, Kit.ball(0.38), skin, Vector3(0.55, 1.65, -1.85))
			var arm := Node3D.new()  # the spatula arm swings from the shoulder
			arm.name = "Arm"
			arm.position = Vector3(0.1, 2.5, 1.45)
			b.add_child(arm)
			var steel := Kit.mat(Color(0.62, 0.65, 0.72), 0.25, 0.04)
			steel.metallic = 0.4
			Kit.add(arm, Kit.ball(0.42, 1.4), coat, Vector3(0.4, 0, 0.2), Vector3(0, 0, PI / 2))
			Kit.add(arm, Kit.ball(0.4), skin, Vector3(1.0, 0, 0.25))
			Kit.add(arm, Kit.tube(0.13, 0.13, 2.4), Kit.mat(Color(0.35, 0.16, 0.08), 0.6, 0.04), Vector3(1.7, 0, 0.25), Vector3(0, 0, PI / 2))
			Kit.add(arm, Kit.box(1.7, 0.1, 1.5), steel, Vector3(3.6, 0, 0.25))
			for i in 3:
				Kit.add(arm, Kit.box(1.1, 0.12, 0.14), Kit.mat(Color(0.1, 0.1, 0.12), 0.6, 0.0), Vector3(3.7, 0, 0.25 + (i - 1) * 0.42))
		"milk":
			_carton(b, 1.9, 2.4, Color(0.3, 0.5, 0.2))
			_eyes(b, 0.98, 1.65, 0.4, 0.26)
			Kit.add(b, Kit.box(0.08, 0.34, 0.9), Kit.mat(Color(0.25, 0.08, 0.1), 0.6, 0.0), Vector3(0.96, 0.98, 0))
			var goo := Kit.mat(Color(0.62, 0.72, 0.32), 0.3)
			for i in 5:  # sour drips
				Kit.add(b, Kit.ball(0.2, 1.3 + (i % 3) * 0.6), goo, Vector3(0.9, 2.3 - (i % 3) * 0.12, -0.75 + i * 0.37))
			for s in [-1.0, 1.0]:
				feet.append(Kit.add(b, Kit.ball(0.36, 0.7), Kit.mat(Color(0.3, 0.5, 0.2), 0.5), Vector3(0.1, 0.2, s * 0.5)))
				Kit.add(b, Kit.ball(0.32), goo, Vector3(0.2, 1.1, s * 1.15))
		"icecream":
			var cup := Kit.mat(Color(0.78, 0.5, 0.2), 0.7, 0.05)
			Kit.add(b, Kit.tube(1.0, 1.75, 1.5, 24), cup, Vector3(0, 1.0, 0))
			Kit.add(b, Kit.tube(1.85, 1.85, 0.22, 24), cup, Vector3(0, 1.75, 0))
			for i in 12:  # waffle ribs
				var an := i * TAU / 12
				Kit.add(b, Kit.box(0.08, 1.5, 0.12), Kit.mat(Color(0.55, 0.32, 0.1), 0.8, 0.0), Vector3(cos(an) * 1.4, 1.0, sin(an) * 1.4), Vector3(0, -an, 0) + Vector3(0, 0, -0.46))
			Kit.add(b, _blob("scoop", Vector3(1.6, 1.35, 1.6), 0.18, 3), Kit.mat(Color(0.85, 0.42, 0.55), 0.55, 0.05), Vector3(0, 2.55, 0))
			Kit.add(b, _blob("scoop2", Vector3(1.05, 0.95, 1.05), 0.18, 6), Kit.mat(Color(0.5, 0.78, 0.66), 0.55, 0.05), Vector3(-0.1, 3.85, 0))
			var choc := Kit.mat(Color(0.25, 0.11, 0.06), 0.15)
			Kit.add(b, Kit.ball(0.85, 0.5), choc, Vector3(-0.1, 4.5, 0))
			for i in 7:
				var an := i * TAU / 7
				Kit.add(b, Kit.ball(0.17, 1.6 + (i % 3) * 0.7), choc, Vector3(-0.1 + cos(an) * 0.85, 4.25, sin(an) * 0.85))
			Kit.add(b, Kit.ball(0.32), Kit.mat(Color(0.85, 0.05, 0.08), 0.1), Vector3(-0.1, 5.1, 0))
			Kit.add(b, Kit.tube(0.2, 0.2, 2.2), Kit.mat(Color(0.7, 0.42, 0.18), 0.6), Vector3(-0.7, 4.9, 0.5), Vector3(0.4, 0, 0.3))
			_eyes(b, 1.45, 2.75, 0.55, 0.36)
			Kit.add(b, Kit.box(0.2, 0.42, 1.3), Kit.mat(Color(0.3, 0.05, 0.12), 0.5, 0.0), Vector3(1.55, 2.05, 0))
			for i in 4:
				Kit.add(b, Kit.tube(0.15, 0.0, 0.34, 4), Kit.mat(Color(0.8, 0.93, 1.0), 0.2, 0.0), Vector3(1.68, 2.12, -0.48 + i * 0.32), Vector3(PI, 0, 0))
			for s in [-1.0, 1.0]:
				feet.append(Kit.add(b, Kit.ball(0.48, 0.7), cup, Vector3(0.1, 0.3, s * 0.75)))
				Kit.add(b, Kit.ball(0.5), Kit.mat(Color(0.85, 0.42, 0.55), 0.55, 0.04), Vector3(0.3, 2.0, s * 1.95))
		"boss":
			var steel := Kit.mat(Color(0.35, 0.4, 0.48), 0.35, 0.05)
			steel.metallic = 0.5
			var trim := Kit.mat(Color(0.8, 0.12, 0.07), 0.35, 0.05)
			Kit.add(b, Kit.tube(1.5, 1.85, 2.4, 32), steel, Vector3(0, 1.8, 0))
			Kit.add(b, Kit.tube(1.98, 1.98, 0.28, 32), trim, Vector3(0, 3.0, 0))
			Kit.add(b, Kit.tube(1.72, 1.72, 0.1, 32), Kit.glow(Color(1.0, 0.5, 0.08), 1.6), Vector3(0, 3.12, 0))
			var fry := Kit.mat(Color(1.0, 0.78, 0.25), 0.6, 0.03)
			for i in 7:
				Kit.add(b, Kit.box(0.26, 1.3, 0.26), fry, Vector3(cos(i * 0.9) * 1.0, 3.45, sin(i * 0.9) * 1.0), Vector3(sin(i * 2.0) * 0.35, i, cos(i * 1.4) * 0.35))
			for s in [-1.0, 1.0]:
				var t := TorusMesh.new()
				t.inner_radius = 0.3
				t.outer_radius = 0.52
				Kit.add(b, t, trim, Vector3(0, 2.4, s * 2.05), Vector3(0, 0, PI / 2))
				feet.append(Kit.add(b, Kit.ball(0.5, 0.7), trim, Vector3(0.1, 0.32, s * 0.85)))
				Kit.add(b, Kit.tube(0.2, 0.2, 0.5), steel, Vector3(0, 0.6, s * 0.8))
			_eyes(b, 1.62, 2.25, 0.55, 0.34)
			Kit.add(b, Kit.box(0.3, 0.5, 1.7), Kit.glow(Color(1.0, 0.35, 0.05), 1.3), Vector3(1.55, 1.35, 0))
			for i in 5:
				for up in 2:
					Kit.add(b, Kit.tube(0.15, 0.0, 0.26, 4), Kit.mat(Color(0.97, 0.94, 0.85), 0.4, 0.0), Vector3(1.72, 1.5 if up else 1.2, -0.64 + i * 0.32), Vector3(PI if up else 0.0, 0, 0))
			var steam := CPUParticles3D.new()
			steam.mesh = Kit.ball(0.2)
			var sm := Kit.mat(Color(1, 0.95, 0.9, 0.13), 1.0, 0.0)
			sm.rim_enabled = false
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			steam.material_override = sm
			steam.amount = 16
			steam.lifetime = 1.4
			steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			steam.emission_sphere_radius = 1.1
			steam.direction = Vector3.UP
			steam.gravity = Vector3(0, 1.0, 0)
			steam.initial_velocity_max = 1.5
			steam.position = Vector3(0, 3.4, 0)
			b.add_child(steam)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(1, 1, 1, 0)
	var parts := b.find_children("*", "MeshInstance3D", true, false)
	var crust_node: Node3D = b.get_node_or_null("Crust")
	root.rotation.y = atan2(-m.dir.y, m.dir.x)
	return {"node": root, "body": b, "mob": m, "glow": glow, "parts": parts, "feet": feet, "flash": 0.0, "squash": 0.0, "lit": false, "crust": crust_node, "arm": b.get_node_or_null("Arm"), "fuse": b.get_node_or_null("Fuse")}


func _show_mob(e: Dictionary, dt: float) -> void:
	var m: Adv.Mob = e["mob"]
	var root: Node3D = e["node"]
	var b: Node3D = e["body"]
	root.position = Vector3(m.pos.x, m.y, m.pos.y)
	root.rotation.y = lerp_angle(root.rotation.y, atan2(-m.dir.y, m.dir.x), 1.0 - exp(-dt * 14.0))
	var near := m.pos.distance_to(a.p.pos) < 60.0
	root.visible = near
	if not near:
		return
	e["flash"] = maxf(0.0, e["flash"] - dt * 6.0)
	e["squash"] = lerpf(e["squash"], 0.0, 1.0 - exp(-dt * 10.0))
	if e["crust"] != null:
		e["crust"].visible = m.shell
	var tilt := 0.0
	var roll := 0.0
	var up := 0.0
	var sy := 1.0 + sin(clock * 5.0 + m.id) * 0.035
	var walk := sin(clock * 12.0 + m.id)
	var warm := 0.0
	var spin := 0.0
	var arm := 0.9  # the chef's spatula: up is positive
	match m.state:
		"chase", "idle":
			up = absf(walk) * (0.1 if m.max_poise == 0.0 else 0.07)
		"wind":
			var k := clampf(float(m.t) / maxf(1, m.dur), 0, 1)
			sy = 1.0 - k * 0.3
			tilt = -0.25 * k
			warm = 0.25 + 0.3 * sin(m.t * 0.6)
			arm = lerpf(0.9, 2.3, k)
			if m.kind == "coal":  # swells until it bursts
				sy = 1.0 + k * 0.45
				tilt = sin(m.t * 1.3) * 0.12 * k
				warm = 0.2 + 0.5 * absf(sin(m.t * (0.12 + k * 0.25)))
			elif m.kind == "skewer":
				sy = 1.0
				tilt = lerpf(0.0, 1.3, minf(k * 1.5, 1.0))
		"act":
			tilt = 0.5 if m.kind == "chilli" else (1.4 if m.kind == "skewer" else (0.15 if m.act == "rain" else 0.0))
			sy = 1.12
			if m.act == "flip":
				var f := m.t % 40
				arm = lerpf(2.4, -0.5, clampf((f - 28) / 7.0, 0, 1)) if f > 10 else lerpf(-0.5, 2.4, f / 10.0)
				tilt = 0.2 if f > 30 else 0.0
			elif m.act == "sweep":
				arm = 0.0
				spin = maxf(0.0, m.t - 34.0) * 0.38 if m.t < 84 else 0.0
			elif m.act == "knives":
				arm = 0.9 + sin(m.t * 0.21) * 0.9
			elif m.act == "flambe":
				arm = 2.0
				up = absf(sin(m.t * 0.2)) * 0.3
			if m.act == "roll":
				roll = -m.t * 0.22
				sy = 1.0
			if m.act in ["ring", "summon", "burst"]:
				up = absf(sin(m.t * 0.16)) * 0.9
		"hurt": tilt = -0.35
		"air": roll = m.t * 0.16
		"dead":
			roll = m.t * 0.2
			sy = maxf(0.02, 1.0 - m.t / 40.0)
		"down": sy = 0.55
		"rest": tilt = sin(clock * 9.0) * 0.08 if m.kind == "chilli" else (1.5 + sin(clock * 22.0) * 0.06 if a.stuck(m) else 0.0)
		"broken":
			tilt = 0.35 + sin(clock * 6.0) * 0.08
			sy = 0.85
			arm = -0.6
	if e["arm"] != null:
		var an: Node3D = e["arm"]
		an.rotation.z = lerpf(an.rotation.z, arm, 1.0 - exp(-dt * 22.0))
	if e["fuse"] != null:
		e["fuse"].emitting = m.state in ["chase", "wind"]
	sy *= 1.0 - float(e["squash"]) * 0.3
	b.position.y = lerpf(b.position.y, up, 0.4)
	var pivot_h := m.h * 0.45 if absf(roll) > 0.0 else 0.0
	var ba := Basis(Vector3.UP, spin) * Basis(Vector3.BACK, -tilt + roll) * Basis.from_scale(Vector3(1.0 / sqrt(sy), sy, 1.0 / sqrt(sy)) if m.state != "dead" else Vector3.ONE * sy)
	b.basis = ba
	b.position.x = 0.0
	if pivot_h > 0.0:
		var off := Vector3(0, pivot_h, 0) - ba * Vector3(0, pivot_h, 0)
		b.position = off
	for i in 2:
		e["feet"][i].position.x = walk * (1 if i else -1) * 0.13 * m.r if m.state == "chase" else 0.05
	var glow: StandardMaterial3D = e["glow"]
	var fl: float = e["flash"]
	glow.albedo_color = Color(1, 0.9, 0.75, fl * (0.55 if m.max_poise == 0.0 else 0.28)) if fl > 0.02 else Color(1, 0.15, 0.0, warm)
	var lit := fl > 0.02 or warm > 0.0
	if lit != e["lit"]:
		e["lit"] = lit
		for q: MeshInstance3D in e["parts"]:
			q.material_overlay = glow if lit else null


# ---------------------------------------------------------------- input

func _down(k: String) -> bool:
	for c: int in KEYMAP[k]:
		if Input.is_physical_key_pressed(c):
			using_pad = false
			return true
	if k == "l" and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return true
	for d in Input.get_connected_joypads():
		if (PAD_KEYS.has(k) and Input.is_joy_button_pressed(d, PAD_KEYS[k])) or (k == "sup" and Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT) > 0.5):
			using_pad = true
			return true
	return false


func read_input() -> Adv.In:
	var i := Adv.In.new()
	var s := Vector2(int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)), int(Input.is_physical_key_pressed(KEY_W)) - int(Input.is_physical_key_pressed(KEY_S)))
	s += Vector2(int(Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_LEFT)), int(Input.is_physical_key_pressed(KEY_UP)) - int(Input.is_physical_key_pressed(KEY_DOWN)))
	for d in Input.get_connected_joypads():
		var j := Vector2(Input.get_joy_axis(d, JOY_AXIS_LEFT_X), -Input.get_joy_axis(d, JOY_AXIS_LEFT_Y))
		if j.length() > 0.25:
			s += j
			using_pad = true
	s = s.limit_length()
	i.mv = Vector2(cos(yaw), -sin(yaw)) * s.x + Vector2(-sin(yaw), -cos(yaw)) * s.y
	for k: String in Adv.KEYS:
		var d := _down(k)
		if d and not held.get(k, false):
			i.press.append(k)
		held[k] = d
	return i


## Keys held while a menu closes must not fire an attack.
func swallow() -> void:
	for k: String in Adv.KEYS:
		held[k] = true


func turn_camera(rel: Vector2) -> void:
	yaw -= rel.x * 0.006
	pitch = clampf(pitch + rel.y * 0.004, 0.2, 1.1)


# ---------------------------------------------------------------- frame

func _physics_process(_dt: float) -> void:
	if g.screen != "adv":
		return
	a.tick(bot.frame(a) if bot != null else read_input())
	for e in a.events:
		_react(e)
	a.events.clear()
	if a.p.move == "super" and a.stop == 0 and a.ticks % 3 == 0:
		var c := pivot.position
		var an := randf() * TAU
		fx.burst(c + Vector3(cos(an) * 1.5, randf_range(0.1, 2.2), sin(an) * 1.5), "sauce" if a.ticks % 2 else "spark", 6, 8.0)
		if a.ticks % 6 == 0:
			fx.flare(c + Vector3(0, 1.2, 0), 5.5, Color(1, 0.42, 0.08), 0.35)


func _num(pos: Vector3, s: String, col: Color, size := 26) -> void:
	numbers.append({"pos": pos + Vector3(randf_range(-0.3, 0.3), 0.3, randf_range(-0.3, 0.3)), "text": s, "col": col, "size": size, "t": 0.0})
	if numbers.size() > 40:
		numbers.pop_front()


func _react(e: Dictionary) -> void:
	var pos: Vector3 = e["pos"]
	match e["k"]:
		"hit":
			var l: int = e["lv"]
			fx.flare(pos, [1.4, 1.5, 2.2, 2.7, 1.9][l], Color(1, 0.35, 0.15) if e["crit"] else Color(1, 0.8, 0.35), 0.18, 9.0)
			fx.burst(pos, "crumb", 3 + l * 3, 4.0 + l)
			_num(pos, str(e["dmg"]) + ("!" if e["crit"] else ""), Color(1, 0.45, 0.15) if e["crit"] else Hud.CREAM, 36 if e["crit"] else 25)
			shake = maxf(shake, [0.03, 0.03, 0.08, 0.13, 0.08][l])
			if e.get("shell", false):
				g.sfx("block", 1.6, -5.0)
				_num(pos + Vector3(0, 0.5, 0), "แข็ง! ใช้ท่าหนัก", Color(0.6, 0.88, 1.0), 20)
			else:
				g.sfx("hit%d" % clampi(l, 1, 3) if l < 4 else "hit2", minf(1.7, 1.0 + minf(e["combo"], 14) * 0.05), -4.0)
			if mobs.has(e["id"]):
				mobs[e["id"]]["flash"] = 1.0
				mobs[e["id"]]["squash"] = 0.5
			g.adv_hud.pop = 1.0
		"die":
			fx.burst(pos, "crumb", 26, 8.0)
			fx.burst(pos, "sauce", 10, 6.0)
			g.sfx("splat", randf_range(0.9, 1.1), -5.0)
			_num(pos + Vector3(0, 0.6, 0), "+%d EXP" % e["xp"], Color(0.6, 1.0, 0.5), 24)
			if Adv.KINDS[e["kind"]].has("poise"):
				g.sfx("ko", 1.0, 2.0)
				shake = 0.5
				fx.flare(pos, 12.0, Color(1, 0.6, 0.2), 0.9)
				fx.burst(pos, "crumb", 90, 14.0)
			if Adv.KINDS[e["kind"]].has("boss"):
				g.adv_hud.say("เชฟแพ้แล้ว!" if coals else ("บอสละลายแล้ว!" if cold else "บอสสุกแล้ว!"), 2.6)
				won = true
		"ouch":
			g.sfx("hit3" if e["heavy"] else "hit2", 0.8, -1.0)
			_num(pos + Vector3(0, 0.6, 0), "-%d" % e["dmg"], Color(1, 0.25, 0.2), 32)
			fx.burst(pos, "crumb", 14, 6.0)
			model.impact(0.7)
			if e["cold"]:
				fx.burst(pos, "ice", 16, 6.0)
			shake = maxf(shake, 0.2)
			g.adv_hud.hurt_t = 1.0
		"armor":
			g.sfx("block", 0.6)
			_num(pos, "เกราะ -%d" % e["dmg"], Color(1, 0.85, 0.5))
		"dodge":
			g.sfx("block", 1.5, -4.0)
			_num(pos, "หลบสวย! +ซอส", Color(0.5, 0.85, 1.0), 28)
			fx.flare(pos, 2.4, Color(0.4, 0.75, 1.0), 0.3)
		"defeat":
			g.sfx("ko", 0.8)
			g.adv_hud.say("โดนกินซะแล้ว...", 2.6)
		"revive":
			g.adv_hud.big = ""
			cam_at = Vector3(a.p.pos.x, 1.3, a.p.pos.y)
			yaw = AdvStages.ALL[a.stage]["yaw"]
			_say("ฟื้นที่แคมป์ เวลกับของอยู่ครบ", Hud.CREAM)
			save()
		"rest":
			g.sfx("clear", 1.2, -6.0)
			fx.flare(pos, 4.0, Color(0.5, 1.0, 0.5), 0.5)
			_say("พักแล้ว เลือดเต็ม ขวดซอสครบ", Color(0.6, 1, 0.5))
			save()
		"heal":
			g.sfx("clear", 1.5, -6.0)
			fx.flare(pos, 3.0, Color(0.5, 1.0, 0.5), 0.4)
		"level":
			g.sfx("clear")
			level_t = 3.2
			unlock_text = e["unlock"]
			fx.flare(pos, 7.0, Color(1, 0.8, 0.3), 0.7)
			fx.flare(pos, 4.0, Color(1, 0.9, 0.5), 0.5, 13.0)
			fx.burst(pos, "spark", 30, 9.0)
			save()
		"quest":
			g.sfx("bell")
			quest_flash = 4.0
			if a.stage == AdvStages.ALL.size() - 1 and a.quest >= a.quests.size():
				end_t = 18.0
			_say(e["text"], Hud.GOLD, 7.0)
			_say("ภารกิจสำเร็จ +%d EXP" % e["xp"], Color(0.6, 1, 0.5), 7.0)
			save()
		"pick":
			g.sfx("select", 1.4)
			if e["kind"] == "gear":
				var q: Dictionary = e["gear"]
				var s := "%s (%s) %s" % [Adv.title_of(q), Adv.RARITY[q["rare"]], Adv.boost_of(q)]
				match e["to"]:
					"worn": _say("ใส่ " + s, rare_col(q["rare"]))
					"xp": _say("กระเป๋าเต็ม ย่อย %s เป็น EXP" % Adv.title_of(q), rare_col(q["rare"]))
					_: _say("ได้ " + s + ("  ดีกว่าที่ใส่อยู่!" if a.beats(q) else ""), rare_col(q["rare"]))
			elif e["kind"] == "heart":
				_num(pos, "+เลือด", Color(0.5, 1, 0.5))
			else:
				_num(pos, "+ซอส", Color(1, 0.4, 0.2))
		"full":
			g.sfx("block", 0.8, -6.0)
			_say("กระเป๋าเต็ม! กด %s จัดของก่อน" % ("Back" if using_pad else "B"), Hud.RED.lightened(0.3))
		"crack":
			g.sfx("break", 1.3, -5.0)
			fx.burst(pos, "ice", 26, 8.0)
			fx.flare(pos, 3.0, Color(0.5, 0.85, 1.0), 0.25, 9.0)
			_num(pos + Vector3(0, 0.5, 0), "แตก!", Color(0.6, 0.9, 1.0), 34)
		"fuse": g.sfx("select", 1.6, -8.0)
		"boom":
			g.sfx("wall", 0.7, 0.0)
			g.sfx("splat", 0.6, -2.0)
			fx.flare(pos, 7.0, Color(1, 0.45, 0.1), 0.4)
			fx.flare(pos, 4.5, Color(1, 0.85, 0.4), 0.3, 13.0)
			fx.burst(pos, "spark", 40, 14.0)
			fx.burst(pos, "crumb", 16, 9.0)
			shake = maxf(shake, 0.25)
		"stuck": _num(pos, "ปักพื้น! ตีเลย", Hud.GOLD, 26)
		"burn":
			g.sfx("block", 0.5, -12.0)
			fx.burst(pos, "spark", 6, 5.0)
			_num(pos, "ร้อน! -%d" % e["dmg"], Color(1, 0.5, 0.15), 22)
		"guts":
			g.sfx("super", 1.3, -2.0)
			g.adv_hud.shout("ฮึดสู้!", Hud.GOLD)
			fx.flare(pos, 6.0, Color(1, 0.8, 0.3), 0.6, 13.0)
		"parry":
			g.sfx("block", 1.3, -2.0)
			fx.flare(pos, 2.6, Color(1, 0.9, 0.5), 0.25, 9.0)
			_num(pos, "ตีกลับ!", Hud.GOLD, 30)
		"pew": g.sfx("shot", 1.5, -9.0)
		"travel": g.travel.call_deferred(int(e["to"]))
		"warn": g.sfx("select", 0.7, -10.0)
		"spot": _num(pos, "!", Color(1, 0.3, 0.1), 44)
		"charge": g.sfx("dash", 0.9, -5.0)
		"swing": g.sfx("swing1" if e["lv"] <= 1 else "swing2", randf_range(0.92, 1.08), -11.0)
		"jump": g.sfx("jump", 1.0, -10.0)
		"land", "thud": g.sfx("land", 1.0, -12.0)
		"dash":
			g.sfx("dash", 1.1, -8.0)
			fx.burst(pos - Vector3(0, 0.7, 0), "crumb", 8, 3.0)
		"shot": g.sfx("shot", 1.0, -6.0)
		"splat": fx.burst(pos, "sauce", 14, 6.0)
		"super":
			g.sfx("super", 1.0, 0.0)
			g.adv_hud.shout(Moves.CHARS[a.p.ch]["super_name"], Color(1, 0.4, 0.15))
			fx.flare(pos, 7.0, Color(1, 0.5, 0.15), 0.8)
			fx.flare(pos, 4.5, Color(1, 0.8, 0.3), 0.6, 13.0)
			shake = 0.2
		"slam":
			g.sfx("wall", 0.8 if e.get("big", false) else 1.1, -2.0)
			fx.flare(pos + Vector3(0, 0.4, 0), 7.0 if e.get("big", false) else 4.0, Color(1, 0.65, 0.25), 0.4)
			fx.burst(pos, "crumb", 30, 8.0)
			shake = maxf(shake, 0.3 if e.get("big", false) else 0.12)
		"splash":
			if not e["quiet"]:
				g.sfx("splat", 0.8, -6.0)
			fx.burst(pos, "ice" if cold else ("sauce" if e["quiet"] else "spark"), 12, 8.0)
			fx.flare(pos + Vector3(0, 0.5, 0), e["r"] * 2.0, Color(0.4, 0.8, 1.0) if cold else Color(1, 0.5, 0.1), 0.3)
		"break":
			g.sfx("break")
			g.adv_hud.shout("มึนแล้ว! รุมเลย!", Color(1, 0.8, 0.3))
			fx.flare(pos, 6.0, Color(1, 0.9, 0.4), 0.6, 13.0)
			shake = 0.25
		"boss":
			g.sfx("super", 0.7, 0.0)
			g.adv_hud.say(Adv.KINDS[a.boss.kind]["name"], 2.2)
			shake = 0.4
		"rage":
			g.sfx("super", 0.6, 0.0)
			g.adv_hud.shout("ไฟแรง! เรียกลูกน้อง!" if coals else "แข็งเป๊ก! เรียกลูกน้อง!" if cold else "เดือดแล้ว! เรียกลูกน้อง!", Color(1, 0.3, 0.1))
			shake = 0.4
		"zone": zone_t = 3.0


static func rare_col(r: int) -> Color:
	return [Color(0.9, 0.88, 0.82), Color(0.5, 1.0, 0.5), Color(0.45, 0.75, 1.0), Color(1.0, 0.65, 0.2)][clampi(r, 0, 3)]


func _process(dt: float) -> void:
	var live: bool = g.screen == "adv"
	if live:
		clock += dt
		_actors(dt)
		for n in numbers:
			n["t"] += dt
		numbers = numbers.filter(func(n: Dictionary) -> bool: return n["t"] < 0.9)
		for f in feed:
			f[2] -= dt
		feed = feed.filter(func(f: Array) -> bool: return f[2] > 0.0)
		zone_t = maxf(0.0, zone_t - dt)
		quest_flash = maxf(0.0, quest_flash - dt)
		if g.adv_hud.big == "" or g.adv_hud.big_t > g.adv_hud.big_life:
			level_t = maxf(0.0, level_t - dt)
		saved_t = maxf(0.0, saved_t - dt)
		end_t = maxf(0.0, end_t - dt)
	_camera(dt, live)


## Shows what is in the hand now.
func _weapon() -> void:
	var w: Dictionary = a.gear.get("weapon", {})
	var tag := "" if w.is_empty() else "%s%d" % [w["k"], w["rare"]]
	if tag != in_hand:
		in_hand = tag
		model.hold(w.get("k", ""), rare_col(w.get("rare", 0)))


func _actors(dt: float) -> void:
	var p := a.p
	pivot.position = Vector3(p.pos.x, 0, p.pos.y)
	pivot.rotation.y = lerp_angle(pivot.rotation.y, atan2(-p.dir.y, p.dir.x), 1.0 - exp(-dt * 22.0))
	vf.y = p.y
	vf.vy = p.vy
	vf.air = p.air
	vf.hp = int(p.hp)
	vf.max_hp = int(p.max_hp)
	vf.meter = p.meter
	vf.move = p.move
	vf.m = p.m
	vf.atk_id = a.atk_id
	_weapon()
	vf.contact = 2 if p.contact else 0
	vf.state = p.state
	vf.t = p.t
	vf.grab = {"hold": 60, "lv": 4}
	vf.run_dir = 1
	vf.face = 1
	vf.ix = 0
	if p.running:
		vf.state = Sim.DASH  # the running pose
		vf.t = int(clock * 26.0)
	flags.stop = a.stop if p.move != "super" else 0
	model.update(dt, vf, flags)
	pivot.visible = p.inv == 0 or p.state in [Sim.DASH, Sim.ADASH, Sim.HIT, Sim.AIRHIT, Sim.DOWN] or p.move != "" or int(clock * 20.0) % 3 != 0
	# monsters
	var seen := {}
	for m in a.mobs:
		seen[m.id] = true
		if not mobs.has(m.id):
			mobs[m.id] = _make(m)
		_show_mob(mobs[m.id], dt)
	for id: int in mobs.keys():
		if not seen.has(id):
			mobs[id]["node"].queue_free()
			mobs.erase(id)
	_sync(a.hazards, marks, _make_mark, _show_mark)
	_sync(a.loot, loot_nodes, _make_loot, _show_loot)
	_sync(a.bolts, bolt_nodes, _make_bolt, func(n: Node3D, b: Adv.Hazard) -> void: n.position = Vector3(b.pos.x, 1.0, b.pos.y))
	_sync(a.shots, shot_nodes, _make_knife if coals else _make_shot, func(n: Node3D, b: Adv.Hazard) -> void:
		n.position = Vector3(b.pos.x, 0.9, b.pos.y)
		n.rotation.y = atan2(-b.vel.y, b.vel.x))
	var open := {}
	for w: Array in a.portals():
		var key := str(w)
		open[key] = true
		if not portal_nodes.has(key):
			portal_nodes[key] = _make_portal(w[1])
			portal_nodes[key].position = Vector3(w[0].x, 0, w[0].y)
			add_child(portal_nodes[key])
	for key: String in portal_nodes.keys():
		if not open.has(key):
			portal_nodes[key].queue_free()
			portal_nodes.erase(key)
	for w: Array in vents:
		var s := a.vent(w[0])
		w[1].albedo_color = Color(0.25, 0.24, 0.27) if s == 0 else Color(1.0, 0.25, 0.05)
		w[1].emission_energy_multiplier = [0.0, 1.2 + sin(clock * 18.0), 2.2][s]
		w[2].emitting = s == 2
		w[3].light_energy = move_toward(w[3].light_energy, 2.2 if s == 2 else 0.0, dt * 9.0)
	if coals:
		(get_node("Sparks") as Node3D).position = Vector3(p.pos.x, 0, p.pos.y)
	if cold:
		(get_node("Snow") as Node3D).position = Vector3(p.pos.x, 10, p.pos.y)
	for n: String in bridges:
		var b: Node3D = bridges[n]
		if a.open(n) and not b.visible:
			b.visible = true
			b.position.y = 16.0
		b.position.y = move_toward(b.position.y, 0.0, dt * 22.0)
	hearth.light_energy = 1.5 + sin(clock * 9.0) * 0.3
	arrow.visible = (a.quest < a.quests.size() or a.stage + 1 < AdvStages.ALL.size()) and not a.fighting_boss and p.hp > 0
	if arrow.visible:
		var to := a.way(p.pos, a.goal()) - p.pos
		arrow.visible = p.pos.distance_to(a.goal()) > (7.0 if a.quest < a.quests.size() else 2.0) and to.length() > 0.3
		arrow.position = Vector3(p.pos.x, p.y + 2.6 + sin(clock * 4.0) * 0.08, p.pos.y)
		arrow.rotation.y = lerp_angle(arrow.rotation.y, atan2(-to.y, to.x), 1.0 - exp(-dt * 8.0))
		arrow.scale = Vector3.ONE * 1.25


func _sync(items: Array, nodes: Dictionary, make: Callable, show: Callable) -> void:
	var seen := {}
	for i in items:
		var id: int = i.get_instance_id()
		seen[id] = true
		if not nodes.has(id):
			nodes[id] = make.call(i)
			add_child(nodes[id])
		show.call(nodes[id], i)
	for id: int in nodes.keys():
		if not seen.has(id):
			nodes[id].queue_free()
			nodes.erase(id)


func _make_mark(z: Adv.Hazard) -> Node3D:
	var n := Node3D.new()
	if z.kind == "slick":
		_ice_patch(n, z.r)
		n.position = Vector3(z.pos.x, 0.03, z.pos.y)
		return n
	if z.kind == "fire":
		var dark := Kit.mat(Color(0.9, 0.2, 0.03, 0.45), 1.0, 0.0)
		dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		Kit.add(n, Kit.tube(z.r, z.r, 0.02, 24), dark)
		n.add_child(_flame(z.r * 0.6, 14, 0.6))
		n.position = Vector3(z.pos.x, 0.05, z.pos.y)
		return n
	if z.kind == "line":  # where the thrust will go
		var strip := StandardMaterial3D.new()
		strip.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		strip.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		Kit.add(n, Kit.box(z.r, 0.02, 1.3), strip, Vector3(z.r * 0.5, 0.06, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return n
	var m := ShaderMaterial.new()
	m.shader = mark_shader
	m.set_shader_parameter("ring", 1.0 if z.kind == "ring" else 0.0)
	if z.kind == "ring":
		m.set_shader_parameter("col", Color(1.0, 0.55, 0.05))
	var pl := PlaneMesh.new()
	pl.size = Vector2(2, 2)
	var q := Kit.add(n, pl, m)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if z.kind == "circle" and not z.quiet:  # the drop of oil on its way down
		Kit.add(n, Kit.ball(0.45, 1.2), Kit.glow(Color(0.35, 0.75, 1.0) if cold else Color(1.0, 0.45, 0.06), 1.0 if cold else 1.4)).name = "Drop"
	n.position = Vector3(z.pos.x, 0.05, z.pos.y)
	return n


func _show_mark(n: Node3D, z: Adv.Hazard) -> void:
	if z.kind == "slick":
		var k := clampf(minf(z.t / 12.0, (z.life - z.t) / 50.0), 0.01, 1.0)
		n.scale = Vector3(k, 1, k)
		return
	if z.kind == "fire":
		(n.get_child(1) as CPUParticles3D).emitting = z.life - z.t > 30
		n.get_child(0).scale = Vector3.ONE * clampf((z.life - z.t) / 30.0, 0.01, 1.0)
		return
	if z.kind == "line":
		n.position = Vector3(z.owner.pos.x, 0, z.owner.pos.y)
		n.rotation.y = atan2(-z.owner.dir.y, z.owner.dir.x)
		var k := float(z.t) / z.delay
		((n.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.3 if k < 0.68 else 0.85, 0.05, 0.2 + k * 0.45)
		return
	var q: MeshInstance3D = n.get_child(0)
	q.scale = Vector3(z.r, 1, z.r)
	var m: ShaderMaterial = q.material_override
	if z.kind == "ring":
		m.set_shader_parameter("col", Color(1.0, 0.55, 0.05, clampf((z.life - z.t) / 25.0, 0.0, 1.0)))
	else:
		m.set_shader_parameter("fill", clampf(float(z.t) / z.delay, 0.0, 1.0))
		q.visible = z.t < z.delay
		if n.get_child_count() > 1:
			var d: Node3D = n.get_child(1)
			d.visible = z.t < z.delay
			d.position.y = (z.delay - z.t) * 0.28


func _make_loot(l: Adv.Loot) -> Node3D:
	var n := Node3D.new()
	match l.kind:
		"heart":
			Kit.add(n, Kit.ball(0.26, 1.1), Kit.mat(Color(0.35, 0.8, 0.25), 0.3))
		"sauce":
			Kit.add(n, Kit.tube(0.2, 0.17, 0.45), Kit.mat(Color(0.9, 0.1, 0.05), 0.25))
			Kit.add(n, Kit.tube(0.14, 0.03, 0.25), Kit.mat(Color(0.95, 0.93, 0.88), 0.4), Vector3(0, 0.34, 0))
		_:
			var c := rare_col(l.gear["rare"])
			if Adv.WEAPONS.has(l.gear["k"]):
				n.add_child(Kit.weapon(l.gear["k"], c))
			else:
				Kit.add(n, Kit.tube(0.26, 0.22, 0.55, 8), Kit.mat(c, 0.3))
				Kit.add(n, Kit.ball(0.22, 0.8), Kit.mat(Color(0.6, 0.62, 0.68), 0.3), Vector3(0, 0.3, 0))
			var g2 := OmniLight3D.new()
			g2.light_color = c
			g2.omni_range = 2.5
			g2.light_energy = 1.5
			n.add_child(g2)
	return n


func _show_loot(n: Node3D, l: Adv.Loot) -> void:
	var hop := maxf(0.0, sin(minf(l.t / 24.0, 1.0) * PI)) * 1.5
	n.position = Vector3(l.pos.x, 0.5 + hop + sin(clock * 4.0) * 0.08, l.pos.y)
	n.rotation.y = clock * 2.5


func _make_bolt(_b: Adv.Hazard) -> Node3D:
	var n := Node3D.new()
	Kit.add(n, Kit.ball(0.28), Kit.mat(Color(0.95, 0.12, 0.05), 0.08, 0.02))
	var l := OmniLight3D.new()
	l.light_color = Color(1, 0.3, 0.1)
	l.omni_range = 3
	n.add_child(l)
	return n


func _make_shot(z: Adv.Hazard) -> Node3D:
	var n := Node3D.new()
	if z.slick:
		Kit.add(n, Kit.tube(0.24, 0.0, 0.9, 6), Kit.glow(Color(0.35, 0.75, 1.0), 0.8), Vector3.ZERO, Vector3(0, 0, -PI / 2))
	else:
		Kit.add(n, Kit.ball(0.3), Kit.glow(Color(0.35, 0.8, 0.12), 0.6))
	return n


func _make_knife(_z: Adv.Hazard) -> Node3D:
	var n := Node3D.new()
	Kit.add(n, Kit.box(0.9, 0.06, 0.26), Kit.mat(Color(0.85, 0.87, 0.92), 0.2), Vector3(0.3, 0, 0))
	Kit.add(n, Kit.box(0.5, 0.12, 0.16), Kit.mat(Color(0.6, 0.1, 0.06), 0.6), Vector3(-0.38, 0, 0))
	return n


func _camera(dt: float, live: bool) -> void:
	var p := a.p
	if live:
		yaw += (int(Input.is_physical_key_pressed(KEY_E)) - int(Input.is_physical_key_pressed(KEY_Q))) * dt * -2.4
		for d in Input.get_connected_joypads():
			var j := Vector2(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y))
			if j.length() > 0.2:
				turn_camera(j * dt * 420.0)
		if a.fighting_boss and a.boss != null and a.boss.state != "dead" and p.hp > 0:
			# keep the boss in front, not between the camera and the player
			var to := a.boss.pos - p.pos
			if to.length() > 1.0 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
				yaw += wrapf(atan2(-to.x, -to.y) - yaw, -PI, PI) * (1.0 - exp(-dt * 1.6))
		elif p.running and p.state == Sim.FREE:
			# drift round behind the runner; running straight at the camera leaves it alone
			var behind := atan2(-p.dir.x, -p.dir.y)
			var off := wrapf(behind - yaw, -PI, PI)
			if absf(off) < 2.4:
				yaw += off * dt * 0.7
	var want := Vector3(p.pos.x, 1.3 + p.y * 0.5, p.pos.y)
	var far := 8.5
	if a.fighting_boss and a.boss != null:
		var mid := a.boss.pos - p.pos
		want += Vector3(mid.x, 0, mid.y).limit_length(9.0) * 0.32
		far = 12.0
	zoom = lerpf(zoom, far, 1.0 - exp(-dt * 2.0))
	cam_at = cam_at.lerp(want, 1.0 - exp(-dt * 9.0))
	shake = maxf(0.0, shake - dt * 0.9)
	var s := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake if live else Vector3.ZERO
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	cam.look_at_from_position(cam_at + back * zoom + s, cam_at + s * 0.5)
