class_name Fx
extends Node3D
## One-shot particles, impact stars, rings, sauce shots and super visuals.

const RING := "
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color = vec4(1.0);
uniform float t = 0.0;
uniform float spikes = 0.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz),0,0,0), vec4(0,length(MODEL_MATRIX[1].xyz),0,0), vec4(0,0,1,0), vec4(0,0,0,1));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a;
	if (spikes > 0.5) {
		float ang = atan(p.y, p.x);
		float s = pow(abs(cos(ang * spikes * 0.5 + t * 0.6)), 7.0);
		float edge = mix(0.22, 1.0, s) * (0.55 + 0.45 * t);
		a = smoothstep(edge, edge * 0.45, r) * (1.0 - t * t);
	} else {
		float c = mix(0.15, 0.92, 1.0 - (1.0 - t) * (1.0 - t));
		a = smoothstep(0.1 * (1.2 - t), 0.0, abs(r - c)) * (1.0 - t);
	}
	ALBEDO = col.rgb * 2.6;
	ALPHA = clamp(a, 0.0, 1.0);
}"

var ring_shader := Shader.new()
var live: Array = []  # [node, material, age, life]
var fallers: Array = []
var shot_nodes := {}
var crumb_mat: Material
var sauce_mat: Material
var fry_mat: Material
var spark_mat: Material
var ice_mat: Material


func _init() -> void:
	ring_shader.code = RING
	crumb_mat = Kit.mat(Color(0.95, 0.62, 0.22), 0.7, 0.0)
	sauce_mat = Kit.mat(Color(0.9, 0.08, 0.04), 0.12, 0.0)
	fry_mat = Kit.mat(Color(1.0, 0.8, 0.28), 0.6, 0.02)
	ice_mat = Kit.mat(Color(0.55, 0.82, 1.0), 0.1, 0.0)
	spark_mat = Kit.glow(Color(1.0, 0.75, 0.25), 4.0)


func burst(pos: Vector3, kind: String, amount: int, speed: float, dir := Vector3.UP, spread := 80.0) -> void:
	var c := CPUParticles3D.new()
	c.one_shot = true
	c.explosiveness = 0.95
	c.amount = amount
	c.lifetime = 0.8
	c.direction = dir
	c.spread = spread
	c.initial_velocity_min = speed * 0.35
	c.initial_velocity_max = speed
	c.gravity = Vector3(0, -13, 0)
	c.angular_velocity_min = -400
	c.angular_velocity_max = 400
	c.scale_amount_min = 0.4
	c.scale_amount_max = 1.3
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(0.6, 0.8))
	curve.add_point(Vector2(1, 0))
	c.scale_amount_curve = curve
	match kind:
		"crumb":
			c.mesh = Kit.box(0.09, 0.07, 0.08)
			c.material_override = crumb_mat
		"sauce":
			c.mesh = Kit.ball(0.075)
			c.material_override = sauce_mat
		"ice":
			c.mesh = Kit.box(0.1, 0.1, 0.1)
			c.material_override = ice_mat
		"spark":
			c.mesh = Kit.box(0.03, 0.03, 0.22)
			c.material_override = spark_mat
			c.lifetime = 0.3
			c.gravity = Vector3.ZERO
			c.particle_flag_align_y = false
	c.position = pos
	add_child(c)
	c.emitting = true
	c.finished.connect(c.queue_free)


func flare(pos: Vector3, size: float, col: Color, life := 0.18, spikes := 0.0) -> void:
	var m := ShaderMaterial.new()
	m.shader = ring_shader
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("spikes", spikes)
	var q := QuadMesh.new()
	var mi := Kit.add(self, q, m, pos)
	mi.scale = Vector3.ONE * size
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	live.append([mi, m, 0.0, life])


func hit(pos: Vector3, lv: int, ex: bool, ch: String) -> void:
	var p := pos + Vector3(0, 0, 0.6)
	var size: float = [1.6, 1.5, 2.3, 2.9, 1.9][lv]
	flare(p, size, Color(1, 0.35, 0.15) if ex else Color(1.0, 0.8, 0.35), 0.16 + lv * 0.02, 9.0)
	if lv >= 2:
		flare(p, size * 1.5, Color(1, 0.6, 0.25), 0.3)
		burst(p, "spark", 10, 11.0)
	burst(p, "crumb", 5 + lv * 5, 4.0 + lv * 1.6)
	if lv >= 3 or ch == "fries":
		burst(p, "sauce", 6 + lv * 2, 5.0)


func block(pos: Vector3) -> void:
	flare(pos + Vector3(0, 0, 0.6), 1.3, Color(0.35, 0.7, 1.0), 0.2)
	burst(pos + Vector3(0, 0, 0.5), "crumb", 4, 3.0)


func sync_shots(sim: Sim) -> void:
	var seen := {}
	for s in sim.shots:
		var id := s.get_instance_id()
		seen[id] = true
		if not shot_nodes.has(id):
			var n := Node3D.new()
			var blob := Kit.add(n, Kit.ball(0.3 if s.ex else 0.22), Kit.mat(Color(0.95, 0.12, 0.05), 0.08, 0.02))
			blob.scale.x = 1.35
			var l := OmniLight3D.new()
			l.light_color = Color(1, 0.3, 0.1)
			l.light_energy = 2.5
			l.omni_range = 3.0
			n.add_child(l)
			var tr := CPUParticles3D.new()
			tr.mesh = Kit.ball(0.1)
			tr.material_override = sauce_mat
			tr.amount = 22
			tr.lifetime = 0.35
			tr.local_coords = false
			tr.spread = 180.0
			tr.initial_velocity_max = 1.0
			tr.gravity = Vector3(0, -5, 0)
			n.add_child(tr)
			n.position = Vector3(s.x, s.y, 0.1)
			add_child(n)
			shot_nodes[id] = n
		var node: Node3D = shot_nodes[id]
		node.position = Vector3(s.x, s.y + sin(s.life * 0.5) * 0.04, 0.1)
	for id in shot_nodes.keys():
		if not seen.has(id):
			shot_nodes[id].queue_free()
			shot_nodes.erase(id)


func super_tick(f: Sim.F, target: Sim.F) -> void:
	if f.ch == "drumstick":
		# boiling oil erupts around the spinning throw
		for i in 2:
			var a := randf() * TAU
			burst(Vector3(f.x + cos(a) * 1.3, 0.1, sin(a) * 0.9), "sauce" if i else "spark", 5, 9.0, Vector3.UP, 20.0)
		if f.t % 8 == 0:
			flare(Vector3(target.x, target.y + 0.9, 0.4), 2.6, Color(1.0, 0.5, 0.12), 0.3)
	elif f.ch == "wing":
		# chilli fire
		for i in 2:
			burst(Vector3(f.x + f.face * randf_range(0.2, 1.9), randf_range(0.4, 2.0), randf_range(-0.3, 0.5)), "spark" if i else "sauce", 6, 8.0, Vector3(f.face, 0.7, 0), 30.0)
		if f.t % 4 == 0:
			flare(Vector3(f.x + f.face * 1.2, randf_range(0.7, 1.8), 0.6), 2.2, Color(1.0, 0.22, 0.04), 0.2, 11.0)
	elif f.ch == "nugget":
		for i in 2:
			var a := randf() * TAU
			var p := Vector3(f.x + cos(a) * 1.4, randf_range(0.1, 2.6), sin(a) * 1.0)
			burst(p, "sauce" if i else "spark", 5, 7.0, Vector3(-sin(a), 0.8, cos(a)), 25.0)
		if f.t % 5 == 0:
			flare(Vector3(f.x, 1.2, 0.3), 5.0, Color(1.0, 0.4, 0.08), 0.35)
	elif f.ch == "pop":
		# the cup blows its top and it rains little chicken balls
		burst(Vector3(f.x, 1.5, 0.3), "crumb", 8, 10.0, Vector3.UP, 50.0)
		var ball := Kit.add(self, Kit.ball(randf_range(0.13, 0.24)), crumb_mat, Vector3(target.x + randf_range(-1.7, 1.7), 6.0 + randf() * 2.0, randf_range(-0.9, 0.9)))
		fallers.append([ball, 0.0])
		if f.t % 5 == 0:
			flare(Vector3(f.x + f.face * 0.8, randf_range(0.8, 1.9), 0.5), 2.8, Color(1.0, 0.75, 0.2), 0.25)
	else:
		for i in 2:
			var n := Kit.add(self, Kit.box(0.2, 1.7, 0.2), fry_mat, Vector3(target.x + randf_range(-1.8, 1.8), 7.0 + randf() * 2.0, randf_range(-0.9, 0.9)), Vector3(randf_range(-0.2, 0.2), randf() * 3, randf_range(-0.25, 0.25)))
			fallers.append([n, 0.0])


func clear() -> void:
	for f in fallers:
		f[0].queue_free()
	fallers.clear()


func _process(dt: float) -> void:
	for e in live:
		e[2] += dt
		e[1].set_shader_parameter("t", minf(1.0, e[2] / e[3]))
		if e[2] >= e[3]:
			e[0].queue_free()
	live = live.filter(func(e: Array) -> bool: return e[2] < e[3])
	for e in fallers:
		var n: Node3D = e[0]
		if e[1] == 0.0:
			n.position.y -= dt * 24.0
			if n.position.y < 0.6:
				e[1] = 0.001
				burst(Vector3(n.position.x, 0.1, n.position.z), "crumb", 5, 4.0)
		else:
			e[1] += dt
			if e[1] > 0.5:
				n.scale = Vector3.ONE * maxf(0.01, 1.0 - (e[1] - 0.5) * 5.0)
			if e[1] > 0.7:
				n.queue_free()
	fallers = fallers.filter(func(e: Array) -> bool: return e[1] <= 0.7)
