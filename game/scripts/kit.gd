class_name Kit
extends RefCounted
## Procedural meshes and materials shared by fighters, stage and effects.

static var _crumb: NoiseTexture2D


static func crumb_normal() -> NoiseTexture2D:
	if _crumb == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
		n.frequency = 0.045
		_crumb = NoiseTexture2D.new()
		_crumb.width = 256
		_crumb.height = 256
		_crumb.seamless = true
		_crumb.as_normal_map = true
		_crumb.bump_strength = 7.0
		_crumb.noise = n
	return _crumb


static func outline(w := 0.022) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.09, 0.03, 0.02)
	m.cull_mode = BaseMaterial3D.CULL_FRONT
	m.grow = true
	m.grow_amount = w
	return m


static func mat(c: Color, rough := 0.6, line := 0.022, crumbs := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.6
	if crumbs:
		m.normal_enabled = true
		m.normal_texture = crumb_normal()
		m.normal_scale = 1.6
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 1.1
	if line > 0.0:
		m.next_pass = outline(line)
	return m


static func glow(c: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m


static func add(parent: Node3D, mesh: Mesh, m: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func ball(r: float, sy := 1.0) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0 * sy
	s.radial_segments = 24
	s.rings = 12
	return s


static func tube(r0: float, r1: float, h: float, sides := 20) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = r0
	c.top_radius = r1
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return c


## An adventure weapon, held at the origin and pointing up. `trim` colours the grip by rarity.
static func weapon(k: String, trim: Color) -> Node3D:
	var n := Node3D.new()
	var steel := mat(Color(0.78, 0.81, 0.86), 0.22, 0.014)
	steel.metallic = 0.35
	var grip := mat(trim, 0.4, 0.014)
	match k:
		"fork":
			add(n, tube(0.05, 0.05, 0.5, 10), grip, Vector3(0, -0.05, 0))
			add(n, tube(0.035, 0.035, 0.4, 10), steel, Vector3(0, 0.38, 0))
			add(n, box(0.3, 0.09, 0.05), steel, Vector3(0, 0.6, 0))
			for i in 4:
				add(n, tube(0.026, 0.01, 0.36, 8), steel, Vector3(-0.129 + i * 0.086, 0.8, 0))
		"spatula":
			add(n, tube(0.055, 0.055, 0.4, 10), grip)
			add(n, tube(0.035, 0.035, 0.25, 10), steel, Vector3(0, 0.3, 0))
			add(n, box(0.5, 0.46, 0.04), steel, Vector3(0, 0.62, 0))
			for i in 3:
				add(n, box(0.05, 0.28, 0.05), mat(Color(0.12, 0.09, 0.09), 0.8, 0.0), Vector3(-0.13 + i * 0.13, 0.62, 0))
		"knives":
			add(n, tube(0.05, 0.05, 0.26, 10), grip)
			add(n, box(0.15, 0.4, 0.03), steel, Vector3(0, 0.33, 0))
			var tip := PrismMesh.new()
			tip.size = Vector3(0.15, 0.16, 0.03)
			tip.left_to_right = 0.0
			add(n, tip, steel, Vector3(0, 0.61, 0))
	return n


## Lumpy closed blob. `bites` are Vector4(x, y, z, radius) scooped out, showing pale meat.
static func blob(size: Vector3, lump: float, seed_value: int, bites: Array = [], meat := Color(1.0, 0.9, 0.72)) -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = 0.9
	n.fractal_octaves = 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 30
	var cols := 44
	for r in rows + 1:
		for c in cols:
			var th := PI * r / rows
			var ph := TAU * c / cols
			var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var v := d * (1.0 + n.get_noise_3dv(d * 1.6) * lump) * size
			var col := Color.WHITE
			for b: Vector4 in bites:
				var bc := Vector3(b.x, b.y, b.z)
				if v.distance_to(bc) < b.w:
					v = bc + (Vector3.ZERO - bc).normalized().lerp((v - bc).normalized(), 0.75).normalized() * b.w
					if v.length() > size.x * 1.3:
						v = d * size * 0.7
					col = meat
			st.set_color(col)
			st.add_vertex(v)
	for r in rows:
		for c in cols:
			var a := r * cols + c
			var b := r * cols + (c + 1) % cols
			for i in [a, a + cols, b, b, a + cols, b + cols]:
				st.add_index(i)
	st.generate_normals()
	return st.commit()
