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
	box(Vector3(12, 1, 12), Vector3(0, -0.7, 0), Color.WHITE, true)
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
	var side := (b - a).cross(Vector3.UP).normalized()
	return (p + side * d).rotated(Vector3.UP, lane * TAU / 3.0)

func _make_hazard_list() -> void:
	var kinds := ["boost", "log", "hole", "hammer"]
	var s := 30.0
	var k := 0
	while s < length - 30.0:
		hazards.append({"kind": kinds[k % 4], "s": s, "phase": k * 1.3, "d": ((k * 2 + k / 3) % 3 - 1) * GAP})
		s += 32.0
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
		if h.kind == "boost":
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
	if h.kind == "log":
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
		if h.kind == "log" or h.kind == "hammer":
			for lane in 3:
				_move_hazard(h, lane)

func _build_forest() -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.3
	trunk.bottom_radius = 0.4
	trunk.height = 2.0
	trunk.material = material(Color(0.35, 0.2, 0.1))
	var leaves := CylinderMesh.new()
	leaves.top_radius = 0.0
	leaves.bottom_radius = 2.0
	leaves.height = 4.5
	leaves.material = material(Color(0.08, 0.38, 0.17))
	var road: Array[Vector3] = []
	for lane in 3:
		for i in range(0, int(length), 4):
			road.append(point(lane, i, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var spots: Array[Vector3] = []
	while spots.size() < 600:
		var p := Vector3(rng.randf_range(-185, 185), -1.5, rng.randf_range(-185, 185))
		var free := true
		for r in road:
			if Vector2(p.x - r.x, p.z - r.z).length_squared() < 49.0:
				free = false
				break
		if free:
			spots.append(p)
	for part in [[trunk, 1.0], [leaves, 4.0]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part[0]
		mm.instance_count = spots.size()
		for i in spots.size():
			mm.set_instance_transform(i, Transform3D(Basis(), spots[i] + Vector3(0, part[1], 0)))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		add_child(node)

# أفق مرسوم: سماء وسلسلتا جبال
func _build_sky() -> void:
	var img := Image.create(1024, 512, false, Image.FORMAT_RGB8)
	img.fill(Color(0.45, 0.7, 0.95))
	for x in 1024:
		var a := TAU * x / 1024.0
		var far := int(205 + 22 * sin(a * 5.0) + 12 * sin(a * 13.0))
		var near := int(235 + 14 * sin(a * 9.0 + 1.0) + 8 * sin(a * 31.0))
		img.fill_rect(Rect2i(x, far, 1, 512 - far), Color(0.35, 0.45, 0.65))
		img.fill_rect(Rect2i(x, near, 1, 512 - near), Color(0.1, 0.28, 0.18))
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = ImageTexture.create_from_image(img)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.5
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	add_child(sun)
