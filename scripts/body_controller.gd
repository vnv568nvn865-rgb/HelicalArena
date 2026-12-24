extends Node3D

const BASE := 11.0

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

func setup(index: int, color: Color, owner_track) -> void:
	lane = index
	track = owner_track
	pivot = Node3D.new()
	add_child(pivot)
	var skin := Color(0.95, 0.76, 0.6)
	var torso := CapsuleMesh.new()
	torso.radius = 0.36
	torso.height = 1.0
	_part(torso, Vector3(0, 1.15, 0), color, pivot)
	# ثعلب (أنت) وأرنب ودب، برأس كبير
	var fur: Color = [Color(1.0, 0.5, 0.15), Color(0.85, 0.87, 0.95), Color(0.6, 0.4, 0.2)][index]
	skin = fur
	_part(_round(0.55), Vector3(0, 2.05, 0), fur, pivot)
	_part(_round(0.26), Vector3(0, 1.92, -0.47), Color.WHITE, pivot)
	_part(_round(0.09), Vector3(0, 2.0, -0.72), Color.BLACK, pivot)
	for side in [-1.0, 1.0]:
		_part(_round(0.09), Vector3(side * 0.22, 2.2, -0.47), Color.BLACK, pivot)
		var ear := CapsuleMesh.new()
		ear.radius = 0.2 if index == 2 else 0.14
		ear.height = [0.6, 1.1, 0.4][index]
		_part(ear, Vector3(side * 0.34, 2.45 + ear.height / 3.0, 0), fur, pivot)
	_part(_round(0.3 if index == 0 else 0.2), Vector3(0, 0.95, 0.5), Color.WHITE, pivot)
	dust = CPUParticles3D.new()
	var puff := _round(0.12)
	puff.material = track.material(Color(0.85, 0.8, 0.7))
	dust.mesh = puff
	dust.amount = 14
	dust.lifetime = 0.5
	dust.local_coords = false
	dust.direction = Vector3(0, 1, 0)
	dust.initial_velocity_min = 0.5
	dust.initial_velocity_max = 2.0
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
	var glass: StandardMaterial3D = (bubble.mesh as SphereMesh).material
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	reset()

func _round(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return mesh

func _part(mesh: PrimitiveMesh, pos: Vector3, color: Color, parent: Node3D) -> MeshInstance3D:
	mesh.material = track.material(color)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	parent.add_child(node)
	return node

func wear(item: int) -> void:
	if hat:
		hat.queue_free()
		hat = null
	if item < 0:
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

func step(delta: float) -> void:
	cooldown = maxf(cooldown - delta, 0.0)
	boost = maxf(boost - delta, 0.0)
	safe = maxf(safe - delta, 0.0)
	shield = maxf(shield - delta, 0.0)
	spring = maxf(spring - delta, 0.0)
	slowed = maxf(slowed - delta, 0.0)
	mud = maxf(mud - delta, 0.0)
	shook = maxf(shook - delta, 0.0)
	if not controlled:
		_think()
	var goal: float = slot * track.GAP
	var next := lerpf(offset, goal, 1.0 - exp(-11.0 * delta))
	steer = clampf((goal - offset) / 2.6, -1.0, 1.0)
	offset = next
	rise -= 24.0 * delta
	height = maxf(height + rise * delta, 0.0)
	if height <= 0.0:
		rise = 0.0
	# المنحدر: الصعود يبطئ والنزول يسرّع
	var slope: float = track.point(lane, s + 1.0, 0.0).y - track.point(lane, s, 0.0).y
	var target := clampf(BASE - slope * 18.0, 6.0, 17.0)
	if boost > 0.0:
		target = 21.0
	if slowed > 0.0:
		target = 6.0
	if mud > 0.0:
		target = 5.0
	speed = move_toward(speed, target, (18.0 if boost > 0.0 else 5.0) * delta)
	var before := s
	s = minf(s + speed * delta, track.length)
	for h in track.hazards:
		var near: bool = absf(s - h.s) < 1.0 or (before < h.s and s >= h.s)
		if not near or height > 0.9 and h.kind != "hammer":
			continue
		if h.kind == "gift":
			if before < h.s and s >= h.s and absf(offset - h.d) < 1.3:
				var power := int(h.phase / 1.3) % 3
				if power == 0:
					shield = 6.0
				elif power == 1:
					spring = 8.0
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
				s = h.s + 2.5  # يكمل بعد الفجوة، والعقوبة هي فقدان السرعة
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
	if controlled:
		for c in track.coins:
			if not c.taken and before < c.s and s >= c.s and absf(offset - c.d) < 1.3 and height < 1.5:
				c.taken = true
				c.node.visible = false
				got += 1
				if sfx == "":
					sfx = "coin"
	_apply(delta)

func _think() -> void:
	for h in track.hazards:
		var ahead: float = h.s - s
		if ahead < 0.0 or ahead > 10.0:
			continue
		if h.kind == "hole" and ahead < maxf(speed * 0.3, 2.0):
			jump()
		elif h.kind == "log" or h.kind == "hammer" or h.kind == "boulder":
			var d: float = track.offset_of(h)
			if absf(slot * track.GAP - d) < 1.6:
				slot = 1 if d < 0.0 else -1

func _apply(delta: float) -> void:
	var a: Vector3 = track.point(lane, s, offset)
	var ahead: Vector3 = track.point(lane, s + 1.0, offset) - a
	position = a + Vector3(0, height, 0)
	if ahead.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-ahead.x, -ahead.z), minf(delta * 10.0, 1.0))
	pivot.rotation.z = lerpf(pivot.rotation.z, -steer * 0.3, minf(delta * 8.0, 1.0))
	dust.emitting = speed > 4.0 and height <= 0.0
	marker.visible = controlled
	bubble.visible = shield > 0.0
	stride += delta * speed * 1.1
	var swing := sin(stride) * clampf(speed / 11.0, 0.0, 1.0)
	for i in limbs.size():
		var turn := swing if i == 0 or i == 3 else -swing
		limbs[i].rotation.x = 1.2 if height > 0.1 else turn
