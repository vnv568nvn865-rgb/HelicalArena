extends Node3D

const BASE := 11.0
const SLOPE_STEP := 0.35

var lane := 0
var track
var s := 0.0
var offset := 0.0
var speed := 0.0
var boost := 0.0
var cooldown := 0.0
var safe := 0.0
var height := 0.0
var rise := 0.0
var slot := 0
var mud := 0.0
var got := 0
var shook := 0.0
var hat: Node3D
var dust: CPUParticles3D
var sfx := ""
var steer := 0.0
var controlled := false
var pivot: Node3D
var limbs: Array = []
var stride := 0.0
var shield := 0.0
var spring := 0.0
var slowed := 0.0
var bubble: MeshInstance3D
var marker: MeshInstance3D

var _cached_slope_s := -999999.0
var _cached_slope := 0.0

func setup(index: int, color: Color, owner_track) -> void:
	lane = index
	track = owner_track
	if pivot != null and is_instance_valid(pivot):
		pivot.queue_free()
	limbs.clear()

	pivot = Node3D.new()
	add_child(pivot)

	var torso := CapsuleMesh.new()
	torso.radius = 0.36
	torso.height = 1.0
	_part(torso, Vector3(0, 1.15, 0), color, pivot)

	# ثعلب (أنت) وأرنب ودب، برأس كبير
	var fur_list := [Color(1.0, 0.5, 0.15), Color(0.85, 0.87, 0.95), Color(0.6, 0.4, 0.2)]
	var fur: Color = fur_list[clampi(index, 0, fur_list.size() - 1)]
	var skin := fur

	_part(_round(0.55), Vector3(0, 2.05, 0), fur, pivot)
	_part(_round(0.26), Vector3(0, 1.92, -0.47), Color.WHITE, pivot)
	_part(_round(0.09), Vector3(0, 2.0, -0.72), Color.BLACK, pivot)

	var ear_heights := [0.6, 1.1, 0.4]
	var ear_h: float = ear_heights[clampi(index, 0, ear_heights.size() - 1)]
	for side in [-1.0, 1.0]:
		_part(_round(0.09), Vector3(side * 0.22, 2.2, -0.47), Color.BLACK, pivot)
		var ear := CapsuleMesh.new()
		ear.radius = 0.2 if index == 2 else 0.14
		ear.height = ear_h
		_part(ear, Vector3(side * 0.34, 2.45 + ear.height / 3.0, 0), fur, pivot)

	_part(_round(0.3 if index == 0 else 0.2), Vector3(0, 0.95, 0.5), Color.WHITE, pivot)

	if dust == null or not is_instance_valid(dust):
		dust = CPUParticles3D.new()
		var puff := _round(0.12)
		if track != null and track.has_method("material"):
			puff.material = track.material(Color(0.85, 0.8, 0.7))
		dust.mesh = puff
		dust.amount = 10
		dust.lifetime = 0.45
		dust.local_coords = false
		dust.direction = Vector3(0, 1, 0)
		dust.initial_velocity_min = 0.5
		dust.initial_velocity_max = 1.8
		dust.position = Vector3(0, 0.15, 0.3)
		add_child(dust)

	# رجلان ثم ذراعان، كل طرف يتأرجح من مفصله
	for limb in [[-0.18, 0.75, 0.75, Color(0.15, 0.15, 0.25)], [0.18, 0.75, 0.75, Color(0.15, 0.15, 0.25)], [-0.48, 1.45, 0.65, skin], [0.48, 1.45, 0.65, skin]]:
		var joint := Node3D.new()
		joint.position = Vector3(limb[0], limb[1], 0)
		pivot.add_child(joint)
		var mesh := CapsuleMesh.new()
		mesh.radius = 0.13
		mesh.height = limb[2]
		_part(mesh, Vector3(0, -limb[2] / 2.0, 0), limb[3], joint)
		limbs.append(joint)

	marker = _part(_round(0.14), Vector3(0, 3.7, 0), Color.WHITE, pivot)
	bubble = _part(_round(1.4), Vector3(0, 1.2, 0), Color(0.4, 0.8, 1.0, 0.3), pivot)
	var bubble_mesh := bubble.mesh as SphereMesh
	if bubble_mesh != null and bubble_mesh.material is StandardMaterial3D:
		var glass := (bubble_mesh.material as StandardMaterial3D).duplicate() as StandardMaterial3D
		glass.albedo_color = Color(0.4, 0.8, 1.0, 0.3)
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bubble_mesh.material = glass

	reset()

func _round(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	return mesh

func _part(mesh: PrimitiveMesh, pos: Vector3, color: Color, parent: Node3D) -> MeshInstance3D:
	if track != null and track.has_method("material"):
		mesh.material = track.material(color)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func wear(item: int) -> void:
	if hat != null and is_instance_valid(hat):
		hat.queue_free()
		hat = null
	if item < 0 or item > 2:
		return
	var mesh := CylinderMesh.new()
	mesh.top_radius = [0.4, 0.45, 0.0][item]
	mesh.bottom_radius = [0.45, 0.35, 0.3][item]
	mesh.height = [0.25, 0.4, 0.8][item]
	hat = _part(mesh, Vector3(0, 2.6 + mesh.height / 2.0, 0), [Color.RED, Color.GOLD, Color.MAGENTA][item], pivot)

func reset() -> void:
	mud = 0.0
	got = 0
	shook = 0.0
	s = 0.0
	offset = 0.0
	speed = 0.0
	boost = 0.0
	cooldown = 0.0
	safe = 0.0
	height = 0.0
	rise = 0.0
	slot = 0
	shield = 0.0
	spring = 0.0
	slowed = 0.0
	sfx = ""
	steer = 0.0
	_cached_slope_s = -999999.0
	_cached_slope = 0.0
	_apply(1.0)

func dash() -> void:
	if cooldown <= 0.0:
		boost = 0.9
		sfx = "boost"
		cooldown = 4.0

func jump() -> void:
	if height <= 0.0:
		rise = 13.0 if spring > 0.0 else 9.0
		sfx = "jump"

func move(dir: int) -> void:
	slot = clampi(slot + dir, -1, 1)

func _get_slope() -> float:
	if absf(s - _cached_slope_s) >= SLOPE_STEP:
		var p_now: Vector3 = track.point(lane, s, 0.0)
		var p_next: Vector3 = track.point(lane, s + 1.0, 0.0)
		_cached_slope = p_next.y - p_now.y
		_cached_slope_s = s
	return _cached_slope

func step(delta: float) -> void:
	if track == null:
		return
	var dt := minf(delta, 0.1)
	cooldown = maxf(cooldown - dt, 0.0)
	boost = maxf(boost - dt, 0.0)
	safe = maxf(safe - dt, 0.0)
	shield = maxf(shield - dt, 0.0)
	spring = maxf(spring - dt, 0.0)
	slowed = maxf(slowed - dt, 0.0)
	mud = maxf(mud - dt, 0.0)
	shook = maxf(shook - dt, 0.0)

	if not controlled:
		_think()

	var gap: float = float(track.GAP) if "GAP" in track else 2.6
	var goal: float = slot * gap
	var next := lerpf(offset, goal, 1.0 - exp(-11.0 * dt))
	steer = clampf((goal - offset) / maxf(gap, 0.001), -1.0, 1.0)
	offset = next

	rise -= 24.0 * dt
	height = maxf(height + rise * dt, 0.0)
	if height <= 0.0:
		rise = 0.0

	# المنحدر بكاش قصير المدى: الصعود يبطئ والنزول يسرّع
	var slope := _get_slope()
	var target := clampf(BASE - slope * 18.0, 6.0, 17.0)
	if boost > 0.0:
		target = 21.0
	if slowed > 0.0:
		target = 6.0
	if mud > 0.0:
		target = 5.0
	speed = move_toward(speed, target, (18.0 if boost > 0.0 else 5.0) * dt)

	var before := s
	var track_len: float = float(track.length) if "length" in track else 100.0
	s = minf(s + speed * dt, track_len)

	var hazards_list: Array = track.hazards if "hazards" in track else []
	for h in hazards_list:
		var near: bool = absf(s - h.s) < 1.0 or (before < h.s and s >= h.s)
		if not near or (height > 0.9 and h.kind != "hammer"):
			continue
		if h.kind == "gift":
			if before < h.s and s >= h.s and absf(offset - h.d) < 1.3:
				var power := int(h.phase / 1.3) % 3
				if power == 0:
					shield = 6.0
				elif power == 1:
					spring = 8.0
				else:
					slowed = 3.0
				sfx = ["shield", "spring", "slow"][power]
		elif h.kind == "boost":
			if absf(offset - h.d) < 1.3:
				boost = maxf(boost, 0.8)
		elif h.kind == "mud":
			if height <= 0.0 and absf(offset - h.d) < 1.3:
				mud = 0.8
		elif h.kind == "bridge":
			if height <= 0.0:
				shook = 0.4
				speed = minf(speed, 9.0)
		elif h.kind == "hole":
			if height <= 0.0:
				s = h.s + 2.5
				speed = 0.0
				sfx = "hit"
				shook = 0.5
				boost = 0.0
				break
		elif safe <= 0.0 and shield <= 0.0 and absf(offset - track.offset_of(h)) < 1.3:
			speed *= 0.25
			sfx = "hit"
			shook = 0.5
			boost = 0.0
			safe = 1.2

	if controlled and "coins" in track:
		for c in track.coins:
			if not c.taken and before < c.s and s >= c.s and absf(offset - c.d) < 1.3 and height < 1.5:
				c.taken = true
				if c.has("node") and is_instance_valid(c.node):
					c.node.visible = false
				got += 1
				if sfx == "":
					sfx = "coin"

	_apply(dt)

func _think() -> void:
	if track == null or not ("hazards" in track):
		return
	var gap: float = float(track.GAP) if "GAP" in track else 2.6
	for h in track.hazards:
		var ahead: float = h.s - s
		if ahead < 0.0 or ahead > 10.0:
			continue
		if h.kind == "hole" and ahead < maxf(speed * 0.3, 2.0):
			jump()
		elif h.kind == "log" or h.kind == "hammer" or h.kind == "boulder":
			var d: float = track.offset_of(h)
			if absf(slot * gap - d) < 1.6:
				slot = 1 if d < 0.0 else -1

func _apply(delta: float) -> void:
	if track == null:
		return
	var a: Vector3 = track.point(lane, s, offset)
	var look_s := minf(s + 1.0, float(track.length) if "length" in track else s + 1.0)
	var ahead: Vector3 = track.point(lane, look_s, offset) - a
	position = a + Vector3(0, height, 0)
	if ahead.length_squared() > 0.0001:
		rotation.y = lerp_angle(rotation.y, atan2(-ahead.x, -ahead.z), minf(delta * 10.0, 1.0))
	if pivot != null and is_instance_valid(pivot):
		pivot.rotation.z = lerpf(pivot.rotation.z, -steer * 0.3, minf(delta * 8.0, 1.0))
	if dust != null and is_instance_valid(dust):
		dust.emitting = speed > 4.0 and height <= 0.0
	if marker != null and is_instance_valid(marker):
		marker.visible = controlled
	if bubble != null and is_instance_valid(bubble):
		bubble.visible = shield > 0.0
	stride += delta * speed * 1.1
	var swing := sin(stride) * clampf(speed / 11.0, 0.0, 1.0)
	var is_air := height > 0.1
	for i in limbs.size():
		var limb_node: Node3D = limbs[i]
		if not is_instance_valid(limb_node):
			continue
		var turn := swing if i == 0 or i == 3 else -swing
		limb_node.rotation.x = 1.2 if is_air else turn
