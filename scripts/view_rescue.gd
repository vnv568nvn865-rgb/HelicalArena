extends Node

var _cam: Camera3D = null
var _director: Node = null
var _goal_mesh: MeshInstance3D = null
var _active_ring: MeshInstance3D = null
var _cam_mode: int = 0 # 0: مائلة ثابتة, 1: علوية واسعة, 2: قريبة ثابتة
var _body_materials: Array[StandardMaterial3D] = []

const BODY_COLORS := [
	Color(0.95, 0.25, 0.25, 1.0), # Body_0 أحمر
	Color(0.20, 0.85, 0.45, 1.0), # Body_1 أخضر
	Color(0.98, 0.78, 0.18, 1.0), # Body_2 أصفر
]

func _ready() -> void:
	call_deferred("_ensure_view_setup")

func cycle_cam_mode() -> void:
	_cam_mode = (_cam_mode + 1) % 3
	_apply_camera_preset(true, 1.0)

func _ensure_view_setup() -> void:
	var root := get_parent()
	if root == null:
		return

	_director = root.get_node_or_null("MatchDirector")

	var env_node := _find_first_world_env(root)
	if env_node == null:
		env_node = WorldEnvironment.new()
		env_node.name = "RescueWorldEnvironment"
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.08, 0.10, 0.16, 1.0)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.85, 0.9, 1.0, 1.0)
		env.ambient_light_energy = 1.0
		env_node.environment = env
		root.add_child(env_node)

	if _find_first_light(root) == null:
		var light := DirectionalLight3D.new()
		light.name = "RescueSun"
		light.rotation_degrees = Vector3(-52.0, 32.0, 0.0)
		light.light_energy = 1.5
		root.add_child(light)

	_cam = _find_first_camera(root)
	if _cam == null:
		_cam = Camera3D.new()
		_cam.name = "RescueCamera"
		root.add_child(_cam)
	_cam.current = true

	_hide_fullscreen_white_rects(root)
	_separate_overlapping_bodies(root)
	_apply_debug_materials(root)
	_create_center_goal(root)
	_create_arena_rings(root)
	_create_active_ring(root)
	_apply_camera_preset(true, 1.0)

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

	_update_active_body_feedback(root, active_idx, time_left)
	_apply_camera_preset(false, delta)

func _apply_camera_preset(instant: bool, delta: float) -> void:
	if _cam == null:
		return

	var desired_pos := Vector3(0.0, 26.0, 22.0)
	var look_target := Vector3(0.0, 0.5, 0.0)

	if _cam_mode == 1:
		desired_pos = Vector3(0.0, 38.0, 0.01)
		look_target = Vector3(0.0, 0.0, 0.0)
	elif _cam_mode == 2:
		desired_pos = Vector3(0.0, 17.5, 16.0)
		look_target = Vector3(0.0, 0.6, 0.0)

	if instant:
		_cam.global_position = desired_pos
	else:
		_cam.global_position = _cam.global_position.lerp(desired_pos, min(1.0, delta * 6.0))

	_cam.look_at(look_target, Vector3.UP)

func _separate_overlapping_bodies(root: Node) -> void:
	var bodies: Array[Node3D] = []
	for i in range(3):
		var b := root.get_node_or_null("Body_%d" % i) as Node3D
		if b != null:
			b.scale = Vector3.ONE
			bodies.append(b)

	if bodies.size() < 2:
		return

	var too_close := false
	for i in range(bodies.size()):
		for j in range(i + 1, bodies.size()):
			if bodies[i].global_position.distance_to(bodies[j].global_position) < 6.0:
				too_close = true
				break

	if too_close:
		var radius := 13.0
		for i in range(bodies.size()):
			var angle := (TAU / float(bodies.size())) * float(i) - PI * 0.5
			bodies[i].global_position = Vector3(cos(angle) * radius, 1.5, sin(angle) * radius)

func _update_active_body_feedback(root: Node, active_idx: int, time_left: float) -> void:
	for i in range(_body_materials.size()):
		var mat := _body_materials[i]
		if mat == null:
			continue
		var is_active := (i == active_idx)
		mat.emission_enabled = is_active
		mat.emission_energy_multiplier = 1.45 if is_active else 0.0

	if _active_ring != null:
		var active_body := root.get_node_or_null("Body_%d" % active_idx) as Node3D
		if active_body != null:
			_active_ring.visible = true
			_active_ring.global_position = Vector3(active_body.global_position.x, 0.64, active_body.global_position.z)
			var rmat := _active_ring.material_override as StandardMaterial3D
			if rmat != null:
				var col := BODY_COLORS[active_idx] if active_idx < BODY_COLORS.size() else Color.WHITE
				rmat.albedo_color = col
				rmat.emission = col
				rmat.emission_energy_multiplier = 2.6 if time_left <= 3.0 else 1.7

	if _goal_mesh != null:
		var gmat := _goal_mesh.material_override as StandardMaterial3D
		if gmat != null:
			if time_left <= 3.0:
				var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.018)
				gmat.emission_energy_multiplier = 1.6 + pulse * 2.2
			else:
				gmat.emission_energy_multiplier = 1.6

func _create_center_goal(root: Node) -> void:
	var existing := root.get_node_or_null("CenterGoal") as MeshInstance3D
	if existing != null:
		_goal_mesh = existing
		return
	var goal := MeshInstance3D.new()
	goal.name = "CenterGoal"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.8
	cyl.bottom_radius = 2.8
	cyl.height = 0.15
	goal.mesh = cyl
	goal.position = Vector3(0.0, 0.58, 0.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 0.95, 1.0, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(0.10, 0.85, 1.0, 1.0)
	mat.emission_energy_multiplier = 1.6
	goal.material_override = mat
	root.add_child(goal)
	_goal_mesh = goal

func _create_arena_rings(root: Node) -> void:
	if root.get_node_or_null("ArenaRings") != null:
		return
	var holder := Node3D.new()
	holder.name = "ArenaRings"
	var radii := [10.0, 18.0, 24.0]
	for r in radii:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = r - 0.14
		torus.outer_radius = r + 0.14
		torus.rings = 48
		torus.ring_segments = 8
		ring.mesh = torus
		ring.position = Vector3(0.0, 0.56, 0.0)

		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.35, 0.55, 0.85, 0.65) if r < 24.0 else Color(0.95, 0.45, 0.25, 0.85)
		ring.material_override = mat
		holder.add_child(ring)
	root.add_child(holder)

func _create_active_ring(root: Node) -> void:
	var old := root.get_node_or_null("ActiveBodyRing")
	if old != null:
		old.queue_free()

	var ring := MeshInstance3D.new()
	ring.name = "ActiveBodyRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 1.55
	torus.outer_radius = 1.95
	torus.rings = 32
	torus.ring_segments = 8
	ring.mesh = torus

	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true
	mat.emission_energy_multiplier = 1.7
	ring.material_override = mat
	root.add_child(ring)
	_active_ring = ring

func _apply_debug_materials(root: Node) -> void:
	_body_materials.clear()

	var floor_node := root.get_node_or_null("Floor/MeshInstance3D") as MeshInstance3D
	if floor_node != null:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.16, 0.20, 0.28, 1.0)
		floor_node.material_override = mat

	for i in range(BODY_COLORS.size()):
		var body_mesh := root.get_node_or_null("Body_%d/MeshInstance3D" % i) as MeshInstance3D
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = BODY_COLORS[i]
		bmat.emission = BODY_COLORS[i]
		if body_mesh != null:
			body_mesh.material_override = bmat
		_body_materials.append(bmat)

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

func _hide_fullscreen_white_rects(node: Node) -> void:
	if node is ColorRect:
		var rect := node as ColorRect
		var c := rect.color
		if c.a > 0.85 and c.r > 0.9 and c.g > 0.9 and c.b > 0.9:
			rect.visible = false
	for child in node.get_children():
		_hide_fullscreen_white_rects(child)
