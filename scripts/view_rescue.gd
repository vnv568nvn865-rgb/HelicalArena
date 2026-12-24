extends Node3D

const HALF := 4.0
const GAP := 2.6
const N := 1100
const Body := preload("res://scripts/body_controller.gd")
const Director := preload("res://scripts/match_director.gd")
const COLORS := [Color(0.95, 0.2, 0.2), Color(0.2, 0.5, 1.0), Color(1.0, 0.85, 0.1)]

var samples: Array[Vector3] = []
var dist: Array[float] = []
var length := 0.0
var hazards: Array = []
var time := 0.0

func _ready() -> void:
	for child in get_children():
		child.free()
	_make_path()
	_make_hazard_list()
	_build_sky()
	box(Vector3(800, 1, 800), Vector3(0, -2, 0), Color(0.12, 0.3, 0.13))
	for lane in 3:
		_build_road(lane)
		_build_hazards(lane)
	var plaza := CylinderMesh.new()
	plaza.top_radius = 13.0
	plaza.bottom_radius = 15.0
	plaza.height = 1.6
	plaza.material = material(Color(0.7, 0.66, 0.55))
	mesh_node(plaza, Vector3(0, -1.05, 0))
	box(Vector3(0.6, 12, 0.6), Vector3(0, 5, 0), Color.GOLD, true)
	_build_forest()
	var bodies: Array = []
	for i in 3:
		var b := Body.new()
		b.name = "Body_%d" % i
		add_child(b)
		b.setup(i, COLORS[i], self)
		bodies.append(b)
	var camera := Camera3D.new()
	camera.far = 1200.0
	add_child(camera)
	camera.make_current()
	var director := Director.new()
	director.name = "MatchDirector"
	add_child(director)
	director.setup(bodies, camera, COLORS)

# مسار حلزوني واحد يُدوَّر 120 درجة لكل لاعب، فالأطوال متساوية
func _make_path() -> void:
	for i in N + 1:
		var t := float(i) / N
		var r := lerpf(150.0, 4.0, t)
		var p := Vector3(cos(t * TAU * 2.5) * r, 3.0 - 3.0 * cos(t * TAU * 6.0), sin(t * TAU * 2.5) * r)
		if i > 0:
			length += p.distance_to(samples[i - 1])
		samples.append(p)
		dist.append(length)

func point(lane: int, s: float, d: float) -> Vector3:
	s = clampf(s, 0.0, length)
	var i := clampi(dist.bsearch(s), 1, N)
	var a := samples[i - 1]
	var b := samples[i]
	var p := a.lerp(b, (s - dist[i - 1]) / maxf(dist[i] - dist[i - 1], 0.001))
	d *= lerpf(1.0, 0.55, clampf((s - (length - 60.0)) / 40.0, 0.0, 1.0))  # المسار يضيق قرب المركز
	var side := (b - a).cross(Vector3.UP).normalized()
	return (p + side * d).rotated(Vector3.UP, lane * TAU / 3.0)

func _make_hazard_list() -> void:
	var kinds := ["boost", "log", "gift", "hole", "hammer"]
	var s := 30.0
	var k := 0
	while s < length - 30.0:
		hazards.append({"kind": kinds[k % 5], "s": s, "phase": k * 1.3, "d": ((k * 2 + k / 3) % 3 - 1) * GAP})
		s += 28.0
		k += 1

func offset_of(h: Dictionary) -> float:
	if h.kind == "hammer":
		return sin(time * 1.6 + h.phase) * GAP
	return h.d

func material(color: Color, glow := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 0.5
	return mat

func mesh_node(mesh: Mesh, pos: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	add_child(node)
	return node

func box(size: Vector3, pos: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material(color, glow)
	return mesh_node(mesh, pos)

func _in_hole(s: float) -> bool:
	for h in hazards:
		if h.kind == "hole" and absf(s - h.s) < 1.8:
			return true
	return false

func _build_road(lane: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := 0.0
	while s < length:
		var e := minf(s + 1.2, length)
		if not _in_hole((s + e) / 2.0):
			var q := [point(lane, s, -HALF), point(lane, s, HALF), point(lane, e, HALF), point(lane, e, -HALF)]
			for i in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3.UP)
				st.add_vertex(q[i])
		s = e
	st.set_material(material(COLORS[lane].darkened(0.55)))
	mesh_node(st.commit(), Vector3.ZERO)
	# خطوط متقطعة تفصل المسارات الثلاثة
	var m := 2.0
	while m < length - 2.0:
		if not _in_hole(m):
			for d in [-GAP / 2.0, GAP / 2.0]:
				var dash := box(Vector3(0.15, 0.05, 1.8), point(lane, m, d) + Vector3(0, 0.05, 0), Color.WHITE, true)
				var dir := point(lane, m + 1.0, d) - point(lane, m, d)
				dash.rotation.y = atan2(-dir.x, -dir.z)
		m += 5.0

func _build_hazards(lane: int) -> void:
	for h in hazards:
		if h.kind == "hole":
			continue
		var node: MeshInstance3D
		if h.kind == "gift":
			node = box(Vector3(1.1, 1.1, 1.1), Vector3.ZERO, Color(1.0, 0.6, 0.0), true)
		elif h.kind == "boost":
			node = box(Vector3(2.0, 0.1, 2.5), Vector3.ZERO, Color.CYAN, true)
		elif h.kind == "log":
			var log_mesh := CylinderMesh.new()
			log_mesh.top_radius = 0.45
			log_mesh.bottom_radius = 0.45
			log_mesh.height = 1.8
			log_mesh.material = material(Color(0.45, 0.25, 0.1))
			node = mesh_node(log_mesh, Vector3.ZERO)
		else:
			node = box(Vector3(1.3, 1.3, 1.3), Vector3.ZERO, Color(0.75, 0.2, 0.9), true)
			var arm := box(Vector3(0.2, 3.0, 0.2), Vector3.ZERO, Color.GRAY)
			arm.reparent(node, false)
			arm.position = Vector3(0, 2.0, 0)
		if not h.has("nodes"):
			h["nodes"] = {}
		h.nodes[lane] = node
		_move_hazard(h, lane)

func _move_hazard(h: Dictionary, lane: int) -> void:
	var node: MeshInstance3D = h.nodes[lane]
	var d := offset_of(h)
	var a := point(lane, h.s, d)
	var ahead := point(lane, h.s + 1.0, d) - a
	var y := 0.1
	if h.kind == "gift":
		y = 0.9
	elif h.kind == "log":
		y = 0.5
	elif h.kind == "hammer":
		y = 1.0
	node.position = a + Vector3(0, y, 0)
	node.rotation = Vector3(0, atan2(-ahead.x, -ahead.z), 0)
	if h.kind == "log":
		node.rotation.z = PI / 2.0

func _process(delta: float) -> void:
	time += delta
	for h in hazards:
		if h.kind == "gift":
			for lane in 3:
				h.nodes[lane].rotate_y(delta * 2.0)
		if h.kind == "log" or h.kind == "hammer":
			for lane in 3:
				_move_hazard(h, lane)

func _low(top: float, bottom: float, height: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = 7
	m.rings = 1
	return m

func _ball(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 1.7
	m.radial_segments = 7
	m.rings = 4
	return m

# يزرع نسخاً كثيرة من شكل واحد بأحجام وألوان مختلفة
func _scatter(mesh: PrimitiveMesh, list: Array, lift: float, color: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		var t: Transform3D = list[i]
		mm.set_instance_transform(i, t.translated_local(Vector3(0, lift, 0)))
		mm.set_instance_color(i, color.darkened((i % 7) * 0.05))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	add_child(node)

func _build_forest() -> void:
	var used := {}
	for lane in 3:
		for i in range(0, int(length), 3):
			var r := point(lane, i, 0.0)
			used[Vector2i(floori(r.x / 4.0), floori(r.z / 4.0))] = true
			# أعمدة الجسور تحت الأجزاء المرتفعة
			if i % 18 == 0 and r.y > 1.5:
				box(Vector3(0.8, r.y + 1.5, 0.8), Vector3(r.x, (r.y - 1.6) / 2.0, r.z), Color(0.4, 0.3, 0.2))
	var river := TorusMesh.new()
	river.inner_radius = 68.0
	river.outer_radius = 78.0
	river.material = material(Color(0.15, 0.45, 0.75), true)
	var water := mesh_node(river, Vector3(0, -1.45, 0))
	water.scale.y = 0.02
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pines: Array = []
	var oaks: Array = []
	var small: Array = []
	var rocks: Array = []
	var flowers: Array = []
	for i in 6000:
		var p := Vector3(rng.randf_range(-200, 200), -1.5, rng.randf_range(-200, 200))
		var cell := Vector2i(floori(p.x / 4.0), floori(p.z / 4.0))
		var radius := Vector2(p.x, p.z).length()
		if radius < 18.0 or (radius > 66.0 and radius < 80.0):
			continue
		var close := false
		for x in range(-1, 2):
			for z in range(-1, 2):
				if used.has(cell + Vector2i(x, z)):
					close = true
		var scale_by := rng.randf_range(0.7, 1.5)
		var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scale_by), p)
		if used.has(cell):
			continue
		if close or i % 3 == 0:
			(flowers if i % 5 == 0 else small).append(t)
		elif i % 11 == 0:
			rocks.append(t)
		elif sin(p.x * 0.04) + cos(p.z * 0.05) > 0.0:
			pines.append(t)
		else:
			oaks.append(t)
	var bark := Color(0.36, 0.22, 0.11)
	_scatter(_low(0.25, 0.4, 2.4), pines, 1.2, bark)
	_scatter(_low(0.0, 2.2, 3.0), pines, 3.2, Color(0.07, 0.3, 0.16))
	_scatter(_low(0.0, 1.7, 2.6), pines, 4.6, Color(0.1, 0.38, 0.18))
	_scatter(_low(0.0, 1.1, 2.2), pines, 5.9, Color(0.14, 0.45, 0.2))
	_scatter(_low(0.3, 0.5, 3.0), oaks, 1.5, bark)
	_scatter(_ball(2.0), oaks, 4.0, Color(0.25, 0.55, 0.15))
	_scatter(_ball(1.3), oaks, 5.4, Color(0.36, 0.64, 0.18))
	_scatter(_ball(0.6), small, 0.3, Color(0.2, 0.5, 0.14))
	_scatter(_ball(1.0), rocks, 0.3, Color(0.5, 0.5, 0.52))
	_scatter(_ball(0.22), flowers, 0.25, Color(1.0, 0.75, 0.85))

# سماء متدرجة وغيوم وجبال بقمم ثلجية وصف أشجار بعيد
func _build_sky() -> void:
	var img := Image.create(1024, 512, false, Image.FORMAT_RGB8)
	for y in 512:
		img.fill_rect(Rect2i(0, y, 1024, 1), Color(0.2, 0.45, 0.85).lerp(Color(0.8, 0.9, 1.0), clampf(y / 256.0, 0.0, 1.0)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for c in 30:
		var at := Vector2i(rng.randi_range(0, 960), rng.randi_range(110, 200))
		for puff in 6:
			img.fill_rect(Rect2i(at.x + puff * 9, at.y - (puff % 3) * 4, 22, 9), Color(0.97, 0.98, 1.0))
	for x in 1024:
		var a := TAU * x / 1024.0
		var peak := int(212 + 24 * sin(a * 5.0) + 12 * sin(a * 13.0) + 4 * sin(a * 47.0))
		var near := int(244 + 8 * sin(a * 9.0 + 1.0)) - (x % 7) * 2
		img.fill_rect(Rect2i(x, peak, 1, 512 - peak), Color(0.36, 0.44, 0.6))
		if peak < 205:
			img.fill_rect(Rect2i(x, peak, 1, 205 - peak), Color.WHITE)
		img.fill_rect(Rect2i(x, near, 1, 512 - near), Color(0.08, 0.24, 0.14))
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = ImageTexture.create_from_image(img)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.82, 1.0)
	env.ambient_light_energy = 0.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.7, 0.82, 0.9)
	env.fog_density = 0.004
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.light_color = Color(1.0, 0.93, 0.78)
	sun.light_energy = 1.2
	add_child(sun)
