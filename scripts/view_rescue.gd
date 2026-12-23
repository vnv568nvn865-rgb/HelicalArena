extends Node

func _ready() -> void:
	call_deferred("_ensure_view_setup")

func _ensure_view_setup() -> void:
	var root := get_parent()
	if root == null:
		return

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
		light.rotation_degrees = Vector3(-45.0, 35.0, 0.0)
		light.light_energy = 1.5
		root.add_child(light)

	var cam := _find_first_camera(root)
	if cam == null:
		cam = Camera3D.new()
		cam.name = "RescueCamera"
		root.add_child(cam)

	cam.current = true
	var target := _find_first_body(root)
	if target != null:
		cam.global_position = target.global_position + Vector3(4.0, 14.0, 22.0)
		cam.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)

	_hide_fullscreen_white_rects(root)
	_apply_debug_materials(root)

func _apply_debug_materials(root: Node) -> void:
	var floor_node := root.get_node_or_null("Floor/MeshInstance3D") as MeshInstance3D
	if floor_node != null and floor_node.material_override == null:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.18, 0.22, 0.30, 1.0)
		floor_node.material_override = mat

	var colors := [
		Color(0.95, 0.25, 0.25, 1.0), # Body_0 أحمر
		Color(0.20, 0.85, 0.45, 1.0), # Body_1 أخضر
		Color(0.98, 0.78, 0.18, 1.0), # Body_2 أصفر
	]
	for i in range(colors.size()):
		var body_mesh := root.get_node_or_null("Body_%d/MeshInstance3D" % i) as MeshInstance3D
		if body_mesh != null:
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = colors[i]
			body_mesh.material_override = bmat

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

func _find_first_body(node: Node) -> CharacterBody3D:
	if node is CharacterBody3D:
		return node as CharacterBody3D
	for child in node.get_children():
		var found := _find_first_body(child)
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
