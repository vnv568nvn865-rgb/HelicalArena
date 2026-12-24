extends Node3D

const HALF := 4.0
const GAP := 2.6
const N := 1100
const USE_MSAA_2X := false
const ASSETS_DIR := "res://assets"
const Body := preload("res://scripts/body_controller.gd")
const Director := preload("res://scripts/match_director.gd")
const COLORS := [Color(0.95, 0.2, 0.2), Color(0.2, 0.5, 1.0), Color(1.0, 0.85, 0.1)]

var samples: Array[Vector3] = []
var dist: Array[float] = []
var length := 0.0
var hazards: Array = []
var coins: Array = []
var time := 0.0

var _shared_noise: FastNoiseLite
var _mat_cache: Dictionary = {}
var _mesh_cache: Dictionary = {}
var _coin_mm: MultiMeshInstance3D
var _coin_rot := Basis().rotated(Vector3.RIGHT, PI / 2.0)

func _ready() -> void:
	for child in get_children():
		child.queue_free()

	get_viewport().msaa_3d = Viewport.MSAA_2X if USE_MSAA_2X else Viewport.MSAA_DISABLED

	_make_path()
	_make_hazard_list()
	_build_sky()

	var ground := box(Vector3(800, 1, 800), Vector3(0, -2, 0), Color.WHITE)
	(ground.mesh as BoxMesh).material = _textured_asset(
		"ground",
		Color(0.18, 0.36, 0.14),
		Color(0.38, 0.58, 0.22),
		0.03
	)

	for lane in 3:
		_build_road(lane)
		_build_lane_guides(lane)
		_build_lane_arches(lane)
		_build_hazards(lane)

	_build_hazard_beacons()
	_build_speed_gates()

	var plaza := CylinderMesh.new()
	plaza.top_radius = 13.0
	plaza.bottom_radius = 15.0
	plaza.height = 1.6
	plaza.radial_segments = 24
	plaza.rings = 1
	plaza.material = material(Color(0.84, 0.8, 0.72))
	mesh_node(plaza, Vector3(0, -1.05, 0))
	box(Vector3(0.75, 13, 0.75), Vector3(0, 5.5, 0), Color.GOLD, true)

	_build_forest()
	_build_zones()
	_build_coins_multimesh()

	var bodies: Array = []
	for i in 3:
		var b := Body.new()
		b.name = "Body_%d" % i
		add_child(b)
		b.setup(i, COLORS[i], self)
		bodies.append(b)

	var camera := Camera3D.new()
	camera.far = 900.0
	add_child(camera)
	camera.make_current()

	var director := Director.new()
	director.name = "MatchDirector"
	add_child(director)
	director.setup(bodies, camera, COLORS)

func _make_path() -> void:
	samples.clear()
	dist.clear()
	length = 0.0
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
	d *= lerpf(1.0, 0.55, clampf((s - (length - 60.0)) / 40.0, 0.0, 1.0))
	var side := (b - a).cross(Vector3.UP).normalized()
	return (p + side * d).rotated(Vector3.UP, lane * TAU / 3.0)

func _make_hazard_list() -> void:
	hazards.clear()
	coins.clear()
	var pools := [["log", "boost", "gift"], ["mud", "hole", "gift", "log", "boulder"], ["hammer", "bridge", "boulder", "gift", "hole", "boost"]]
	var s := 30.0
	var k := 0
	while s < length - 30.0:
		var pool: Array = pools[mini(int(3.0 * s / length), 2)]
		var kind: String = pool[k % pool.size()]
		var d := 0.0 if kind == "bridge" else ((k * 2 + k / 3) % 3 - 1) * GAP
		hazards.append({"kind": kind, "s": s, "phase": k * 1.3, "d": d, "nodes": {}})
		for c in 3:
			coins.append({"s": s + 9.0 + c * 3.0, "d": ((k + 1) % 3 - 1) * GAP, "taken": false, "node": null})
		s += 28.0
		k += 1

func offset_of(h: Dictionary) -> float:
	if h.kind == "boulder":
		return sin(time * 1.2 + h.phase) * GAP
	if h.kind == "hammer":
		return sin(time * 1.6 + h.phase) * GAP
	return h.d

func material(color: Color, glow := false) -> StandardMaterial3D:
	var key := "%s_%s" % [color.to_rgba32(), str(glow)]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.55
	mat.rim_enabled = false
	if glow:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 0.95
	_mat_cache[key] = mat
	return mat

func mesh_node(mesh: Mesh, pos: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	add_child(node)
	return node

func box(size: Vector3, pos: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var key := "box_%s_%s_%s" % [size, color.to_rgba32(), str(glow)]
	var mesh: BoxMesh
	if _mesh_cache.has(key):
		mesh = _mesh_cache[key]
	else:
		mesh = BoxMesh.new()
		mesh.size = size
		mesh.material = material(color, glow)
		_mesh_cache[key] = mesh
	return mesh_node(mesh, pos)

func _in_hole(s: float) -> bool:
	for h in hazards:
		if h.kind == "hole" and absf(s - h.s) < 1.8:
			return true
	return false

func _load_first_resource(base_name: String, exts: Array) -> Resource:
	for ext in exts:
		var path := "%s/%s.%s" % [ASSETS_DIR, base_name, ext]
		if ResourceLoader.exists(path):
			var res := ResourceLoader.load(path)
			if res != null:
				return res
	return null

func _load_road_mesh(lane: int) -> Mesh:
	var res := _load_first_resource("road_lane_%d" % lane, ["mesh", "tres", "res"])
	if res is Mesh:
		return res as Mesh
	return null

func _build_road(lane: int) -> void:
	var dirt: Color = Color(0.62, 0.5, 0.36).lerp(COLORS[lane], 0.18)
	var road_mat := _textured_asset("road_%d" % lane, dirt.darkened(0.15), dirt.lightened(0.28), 0.12)

	var road_mesh := _load_road_mesh(lane)
	if road_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var s := 0.0
		while s < length:
			var e := minf(s + 2.4, length)
			if not _in_hole((s + e) / 2.0):
				var q := [point(lane, s, -HALF), point(lane, s, HALF), point(lane, e, HALF), point(lane, e, -HALF)]
				for i in [0, 1, 2, 0, 2, 3]:
					st.set_normal(Vector3.UP)
					st.add_vertex(q[i])
			s = e
		road_mesh = st.commit()

	var road_node := mesh_node(road_mesh, Vector3.ZERO)
	if road_node.mesh != null and road_node.mesh.get_surface_count() > 0:
		road_node.material_override = road_mat

	var stones: Array = []
	var at := 1.0
	while at < length:
		if not _in_hole(at):
			for side in [-HALF - 0.1, HALF + 0.1]:
				var turn := Basis(Vector3.UP, at * 2.3 + side).scaled(Vector3.ONE * (0.8 + 0.3 * sin(at * 7.0 + side)))
				stones.append(Transform3D(turn, point(lane, at, side)))
		at += 3.9
	if not stones.is_empty():
		_scatter(_ball(0.35), stones, 0.1, Color(0.75, 0.75, 0.72).lerp(COLORS[lane], 0.35))

	var dash_transforms: Array[Transform3D] = []
	var m := 2.0
	while m < length - 2.0:
		if not _in_hole(m):
			for d in [-GAP / 2.0, GAP / 2.0]:
				var p := point(lane, m, d) + Vector3(0, 0.08, 0)
				var dir := point(lane, m + 1.0, d) - point(lane, m, d)
				var basis := Basis().rotated(Vector3.UP, atan2(-dir.x, -dir.z))
				dash_transforms.append(Transform3D(basis, p))
		m += 8.0
	if not dash_transforms.is_empty():
		var dash_mesh := BoxMesh.new()
		dash_mesh.size = Vector3(0.22, 0.08, 2.2)
		dash_mesh.material = material(Color.WHITE, true)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = dash_mesh
		mm.instance_count = dash_transforms.size()
		for i in dash_transforms.size():
			mm.set_instance_transform(i, dash_transforms[i])
		var mm_node := MultiMeshInstance3D.new()
		mm_node.multimesh = mm
		mm_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mm_node)

func _build_lane_guides(lane: int) -> void:
	var transforms: Array[Transform3D] = []
	var s := 6.0
	while s < length - 4.0:
		if not _in_hole(s):
			for side in [-HALF + 0.15, HALF - 0.15]:
				var p := point(lane, s, side) + Vector3(0, 0.14, 0)
				var ahead := point(lane, s + 1.0, side) - p
				var basis := Basis().rotated(Vector3.UP, atan2(-ahead.x, -ahead.z))
				transforms.append(Transform3D(basis, p))
		s += 14.0
	if transforms.is_empty():
		return

	var guide_mesh := BoxMesh.new()
	guide_mesh.size = Vector3(0.28, 0.16, 3.2)
	guide_mesh.material = material(COLORS[lane].lightened(0.35), true)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = guide_mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])

	var mm_node := MultiMeshInstance3D.new()
	mm_node.multimesh = mm
	mm_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mm_node)

func _build_lane_arches(lane: int) -> void:
	var transforms: Array[Transform3D] = []
	var s := 45.0
	while s < length - 25.0:
		if not _in_hole(s):
			var p := point(lane, s, 0.0)
			var ahead := point(lane, s + 1.0, 0.0) - p
			var yaw := atan2(-ahead.x, -ahead.z)
			var basis := Basis().rotated(Vector3.UP, yaw)
			transforms.append(Transform3D(basis, p + Vector3(0, 5.2, 0)))
		s += 85.0
	if transforms.is_empty():
		return

	var arch_mesh := BoxMesh.new()
	arch_mesh.size = Vector3(HALF * 2.25, 0.42, 0.65)
	arch_mesh.material = material(COLORS[lane].lightened(0.3), true)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = arch_mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])

	var mm_node := MultiMeshInstance3D.new()
	mm_node.multimesh = mm
	mm_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mm_node)

func _build_hazard_beacons() -> void:
	var transforms: Array[Transform3D] = []
	for h in hazards:
		if h.kind != "hole" and h.kind != "bridge":
			continue
		for lane in 3:
			var warn_s := maxf(h.s - 9.0, 0.0)
			var p := point(lane, warn_s, 0.0)
			var ahead := point(lane, warn_s + 1.0, 0.0) - p
			var basis := Basis().rotated(Vector3.UP, atan2(-ahead.x, -ahead.z))
			transforms.append(Transform3D(basis, p + Vector3(0, 0.35, 0)))
	if transforms.is_empty():
		return

	var beacon_mesh := BoxMesh.new()
	beacon_mesh.size = Vector3(HALF * 1.9, 0.16, 0.65)
	beacon_mesh.material = material(Color(1.0, 0.35, 0.1), true)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = beacon_mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])

	var mm_node := MultiMeshInstance3D.new()
	mm_node.multimesh = mm
	mm_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mm_node)

func _build_speed_gates() -> void:
	var transforms: Array[Transform3D] = []
	for h in hazards:
		if h.kind != "boost":
			continue
		for lane in 3:
			var p := point(lane, h.s, h.d)
			var ahead := point(lane, h.s + 1.0, h.d) - p
			var yaw := atan2(-ahead.x, -ahead.z)
			var basis := Basis().rotated(Vector3.UP, yaw)
			transforms.append(Transform3D(basis, p + Vector3(0, 2.3, 0)))
	if transforms.is_empty():
		return

	var gate_mesh := BoxMesh.new()
	gate_mesh.size = Vector3(2.9, 0.28, 0.45)
	gate_mesh.material = material(Color(0.2, 0.98, 1.0), true)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = gate_mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])

	var mm_node := MultiMeshInstance3D.new()
	mm_node.multimesh = mm
	mm_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mm_node)

func _build_coins_multimesh() -> void:
	if coins.is_empty():
		return
	var disc := CylinderMesh.new()
	disc.top_radius = 0.48
	disc.bottom_radius = 0.48
	disc.height = 0.14
	disc.radial_segments = 12
	disc.rings = 1
	disc.material = material(Color(1.0, 0.85, 0.15), true)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = disc
	mm.instance_count = coins.size()
	for i in coins.size():
		var c: Dictionary = coins[i]
		var pos := point(0, c.s, c.d) + Vector3(0, 0.95, 0)
		mm.set_instance_transform(i, Transform3D(_coin_rot, pos))

	_coin_mm = MultiMeshInstance3D.new()
	_coin_mm.multimesh = mm
	_coin_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_coin_mm)

func collect_coin(index: int) -> void:
	if _coin_mm == null or not is_instance_valid(_coin_mm) or _coin_mm.multimesh == null:
		return
	var mm := _coin_mm.multimesh
	if index >= 0 and index < mm.instance_count:
		mm.set_instance_transform(index, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0, -999, 0)))

func reset_coins() -> void:
	if _coin_mm == null or not is_instance_valid(_coin_mm) or _coin_mm.multimesh == null:
		return
	var mm := _coin_mm.multimesh
	for i in mini(coins.size(), mm.instance_count):
		var c: Dictionary = coins[i]
		var pos := point(0, c.s, c.d) + Vector3(0, 0.95, 0)
		mm.set_instance_transform(i, Transform3D(_coin_rot, pos))

func _build_hazards(lane: int) -> void:
	for h in hazards:
		if h.kind == "hole":
			continue
		var node: MeshInstance3D
		if h.kind == "mud":
			node = box(Vector3(2.3, 0.08, 4.0), Vector3.ZERO, Color(0.32, 0.18, 0.08))
		elif h.kind == "bridge":
			node = box(Vector3(7.0, 0.12, 0.7), Vector3.ZERO, Color(0.85, 0.58, 0.3), true)
			for j in [-2.0, -1.0, 1.0, 2.0]:
				var plank := box(Vector3(7.0, 0.12, 0.7), Vector3.ZERO, Color(0.85, 0.58, 0.3), true)
				plank.reparent(node, false)
				plank.position = Vector3(0, 0, j)
		elif h.kind == "boulder":
			var ball := _ball(0.85)
			ball.material = material(Color(1.0, 0.36, 0.18), true)
			node = mesh_node(ball, Vector3.ZERO)
		elif h.kind == "gift":
			node = box(Vector3(1.15, 1.15, 1.15), Vector3.ZERO, Color(1.0, 0.65, 0.08), true)
		elif h.kind == "boost":
			node = box(Vector3(2.3, 0.14, 2.9), Vector3.ZERO, Color.CYAN, true)
		elif h.kind == "log":
			var log_mesh := CylinderMesh.new()
			log_mesh.top_radius = 0.45
			log_mesh.bottom_radius = 0.45
			log_mesh.height = 1.8
			log_mesh.radial_segments = 10
			log_mesh.rings = 1
			log_mesh.material = material(Color(1.0, 0.88, 0.05), true)
			node = mesh_node(log_mesh, Vector3.ZERO)
			for j in [-0.55, 0.0, 0.55]:
				var band := _low(0.48, 0.48, 0.22)
				band.material = material(Color.BLACK)
				var stripe := mesh_node(band, Vector3.ZERO)
				stripe.reparent(node, false)
				stripe.position = Vector3(0, j, 0)
		else:
			node = box(Vector3(1.3, 1.3, 1.3), Vector3.ZERO, Color(0.85, 0.32, 1.0), true)
			var arm := box(Vector3(0.22, 3.0, 0.22), Vector3.ZERO, Color.LIGHT_GRAY)
			arm.reparent(node, false)
			arm.position = Vector3(0, 2.0, 0)
		if not h.has("nodes"):
			h["nodes"] = {}
		h.nodes[lane] = node
		_move_hazard(h, lane)

func _move_hazard(h: Dictionary, lane: int) -> void:
	var nodes: Dictionary = h.get("nodes", {})
	var node: MeshInstance3D = nodes.get(lane)
	if not is_instance_valid(node):
		return
	var d := offset_of(h)
	var a := point(lane, h.s, d)
	var ahead := point(lane, h.s + 1.0, d) - a
	var y := 0.1
	if h.kind == "boulder":
		y = 0.85
	elif h.kind == "gift":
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
	var dt := minf(delta, 0.1)
	time += dt
	for h in hazards:
		var nodes: Dictionary = h.get("nodes", {})
		if h.kind == "gift":
			for lane in 3:
				var n: Node3D = nodes.get(lane)
				if is_instance_valid(n):
					n.rotate_y(dt * 2.0)
		elif h.kind == "log" or h.kind == "hammer" or h.kind == "boulder":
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

func _scatter(mesh: PrimitiveMesh, list: Array, lift: float, color: Color, custom: Material = null) -> void:
	if list.is_empty():
		return
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	mesh.material = custom if custom else mat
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
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _build_forest() -> void:
	var pillar_transforms: Array[Transform3D] = []
	for lane in 3:
		for i in range(0, int(length), 18):
			var r := point(lane, i, 0.0)
			if r.y > 1.5:
				var h := r.y + 1.5
				var basis := Basis.IDENTITY.scaled(Vector3(0.8, h, 0.8))
				pillar_transforms.append(Transform3D(basis, Vector3(r.x, (r.y - 1.6) / 2.0, r.z)))

	if not pillar_transforms.is_empty():
		var p_mesh := BoxMesh.new()
		p_mesh.size = Vector3.ONE
		p_mesh.material = material(Color(0.52, 0.4, 0.28))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = p_mesh
		mm.instance_count = pillar_transforms.size()
		for i in pillar_transforms.size():
			mm.set_instance_transform(i, pillar_transforms[i])
		var mm_pillars := MultiMeshInstance3D.new()
		mm_pillars.multimesh = mm
		mm_pillars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mm_pillars)

	var river := TorusMesh.new()
	river.inner_radius = 68.0
	river.outer_radius = 78.0
	river.rings = 24
	river.ring_segments = 8
	river.material = _shader("""shader_type spatial;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float w = sin(wp.x * 0.8 + TIME * 2.0) * sin(wp.z * 0.7 - TIME * 1.5);
	ALBEDO = mix(vec3(0.05, 0.28, 0.48), vec3(0.45, 0.82, 0.95), smoothstep(0.55, 1.0, w));
	ROUGHNESS = 0.15;
}""")
	var water := mesh_node(river, Vector3(0, -1.45, 0))
	water.scale.y = 0.02

func _build_zones() -> void:
	var zone_defs := [
		["zone_cave", 92.0, Color(0.42, 0.34, 0.32), -1.49],
		["zone_snow", 48.0, Color(0.95, 0.97, 1.0), -1.47]
	]
	for zone in zone_defs:
		var tex_key: String = zone[0]
		var radius: float = zone[1]
		var tint: Color = zone[2]
		var y_pos: float = zone[3]
		var disc := _low(radius, radius, 0.02)
		disc.radial_segments = 32
		disc.material = _textured_asset(tex_key, tint.darkened(0.08), tint.lightened(0.12), 0.05)
		if radius > 60.0:
			var ring := TorusMesh.new()
			ring.inner_radius = 80.0
			ring.outer_radius = 92.0
			ring.rings = 24
			ring.ring_segments = 6
			ring.material = disc.material
			mesh_node(ring, Vector3(0, -1.48, 0)).scale.y = 0.02
		else:
			mesh_node(disc, Vector3(0, y_pos, 0))

	for lane in 3:
		var at := length * 0.55
		while at < length * 0.7:
			var p := point(lane, at, 0.0)
			var dir := point(lane, at + 1.0, 0.0) - p
			var yaw := atan2(-dir.x, -dir.z)
			var roof := box(Vector3(10.4, 1.2, 1.6), p + Vector3(0, 7.8, 0), Color(0.45, 0.38, 0.45))
			roof.rotation.y = yaw
			for side in [-4.8, 4.8]:
				box(Vector3(0.9, 9.0, 1.6), p + Vector3(side, 3.3, 0).rotated(Vector3.UP, yaw), Color(0.45, 0.38, 0.45)).rotation.y = yaw
			at += 9.0

func _shader(code: String) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat

func _textured_asset(tex_name: String, from: Color, to: Color, scale_by: float) -> StandardMaterial3D:
	var key := "tex_%s_%s_%s_%s" % [tex_name, from.to_rgba32(), to.to_rgba32(), str(scale_by)]
	if _mat_cache.has(key):
		return _mat_cache[key]

	var mat := StandardMaterial3D.new()
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * scale_by
	mat.roughness = 0.92
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var tex_res := _load_first_resource(tex_name, ["webp", "png", "jpg", "jpeg", "tres", "res"])
	if tex_res is Texture2D:
		mat.albedo_texture = tex_res as Texture2D
		_mat_cache[key] = mat
		return mat

	if _shared_noise == null:
		_shared_noise = FastNoiseLite.new()
		_shared_noise.frequency = 0.03
	var ramp := Gradient.new()
	ramp.set_color(0, from)
	ramp.set_color(1, to)
	var texture := NoiseTexture2D.new()
	texture.width = 96
	texture.height = 96
	texture.seamless = true
	texture.noise = _shared_noise
	texture.color_ramp = ramp
	mat.albedo_texture = texture
	_mat_cache[key] = mat
	return mat

func _build_sky() -> void:
	var sky_mat := _shader("""shader_type sky;
void sky() {
	float y = clamp(EYEDIR.y * 1.6 + 0.35, 0.0, 1.0);
	vec3 horizon = vec3(0.84, 0.92, 1.0);
	vec3 zenith = vec3(0.35, 0.65, 0.98);
	vec3 col = mix(horizon, zenith, y);
	float sun = max(dot(EYEDIR, normalize(vec3(-0.4, 0.55, -0.72))), 0.0);
	col += vec3(1.0, 0.95, 0.82) * pow(sun, 128.0) * 1.2;
	COLOR = col;
}""")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.95, 0.97, 1.0)
	env.ambient_light_energy = 1.65
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.15
	env.glow_enabled = false
	env.adjustment_enabled = false
	env.fog_enabled = false
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 28, 0)
	sun.light_color = Color(1.0, 0.98, 0.92)
	sun.light_energy = 2.6
	sun.shadow_enabled = false
	add_child(sun)
