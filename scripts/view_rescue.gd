extends Node

var _cam: Camera3D = null
var _director: Node = null
var _active_ring: MeshInstance3D = null
var _cam_mode: int = 0
var _body_materials: Array[StandardMaterial3D] = []

const BODY_COLORS := [
	Color(0.95, 0.25, 0.25, 1.0),
	Color(0.20, 0.85, 0.45, 1.0),
	Color(0.98, 0.78, 0.18, 1.0),
]

func _ready() -> void:
	add_to_group("view_rescue")
	call_deferred("_build_track_and_view")

func cycle_cam_mode() -> void:
	_cam_mode = (_cam_mode + 1) % 3
	_apply_camera(true, 1.0)

func _build_track_and_view() -> void:
	var root := get_parent()
	if root == null:
		return

	_director = root.get_node_or_null("MatchDirector")

	# إخفاء أي Floor قديم كان يظهر كمكعب أبيض
	var old_floor := root.get_node_or_null("Floor") as Node3D
	if old_floor != null:
		old_floor.visible = false

	# إزالة حلقات الدائرة القديمة إن وجدت
	var old_rings := root.get_node_or_null("ArenaRings")
	if old_rings != null:
		old_rings.queue_free()
	var old_goal := root.get_node_or_null("CenterGoal")
	if old_goal != null:
		old_goal.queue_free()

	# خلفية وإضاءة واضحة
	var env_node := _find_first_world_env(root)
	if env_node == null:
		env_node = WorldEnvironment.new()
		env_node.name = "TrackWorldEnvironment"
		root.add_child(env_node)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.08, 0.13, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.88, 1.0, 1.0)
	env.ambient_light_energy = 0.95
	env_node.environment = env

	if _find_first_light(root) == null:
		var light := DirectionalLight3D.new()
		light.name = "TrackSun"
		light.rotation_degrees = Vector3(-55.0, 20.0, 0.0)
		light.light_energy = 1.4
		root.add_child(light)

	_cam = _find_first_camera(root)
	if _cam == null:
		_cam = Camera3D.new()
		_cam.name = "TrackCamera"
		root.add_child(_cam)
	_cam.current = true

	_create_rectangle_track(root)
	_apply_body_materials(root)
	_create_active_ring(root)
	_apply_camera(true, 1.0)

func _process(delta: float) -> void:
	var root := get_parent()
	if root == null:
		return

	var active_idx := 0
	var time_left := 15.0
	if _director != null:
		if _director.get("active_body_index") != null:
			active_idx = int(_director.get("active_body_index"))
		if _director.get("time_until_swap") != null:
			time_left = float(_director.get("time_until_swap"))

	for i in range(_body_materials.size()):
		var mat := _body_materials[i]
		if mat != null:
			var active := (i == active_idx)
			mat.emission_enabled = active
			mat.emission_energy_multiplier = 1.45 if active else 0.0

	if _active_ring != null:
		var body := root.get_node_or_null("Body_%d" % active_idx) as Node3D
		if body != null:
			_active_ring.visible = true
			_active_ring.global_position = Vector3(body.global_position.x, 0.25, body.global_position.z)
			var rmat := _active_ring.material_override as StandardMaterial3D
			if rmat != null:
				var col := BODY_COLORS[active_idx] if active_idx < BODY_COLORS.size() else Color.WHITE
				rmat.albedo_color = col
				rmat.emission = col
				rmat.emission_energy_multiplier = 2.6 if time_left <= 3.0 else 1.6

	_apply_camera(false, delta)

func _apply_camera(instant: bool, delta: float) -> void:
	if _cam == null:
		return
	var desired_pos := Vector3(0.0, 26.0, 36.0)
	var look_target := Vector3(0.0, 0.0, -2.0)

	if _cam_mode == 1:
		desired_pos = Vector3(0.0, 46.0, 4.0)
		look_target = Vector3(0.0, 0.0, 0.0)
	elif _cam_mode == 2:
		desired_pos = Vector3(0.0, 12.0, 38.0)
		look_target = Vector3(0.0, 1.0, -14.0)

	if instant:
		_cam.global_position = desired_pos
	else:
		_cam.global_position = _cam.global_position.lerp(desired_pos, min(1.0, delta * 8.0))
	_cam.look_at(look_target, Vector3.UP)

func _create_rectangle_track(root: Node) -> void:
	var old := root.get_node_or_null("RaceTrack")
	if old != null:
		old.queue_free()

	var track := Node3D.new()
	track.name = "RaceTrack"

	# سطح المضمار المستطيل
	var deck := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(24.0, 0.4, 56.0)
	deck.mesh = box
	deck.position = Vector3(0.0, -0.2, 0.0)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.14, 0.17, 0.23, 1.0)
	dmat.roughness = 0.85
	deck.material_override = dmat
	track.add_child(deck)

	# خطوط المسارات الـ 3
	var lane_xs := [-6.5, 0.0, 6.5]
	for i in range(3):
		var stripe := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(0.35, 0.05, 48.0)
		stripe.mesh = sbox
		stripe.position = Vector3(lane_xs[i], 0.03, 0.0)
		var smat := StandardMaterial3D.new()
		smat.albedo_color = BODY_COLORS[i].lerp(Color.WHITE, 0.35)
		smat.emission_enabled = true
		smat.emission = BODY_COLORS[i]
		smat.emission_energy_multiplier = 0.45
		stripe.material_override = smat
		track.add_child(stripe)

	# خط البداية وخط النهاية
	_add_gate_bar(track, 22.0, Color(0.3, 0.85, 1.0, 1.0))
	_add_gate_bar(track, -22.0, Color(1.0, 0.9, 0.25, 1.0))

	# حواف جانبية للمستطيل
	for side in [-12.2, 12.2]:
		var rail := MeshInstance3D.new()
		var rbox := BoxMesh.new()
		rbox.size = Vector3(0.7, 1.4, 56.0)
		rail.mesh = rbox
		rail.position = Vector3(side, 0.7, 0.0)
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.32, 0.42, 0.58, 1.0)
		rail.material_override = rmat
		track.add_child(rail)

	root.add_child(track)

func _add_gate_bar(parent: Node3D, z_pos: float, col: Color) -> void:
	var bar := MeshInstance3D.new()
	var gbox := BoxMesh.new()
	gbox.size = Vector3(23.0, 0.12, 1.2)
	bar.mesh = gbox
	bar.position = Vector3(0.0, 0.06, z_pos)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.4
	bar.material_override = mat
	parent.add_child(bar)

func _apply_body_materials(root: Node) -> void:
	_body_materials.clear()
	for i in range(BODY_COLORS.size()):
		var body_mesh := root.get_node_or_null("Body_%d/MeshInstance3D" % i) as MeshInstance3D
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = BODY_COLORS[i]
		bmat.emission = BODY_COLORS[i]
		if body_mesh != null:
			body_mesh.material_override = bmat
		_body_materials.append(bmat)

func _create_active_ring(root: Node) -> void:
	var old := root.get_node_or_null("ActiveBodyRing")
	if old != null:
		old.queue_free()

	var ring := MeshInstance3D.new()
	ring.name = "ActiveBodyRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 1.65
	torus.outer_radius = 2.05
	ring.mesh = torus

	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true
	mat.emission_energy_multiplier = 1.6
	ring.material_override = mat
	root.add_child(ring)
	_active_ring = ring

func _find_first_world_env(node: Node) -> WorldEnvironment:
	if node is WorldEnvironment:
		return node as WorldEnvironment
	for child in node.get_children():
		var found := _find_first_world_env(child)
		if found != null:
			return found
	return null

func _find_first_light(node: Node) -> DirectionalLight3D:
	if node is DirectionalLight3D:
		return node as DirectionalLight3D
	for child in node.get_children():
		var found := _find_first_light(child)
		if found != null:
			return found
	return null

func _find_first_camera(node: Node) -> Camera3D:
	if node is Camera3D:
		return node as Camera3D
	for child in node.get_children():
		var found := _find_first_camera(child)
		if found != null:
			return found
	return null
