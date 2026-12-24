extends Node3D

const BASE := 11.5
const SLOPE_STEP := 1.0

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
var _ai_decision_cd := 0.0
var _bubble_base_color := Color(0.25, 0.85, 1.0, 0.34)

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

	for limb in [[-0.18, 0.75, 0.75, Color(0.15, 0.15, 0.25)], [0.18, 0.75, 0.75, Color(0.15, 0.15, 0.25)], [-0.48, 1.45, 0.65, skin], [0.48, 1.45, 0.65, skin]]:
		var joint := Node3D.new()
		joint.position = Vector3(limb[0], limb[1], 0)
		pivot.add_child(joint)
		var mesh := CapsuleMesh.new()
		mesh.radius = 0.13
		mesh.height = limb[2]
		_part(mesh, Vector3(0, -limb[2] / 2.0, 0), limb[3], joint)
		limbs.append(joint)

	marker = _part(_round(0.16), Vector3(0, 3.75, 0), Color.WHITE if index == 0 else color.lightened(0.35), pivot)
	bubble = _part(_round(1.42), Vector3(0, 1.2, 0), _bubble_base_color, pivot)
	var bubble_mesh := bubble.mesh as SphereMesh
	if bubble_mesh != null and bubble_mesh.material is StandardMaterial3D:
		var glass := (bubble_mesh.material as StandardMaterial3D).duplicate() as StandardMaterial3D
		glass.albedo_color = _bubble_base_color
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.emission_enabled = true
		glass.emission = Color(0.2, 0.75, 1.0)
		glass.emission_energy_multiplier = 0.35
		bubble_mesh.material = glass

	reset_state()

func _round(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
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

func wear(hat_item: int) -> void:
	if hat != null and is_instance_valid(hat):
		hat.queue_free()
		hat = null
	if hat_item < 0 or hat_item > 2:
		return
	var mesh := CylinderMesh.new()
	mesh.top_radius = [0.4, 0.45, 0.0][hat_item]
	mesh.bottom_radius = [0.45, 0.35, 0.3][hat_item]
	mesh.height = [0.25, 0.4, 0.8][hat_item]
	hat = _part(mesh, Vector3(0, 2.6 + mesh.height / 2.0, 0), [Color.RED, Color.GOLD, Color.MAGENTA][hat_item], pivot)

func reset_state() -> void:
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
	_ai_decision_cd = 0.0
	_cached_slope_s = -999999.0
	_cached_slope = 0.0
	_apply(1.0)

func reset() -> void:
	reset_state()

func dash() -> void:
	if cooldown <= 0.0:
		boost = maxf(boost, 1.05)
		speed = maxf(speed, 18.5)
		sfx = "boost"
		cooldown = 3.2

func jump() -> void:
	if height <= 0.05:
		rise = 14.2 if spring > 0.0 else 10.4
		height = maxf(height, 0.06)
		sfx = "jump"

func move(dir: int) -> void:
	slot = clampi(slot + dir, -1, 1)

func _get_slope() -> float:
	if track == null:
		return 0.0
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
	_ai_decision_cd = maxf(_ai_decision_cd - dt, 0.0)

	if not controlled:
		_think(dt)

	var gap: float = float(track.GAP) if "GAP" in track else 2.6
	var goal: float = slot * gap
	var steer_rate := 15.5 if boost > 0.0 else 12.5
	var next := lerpf(offset, goal, 1.0 - exp(-steer_rate * dt))
	steer = clampf((goal - offset) / maxf(gap, 0.001), -1.0, 1.0)
	offset = next

	rise -= 26.0 * dt
	height = maxf(height + rise * dt, 0.0)
	if height <= 0.0:
		rise = 0.0

	var slope := _get_slope()
	var target := clampf(BASE - slope * 19.0, 6.5, 17.5)
	if boost > 0.0:
		target = 22.5
	if slowed > 0.0:
		target = 5.6
	if mud > 0.0:
		target = 4.8
	var accel := 24.0 if boost > 0.0 else 7.5
	if slowed > 0.0 or mud > 0.0:
		accel = 16.0
	speed = move_toward(speed, target, accel * dt)

	var before := s
	var track_len: float = float(track.length) if "length" in track else 100.0
	s = minf(s + speed * dt, track_len)

	var hazards_list: Array = track.hazards if "hazards" in track else []
	for h in hazards_list:
		var near: bool = absf(s - h.s) < 1.05 or (before < h.s and s >= h.s)
		if not near or (height > 0.95 and h.kind != "hammer"):
			continue
		if h.kind == "gift":
			if before < h.s and s >= h.s and absf(offset - h.d) < 1.35:
				var power := int(h.phase / 1.3) % 3
				if power == 0:
					shield = 6.5
				elif power == 1:
					spring = 8.5
				else:
					slowed = 3.2
				sfx = ["shield", "spring", "slow"][power]
		elif h.kind == "boost":
			if absf(offset - h.d) < 1.4:
				boost = maxf(boost, 1.0)
				speed = maxf(speed, 19.0)
		elif h.kind == "mud":
			if height <= 0.0 and absf(offset - h.d) < 1.35:
				mud = 0.85
		elif h.kind == "bridge":
			if height <= 0.0:
				shook = 0.45
				speed = minf(speed, 9.2)
		elif h.kind == "hole":
			if height <= 0.0:
				s = h.s + 2.5
				speed = 0.0
				sfx = "hit"
				shook = 0.6
				boost = 0.0
				break
		elif safe <= 0.0 and absf(offset - track.offset_of(h)) < 1.35:
			if shield > 0.0:
				shield = maxf(shield - 3.0, 0.0)
				safe = 0.85
				shook = 0.25
				sfx = "shield"
			else:
				speed *= 0.24
				sfx = "hit"
				shook = 0.6
				boost = 0.0
				safe = 1.25

	if controlled and "coins" in track:
		var coin_list: Array = track.coins
		for i in coin_list.size():
			var c = coin_list[i]
			if not (c is Dictionary):
				continue
			if c.get("taken", false):
				continue
			var cs: float = float(c.get("s", -9999.0))
			var cd: float = float(c.get("d", 0.0))
			if before <= cs + 0.65 and s >= cs - 0.65 and absf(offset - cd) < 1.8 and height < 2.3:
				c["taken"] = true
				var n = c.get("node", null)
				if n != null and is_instance_valid(n) and n is CanvasItem:
					n.visible = false
				if track.has_method("collect_coin"):
					track.collect_coin(i)
				got += 1
				if sfx == "":
					sfx = "coin"

	_apply(dt)

func _think(_dt: float) -> void:
	if track == null or not ("hazards" in track):
		return
	var gap: float = float(track.GAP) if "GAP" in track else 2.6
	var danger_slots := [false, false, false]
	var want_boost := false

	for h in track.hazards:
		var ahead: float = h.s - s
		if ahead < -1.0 or ahead > 13.5:
			continue
		if h.kind == "hole":
			if ahead > 0.0 and ahead < maxf(speed * 0.36, 3.2) and height <= 0.05:
				jump()
			continue
		if h.kind == "boost" and ahead > 0.5 and ahead < 10.0:
			var b_slot := clampi(int(round(h.d / maxf(gap, 0.001))) + 1, 0, 2)
			if not danger_slots[b_slot]:
				slot = b_slot - 1
			continue
		if h.kind == "gift" and ahead > 0.5 and ahead < 9.0:
			var power := int(h.phase / 1.3) % 3
			if power != 2:
				var g_slot := clampi(int(round(h.d / maxf(gap, 0.001))) + 1, 0, 2)
				if not danger_slots[g_slot]:
					slot = g_slot - 1
			continue
		if h.kind in ["log", "hammer", "boulder", "mud"]:
			var d: float = track.offset_of(h)
			var h_slot := clampi(int(round(d / maxf(gap, 0.001))) + 1, 0, 2)
			danger_slots[h_slot] = true
			if ahead > 0.0 and ahead < 6.5 and h.kind == "log" and height <= 0.05 and shield <= 0.0:
				jump()
			if ahead > 0.0 and ahead < 8.5 and shield <= 0.0:
				want_boost = true

	var cur_idx := clampi(slot + 1, 0, 2)
	if danger_slots[cur_idx] and _ai_decision_cd <= 0.0:
		var best_idx := cur_idx
		var best_dist := 999
		for idx in 3:
			if not danger_slots[idx]:
				var dist := absi(idx - cur_idx)
				if dist < best_dist:
					best_dist = dist
					best_idx = idx
		if best_idx != cur_idx:
			slot = best_idx - 1
			_ai_decision_cd = 0.22

	if want_boost and cooldown <= 0.0 and s > 20.0:
		dash()

func _apply(delta: float) -> void:
	if track == null:
		return
	var a: Vector3 = track.point(lane, s, offset)
	var look_s := minf(s + 1.0, float(track.length) if "length" in track else s + 1.0)
	var ahead: Vector3 = track.point(lane, look_s, offset) - a
	position = a + Vector3(0, height, 0)
	if ahead.length_squared() > 0.0001:
		rotation.y = lerp_angle(rotation.y, atan2(-ahead.x, -ahead.z), minf(delta * 11.0, 1.0))

	if pivot != null and is_instance_valid(pivot):
		var tilt := -steer * (0.42 if boost > 0.0 else 0.3)
		if slowed > 0.0 or mud > 0.0:
			tilt += sin(Time.get_ticks_msec() * 0.025) * 0.14
		pivot.rotation.z = lerpf(pivot.rotation.z, tilt, minf(delta * 9.0, 1.0))
		var scale_y := 1.12 if height > 0.25 else (0.9 if mud > 0.0 else 1.0)
		pivot.scale = pivot.scale.lerp(Vector3(1.0, scale_y, 1.0), minf(delta * 10.0, 1.0))

	if marker != null and is_instance_valid(marker):
		marker.visible = controlled
		marker.position.y = 3.75 + sin(Time.get_ticks_msec() * 0.008) * 0.18

	if bubble != null and is_instance_valid(bubble):
		bubble.visible = shield > 0.0
		if shield > 0.0:
			var pulse := 1.0 + 0.07 * sin(Time.get_ticks_msec() * 0.014)
			bubble.scale = Vector3.ONE * pulse
			var b_mesh := bubble.mesh as SphereMesh
			if b_mesh != null and b_mesh.material is StandardMaterial3D:
				var mat := b_mesh.material as StandardMaterial3D
				var col := _bubble_base_color
				col.a = 0.22 if shield < 1.5 else 0.36
				mat.albedo_color = col

	stride += delta * speed * (1.35 if boost > 0.0 else 1.1)
	var swing := sin(stride) * clampf(speed / 11.0, 0.0, 1.15)
	var is_air := height > 0.15
	for i in limbs.size():
		var limb_node: Node3D = limbs[i]
		if not is_instance_valid(limb_node):
			continue
		var turn := swing if i == 0 or i == 3 else -swing
		limb_node.rotation.x = 1.25 if is_air else turn
