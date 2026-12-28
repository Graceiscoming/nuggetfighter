class_name Stage
extends Node3D
## Inside the giant deep fryer: a steel basket floats on boiling oil while other snacks watch.

const OIL := "
shader_type spatial;
uniform sampler2D n : repeat_enable, filter_linear_mipmap;
varying vec3 w;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(w.x * 0.9 + TIME * 1.7) * 0.06 + sin(w.z * 1.3 - TIME * 1.3) * 0.06;
}
void fragment() {
	float a = texture(n, w.xz * 0.06 + vec2(TIME * 0.012, -TIME * 0.02)).r;
	float b = texture(n, w.xz * 0.11 - vec2(TIME * 0.02, TIME * 0.015)).r;
	float f = smoothstep(0.52, 0.72, a * b * 2.0);
	ALBEDO = mix(vec3(0.55, 0.2, 0.02), vec3(1.0, 0.62, 0.12), f);
	EMISSION = mix(vec3(0.20, 0.05, 0.0), vec3(1.0, 0.45, 0.06), f) * 0.75;
	ROUGHNESS = 0.12;
	SPECULAR = 0.7;
}"

var crowd: Array[Node3D] = []
var lamps: Array[OmniLight3D] = []
var sun: DirectionalLight3D
var env: Environment
var clock := 0.0
var cheer := 0.0


func _init() -> void:
	_lights()
	_oil()
	_arena()
	_walls()
	_crowd()


func _lights() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.05, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.85, 1.0)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.1
	env.ssao_enabled = true
	env.ssao_intensity = 1.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.35, 0.25, 0.3)
	env.fog_density = 0.008
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation = Vector3(-0.95, 0.45, 0)
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)
	var back := DirectionalLight3D.new()
	back.rotation = Vector3(-0.35, PI - 0.5, 0)
	back.light_energy = 0.8
	back.light_specular = 0.15
	back.light_color = Color(1.0, 0.5, 0.2)
	add_child(back)
	for x in [-6.5, 0.0, 6.5]:
		var l := OmniLight3D.new()
		l.position = Vector3(x, 4.5, -4.5)
		l.light_color = Color(1.0, 0.35, 0.12)
		l.light_energy = 1.6
		l.light_specular = 0.2
		l.omni_range = 11.0
		add_child(l)
		lamps.append(l)


func _oil() -> void:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.frequency = 0.02
	n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	var tex := NoiseTexture2D.new()
	tex.seamless = true
	tex.width = 512
	tex.height = 512
	tex.noise = n
	var sh := Shader.new()
	sh.code = OIL
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("n", tex)
	var pl := PlaneMesh.new()
	pl.size = Vector2(70, 50)
	pl.subdivide_width = 70
	pl.subdivide_depth = 50
	Kit.add(self, pl, m, Vector3(0, -1.1, -8))
	# bubbles
	var bub := CPUParticles3D.new()
	bub.mesh = Kit.ball(0.12)
	var bm := Kit.glow(Color(1.0, 0.6, 0.15), 0.8)
	bub.material_override = bm
	bub.amount = 90
	bub.lifetime = 1.6
	bub.preprocess = 2.0
	bub.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	bub.emission_box_extents = Vector3(18, 0.05, 6)
	bub.direction = Vector3.UP
	bub.spread = 25.0
	bub.initial_velocity_min = 0.6
	bub.initial_velocity_max = 2.2
	bub.gravity = Vector3(0, -3.0, 0)
	bub.scale_amount_min = 0.3
	bub.scale_amount_max = 1.3
	bub.position = Vector3(0, -1.0, -8.5)
	add_child(bub)


func _arena() -> void:
	var steel := Kit.mat(Color(0.5, 0.55, 0.62), 0.55, 0.0)
	steel.metallic = 0.35
	var dark := Kit.mat(Color(0.12, 0.15, 0.2), 0.75, 0.0)
	dark.metallic = 0.4
	Kit.add(self, Kit.box(17.4, 0.25, 4.6), dark, Vector3(0, -0.2, -0.4))
	# grating
	for i in 35:
		Kit.add(self, Kit.box(0.09, 0.09, 4.6), steel, Vector3(-8.5 + i * 0.5, -0.045, -0.4))
	for i in 7:
		Kit.add(self, Kit.box(17.4, 0.07, 0.07), steel, Vector3(0, -0.04, -2.5 + i * 0.7))
	var rim := Kit.mat(Color(0.8, 0.12, 0.08), 0.35, 0.02)
	for z in [-2.75, 1.95]:
		Kit.add(self, Kit.box(17.9, 0.3, 0.2), rim, Vector3(0, -0.12, z))
	for s in [-1.0, 1.0]:
		Kit.add(self, Kit.box(0.3, 0.3, 4.9), rim, Vector3(s * 8.8, -0.12, -0.4))
		for j in 4:
			Kit.add(self, Kit.box(0.12, 2.2, 0.12), steel, Vector3(s * 8.6, 1.0, -2.6 + j * 0.95), Vector3(0, 0, s * -0.12))
		for j in 3:
			Kit.add(self, Kit.box(0.1, 0.1, 3.0), steel, Vector3(s * (8.55 + j * 0.09), 0.5 + j * 0.75, -1.2))


func _walls() -> void:
	var pot := Kit.mat(Color(0.13, 0.27, 0.33), 0.6, 0.0)
	pot.metallic = 0.2
	for i in 13:
		var a := PI * (0.06 + 0.88 * i / 12.0)
		var w := Kit.add(self, Kit.box(6.2, 12, 0.5), pot, Vector3(cos(a) * 21, 4, -4 - sin(a) * 15))
		w.look_at_from_position(w.position, Vector3(0, 4, -2))
		var lip := Kit.add(self, Kit.box(6.4, 0.6, 1.0), Kit.mat(Color(0.35, 0.5, 0.55), 0.5, 0.0), Vector3(cos(a) * 20.8, 10, -4 - sin(a) * 14.8))
		lip.look_at_from_position(lip.position, Vector3(0, 10, -2))
	# sign
	var board := Node3D.new()
	board.position = Vector3(0, 4.7, -14)
	board.scale = Vector3.ONE * 0.72
	add_child(board)
	Kit.add(board, Kit.box(13.6, 3.0, 0.3), Kit.mat(Color(0.14, 0.04, 0.05), 0.5, 0.0))
	for y in [-1.5, 1.5]:
		Kit.add(board, Kit.box(13.8, 0.12, 0.2), Kit.glow(Color(1, 0.25, 0.1), 3.0), Vector3(0, y, 0.2))
	var t := Label3D.new()
	t.text = "NUGGET FIGHTER"
	var fnt := SystemFont.new()
	fnt.font_names = PackedStringArray(["Impact", "Arial Black", "Arial"])
	t.font = fnt
	t.font_size = 200
	t.outline_size = 0
	t.pixel_size = 0.0088
	t.modulate = Color(1.2, 0.72, 0.2)
	t.position = Vector3(0, 0, 0.3)
	board.add_child(t)


func _crowd() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var eye := Kit.mat(Color.WHITE, 0.3, 0.0)
	var dot := Kit.mat(Color(0.05, 0.02, 0.02), 0.3, 0.0)
	var meshes := []
	for i in 4:
		meshes.append(Kit.blob(Vector3(0.75, 0.85, 0.6), 0.4, 30 + i))
	for i in 24:
		var n := Node3D.new()
		var row := i / 12
		n.position = Vector3(-14.3 + (i % 12) * 2.6 + row * 1.3 + rng.randf_range(-0.3, 0.3), -0.55 + row * 0.35, -5.6 - row * 3.0 + rng.randf_range(-0.5, 0.5))
		n.set_meta("y", n.position.y)
		n.set_meta("p", rng.randf() * TAU)
		add_child(n)
		if i % 4 == 3:
			var c := Kit.mat(Color(0.68, 0.5, 0.2), 0.7, 0.03)
			Kit.add(n, Kit.box(0.6, 2.4, 0.6), c, Vector3(0, 0.3, 0), Vector3(0, 0.3, 0.08))
		else:
			var m := Kit.mat(Color(0.62, 0.36, 0.16).lerp(Color(0.4, 0.2, 0.09), rng.randf() * 0.6), 0.65, 0.03, true)
			Kit.add(n, meshes[i % 4], m)
		for s in [-1.0, 1.0]:
			Kit.add(n, Kit.ball(0.17), eye, Vector3(s * 0.21, 0.28, 0.52))
			Kit.add(n, Kit.ball(0.08), dot, Vector3(s * 0.2, 0.27, 0.67))
		crowd.append(n)


func excite(v: float) -> void:
	cheer = maxf(cheer, v)


func _process(dt: float) -> void:
	clock += dt
	cheer = maxf(0.0, cheer - dt * 0.7)
	for n in crowd:
		var p: float = n.get_meta("p")
		n.position.y = float(n.get_meta("y")) + sin(clock * 1.6 + p) * 0.12 + absf(sin(clock * 9.0 + p)) * minf(cheer, 1.2) * 0.6
		n.rotation.z = sin(clock * 1.1 + p) * 0.12
	for i in lamps.size():
		lamps[i].light_energy = 1.6 + sin(clock * 13.0 + i * 3.0) * 0.25 + cheer * 1.5
