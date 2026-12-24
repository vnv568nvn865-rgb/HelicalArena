extends Node3D

const HALF := 4.0
const GAP := 2.6
const N := 1100
#const Nature := preload("res://scripts/nature_data.gd")
const Body := preload("res://scripts/body_controller.gd")
const Director := preload("res://scripts/match_director.gd")
const COLORS := [Color(0.95, 0.2, 0.2), Color(0.2, 0.5, 1.0), Color(1.0, 0.85, 0.1)]

var samples: Array[Vector3] = []
var dist: Array[float] = []
var length := 0.0
var hazards: Array = []
var coins: Array = []
var time := 0.0

func _ready() -> void:
	for child in get_children():
		child.free()
	get_viewport().msaa_3d = Viewport.MSAA_2X
	_make_path()
	_make_hazard_list()
	_build_sky()
	var ground := box(Vector3(800, 1, 800), Vector3(0, -2, 0), Color.WHITE)
	(ground.mesh as BoxMesh).material = _textured(Color(0.1, 0.26, 0.08), Color(0.3, 0.5, 0.15), 0.03)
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
	_build_zones()
	for c in coins:
		var disc := CylinderMesh.new()
		disc.top_radius = 0.45
		disc.bottom_radius = 0.45
		disc.height = 0.12
		disc.material = material(Color(1.0, 0.8, 0.1), true)
		c.node = mesh_node(disc, point(0, c.s, c.d) + Vector3(0, 0.9, 0))
		c.node.rotation.x = PI / 2.0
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
	# العقبات تزداد تنوعاً كلما اقتربت من المركز
	var pools := [["log", "boost", "gift"], ["mud", "hole", "gift", "log", "boulder"], ["hammer", "bridge", "boulder", "gift", "hole", "boost"]]
	var s := 30.0
	var k := 0
	while s < length - 30.0:
		var pool: Array = pools[mini(int(3.0 * s / length), 2)]
		var kind: String = pool[k % pool.size()]
		var d := 0.0 if kind == "bridge" else ((k * 2 + k / 3) % 3 - 1) * GAP
		hazards.append({"kind": kind, "s": s, "phase": k * 1.3, "d": d})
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
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.7
	mat.rim_enabled = not glow
	mat.rim = 0.4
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
	var dirt: Color = Color(0.45, 0.32, 0.2).lerp(COLORS[lane], 0.15)
	st.set_material(_textured(dirt.darkened(0.3), dirt.lightened(0.15), 0.12))
	var stones: Array = []
	var at := 1.0
	while at < length:
		if not _in_hole(at):
			for side in [-HALF - 0.1, HALF + 0.1]:
				var turn := Basis(Vector3.UP, at * 2.3 + side).scaled(Vector3.ONE * (0.8 + 0.3 * sin(at * 7.0 + side)))
				stones.append(Transform3D(turn, point(lane, at, side)))
		at += 1.3
	_scatter(_ball(0.35), stones, 0.1, Color(0.62, 0.62, 0.6).lerp(COLORS[lane], 0.3))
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
		if h.kind == "mud":
			node = box(Vector3(2.3, 0.08, 4.0), Vector3.ZERO, Color(0.25, 0.13, 0.05))
		elif h.kind == "bridge":
			node = box(Vector3(7.0, 0.1, 0.7), Vector3.ZERO, Color(0.75, 0.5, 0.25), true)
			for j in [-2.0, -1.0, 1.0, 2.0]:
				var plank := box(Vector3(7.0, 0.1, 0.7), Vector3.ZERO, Color(0.75, 0.5, 0.25), true)
				plank.reparent(node, false)
				plank.position = Vector3(0, 0, j)
		elif h.kind == "boulder":
			var ball := _ball(0.85)
			ball.material = material(Color(0.9, 0.3, 0.15), true)
			node = mesh_node(ball, Vector3.ZERO)
		elif h.kind == "gift":
			node = box(Vector3(1.1, 1.1, 1.1), Vector3.ZERO, Color(1.0, 0.6, 0.0), true)
		elif h.kind == "boost":
			node = box(Vector3(2.0, 0.1, 2.5), Vector3.ZERO, Color.CYAN, true)
		elif h.kind == "log":
			var log_mesh := CylinderMesh.new()
			log_mesh.top_radius = 0.45
			log_mesh.bottom_radius = 0.45
			log_mesh.height = 1.8
			log_mesh.material = material(Color(1.0, 0.85, 0.0), true)
			node = mesh_node(log_mesh, Vector3.ZERO)
			for j in [-0.55, 0.0, 0.55]:
				var band := _low(0.48, 0.48, 0.22)
				band.material = material(Color.BLACK)
				var stripe := mesh_node(band, Vector3.ZERO)
				stripe.reparent(node, false)
				stripe.position = Vector3(0, j, 0)
			# علامة تحذير على الأرض قبل الخشبة
			box(Vector3(1.8, 0.06, 0.6), point(lane, h.s - 8.0, h.d) + Vector3(0, 0.1, 0), Color(1.0, 0.2, 0.1), true).look_at(point(lane, h.s, h.d))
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
	time += delta
	for h in hazards:
		if h.kind == "gift":
			for lane in 3:
				h.nodes[lane].rotate_y(delta * 2.0)
		if h.kind == "log" or h.kind == "hammer" or h.kind == "boulder":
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
func _scatter(mesh: PrimitiveMesh, list: Array, lift: float, color: Color, custom: Material = null) -> void:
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
	river.material = _shader("""shader_type spatial;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float w = sin(wp.x * 0.8 + TIME * 2.0) * sin(wp.z * 0.7 - TIME * 1.5);
	ALBEDO = mix(vec3(0.01, 0.14, 0.3), vec3(0.35, 0.7, 0.85), smoothstep(0.55, 1.0, w));
	ROUGHNESS = 0.15;
}""")
	var water := mesh_node(river, Vector3(0, -1.45, 0))
	water.scale.y = 0.02
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pines: Array = []
	var oaks: Array = []
	var small: Array = []
	var rocks: Array = []
	var flowers: Array = []
	for i in 4500:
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
	var grass: Array = []
	for i in 3500:
		var lane := i % 3
		var at := rng.randf_range(0.0, length * 0.38)
		var away := rng.randf_range(HALF + 0.6, HALF + 6.0) * (1.0 if i % 2 == 0 else -1.0)
		var spot := point(lane, at, away)
		spot.y = -1.5
		grass.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.4)), spot))
	_plant("grass_large", grass, 2.2)
	var snow: Array = pines.filter(func(t): return Vector2(t.origin.x, t.origin.z).length() < 48.0)
	var cave := func(t): return absf(Vector2(t.origin.x, t.origin.z).length() - 70.0) <= 22.0
	var stones: Array = (pines + oaks).filter(cave)
	var outer := func(t): return Vector2(t.origin.x, t.origin.z).length() >= 92.0
	pines = pines.filter(outer)
	oaks = oaks.filter(outer)
	_plant("tree_pineTallA", _every(snow, 0), 5.0, true)
	_plant("tree_pineRoundC", _every(snow, 1), 4.5, true)
	_plant("rock_tallB", _every(stones, 0), 4.0)
	_plant("stone_tallC", _every(stones, 1), 4.0)
	_plant("tree_pineTallA", _every(pines, 0), 5.0)
	_plant("tree_pineRoundC", _every(pines, 1), 4.5)
	_plant("tree_oak", _every3(oaks, 0), 4.5)
	_plant("tree_detailed", _every3(oaks, 1), 4.5)
	_plant("tree_fat", _every3(oaks, 2), 4.5)
	_plant("plant_bushLarge", _every(small, 0), 2.8)
	_plant("grass_leafs", _every(small, 1), 3.0)
	_plant("rock_largeA", _every3(rocks, 0), 2.5)
	_plant("rock_largeC", _every3(rocks, 1), 2.5)
	_plant("stump_round", _every3(rocks, 2), 3.0)
	_plant("flower_redA", _every3(flowers, 0), 3.0)
	_plant("flower_yellowB", _every3(flowers, 1), 3.0)
	_plant("mushroom_redGroup", _every3(flowers, 2), 3.0)

func _every(list: Array, part: int) -> Array:
	var out: Array = []
	for i in range(part, list.size(), 2):
		out.append(list[i])
	return out

func _every3(list: Array, part: int) -> Array:
	var out: Array = []
	for i in range(part, list.size(), 3):
		out.append(list[i])
	return out

func _vectors(text: String) -> PackedVector3Array:
	var raw := Marshalls.base64_to_raw(text).to_float32_array()
	var out := PackedVector3Array()
	out.resize(raw.size() / 3)
	for i in out.size():
		out[i] = Vector3(raw[i * 3], raw[i * 3 + 1], raw[i * 3 + 2])
	return out

# يبني شكل نموذج Kenney بألوان موحدة، والأوراق تتمايل مع الريح
func _model(key: String, snowy: bool) -> ArrayMesh:
	var palette := {"leafsDark": Color(0.1, 0.4, 0.22), "leafsGreen": Color(0.33, 0.62, 0.18), "grass": Color(0.37, 0.64, 0.19), "woodBark": Color(0.47, 0.31, 0.18), "woodBarkDark": Color(0.33, 0.21, 0.13), "dirt": Color(0.5, 0.45, 0.43), "stone": Color(0.55, 0.57, 0.62)}
	var wind := Shader.new()
	wind.code = """shader_type spatial;
uniform vec3 tint : source_color;
void vertex() { VERTEX.x += sin(TIME * 1.6 + float(INSTANCE_ID) * 1.7) * 0.03 * VERTEX.y; }
void fragment() { ALBEDO = tint; ROUGHNESS = 1.0; }"""
	var mesh := ArrayMesh.new()
	for surf in Nature.DATA[key]:
		var title: String = surf[0]
		var leafy := title.begins_with("leafs") or title == "grass"
		var color: Color = palette.get(title, Color(surf[1][0], surf[1][1], surf[1][2]))
		if snowy and leafy:
			color = Color(0.88, 0.93, 1.0)
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _vectors(surf[2])
		arrays[Mesh.ARRAY_NORMAL] = _vectors(surf[3])
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat: Material
		if leafy:
			var moving := ShaderMaterial.new()
			moving.shader = wind
			moving.set_shader_parameter("tint", color)
			mat = moving
		else:
			var still := StandardMaterial3D.new()
			still.albedo_color = color
			still.roughness = 1.0
			mat = still
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	return mesh

func _plant(key: String, list: Array, size: float, snowy := false) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _model(key, snowy)
	mm.instance_count = list.size()
	for i in list.size():
		var t: Transform3D = list[i]
		mm.set_instance_transform(i, t.scaled_local(Vector3.ONE * size))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	if size < 3.5:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

# أرض كل منطقة وأقواس الكهف
func _build_zones() -> void:
	for zone in [[92.0, Color(0.28, 0.2, 0.2), -1.49], [48.0, Color(0.9, 0.93, 0.98), -1.47]]:
		var disc := _low(zone[0], zone[0], 0.02)
		disc.radial_segments = 64
		var tint: Color = zone[1]
		disc.material = _textured(tint.darkened(0.15), tint.lightened(0.08), 0.05)
		if zone[0] > 60.0:
			var ring := TorusMesh.new()
			ring.inner_radius = 80.0
			ring.outer_radius = 92.0
			ring.material = disc.material
			mesh_node(ring, Vector3(0, -1.48, 0)).scale.y = 0.02
		else:
			mesh_node(disc, Vector3(0, zone[2], 0))
	for lane in 3:
		var at := length * 0.55
		while at < length * 0.7:
			var p := point(lane, at, 0.0)
			var dir := point(lane, at + 1.0, 0.0) - p
			var yaw := atan2(-dir.x, -dir.z)
			var roof := box(Vector3(10.4, 1.2, 1.6), p + Vector3(0, 7.8, 0), Color(0.3, 0.24, 0.3))
			roof.rotation.y = yaw
			for side in [-4.8, 4.8]:
				box(Vector3(0.9, 9.0, 1.6), p + Vector3(side, 3.3, 0).rotated(Vector3.UP, yaw), Color(0.3, 0.24, 0.3)).rotation.y = yaw
			at += 9.0

# سماء متدرجة وغيوم وجبال بقمم ثلجية وصف أشجار بعيد
func _shader(code: String) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat

func _textured(from: Color, to: Color, scale_by: float) -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	var ramp := Gradient.new()
	ramp.set_color(0, from)
	ramp.set_color(1, to)
	var texture := NoiseTexture2D.new()
	texture.seamless = true
	texture.noise = noise
	texture.color_ramp = ramp
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = texture
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * scale_by
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

# سماء متحركة بغيوم وشمس وجبال، ثم الإضاءة
func _build_sky() -> void:
	var sky_mat := _shader("""shader_type sky;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.1) * 0.3 + noise(p * 4.3) * 0.15; }
void sky() {
	float y = EYEDIR.y;
	vec3 col = mix(vec3(0.62, 0.78, 0.9), vec3(0.06, 0.22, 0.6), clamp(y * 2.0, 0.0, 1.0));
	float sun = max(dot(EYEDIR, normalize(vec3(-0.45, 0.4, -0.8))), 0.0);
	col += vec3(1.0, 0.75, 0.4) * (pow(sun, 600.0) * 3.0 + pow(sun, 12.0) * 0.25);
	if (y > 0.0) {
		float cloud = smoothstep(0.5, 0.8, fbm(EYEDIR.xz / (y + 0.15) * 1.6 + TIME * 0.01));
		col = mix(col, vec3(1.0, 0.97, 0.94), cloud * smoothstep(0.02, 0.2, y));
	}
	vec2 around = normalize(EYEDIR.xz + vec2(0.0001));
	float far = 0.04 + 0.22 * fbm(around * 3.0 + 7.0);
	if (y < far) col = (y > far - 0.04 && far > 0.16) ? vec3(0.85, 0.89, 0.95) : vec3(0.18, 0.28, 0.45);
	float near = 0.01 + 0.09 * fbm(around * 6.0);
	if (y < near) col = vec3(0.03, 0.12, 0.08);
	COLOR = col;
}""")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.72, 1.0)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	env.fog_enabled = true
	env.fog_light_color = Color(0.65, 0.78, 0.9)
	env.fog_density = 0.0035
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 30, 0)
	sun.light_color = Color(1.0, 0.9, 0.7)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 55.0
	add_child(sun)
