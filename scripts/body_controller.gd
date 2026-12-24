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
var sfx := ""
var steer := 0.0
var controlled := false
var pivot: Node3D
var marker: MeshInstance3D

func setup(index: int, color: Color, owner_track) -> void:
	lane = index
	track = owner_track
	pivot = Node3D.new()
	add_child(pivot)
	_part(Vector3(1.0, 1.2, 1.2), Vector3(0, 0.7, 0), color)
	_part(Vector3(0.6, 0.3, 0.2), Vector3(0, 1.0, -0.65), Color.BLACK)
	marker = _part(Vector3(0.4, 0.4, 0.4), Vector3(0, 2.4, 0), Color.WHITE)
	reset()

func _part(size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var m: MeshInstance3D = track.box(size, pos, color, true)
	m.reparent(pivot, false)
	return m

func reset() -> void:
	s = 0.0
	offset = 0.0
	speed = 0.0
	boost = 0.0
	cooldown = 0.0
	safe = 0.0
	height = 0.0
	rise = 0.0
	slot = 0
	steer = 0.0
	_apply(1.0)

func dash() -> void:
	if cooldown <= 0.0:
		boost = 0.9
		sfx = "boost"
		cooldown = 4.0

func jump() -> void:
	if height <= 0.0:
		rise = 9.0
		sfx = "jump"

func move(dir: int) -> void:
	slot = clampi(slot + dir, -1, 1)

func step(delta: float) -> void:
	cooldown = maxf(cooldown - delta, 0.0)
	boost = maxf(boost - delta, 0.0)
	safe = maxf(safe - delta, 0.0)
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
	speed = move_toward(speed, target, (18.0 if boost > 0.0 else 5.0) * delta)
	var before := s
	s = minf(s + speed * delta, track.length)
	for h in track.hazards:
		var near: bool = absf(s - h.s) < 1.0 or (before < h.s and s >= h.s)
		if not near or height > 0.9 and h.kind != "hammer":
			continue
		if h.kind == "boost":
			if absf(offset - h.d) < 1.3:
				boost = maxf(boost, 0.8)
		elif h.kind == "hole":
			if height <= 0.0:
				s = h.s + 2.5  # يكمل بعد الفجوة، والعقوبة هي فقدان السرعة
				speed = 0.0
				sfx = "hit"
				boost = 0.0
				break
		elif safe <= 0.0 and absf(offset - track.offset_of(h)) < 1.3:
			speed *= 0.25
			sfx = "hit"
			boost = 0.0
			safe = 1.2
	_apply(delta)

func _think() -> void:
	for h in track.hazards:
		var ahead: float = h.s - s
		if ahead < 0.0 or ahead > 10.0:
			continue
		if h.kind == "hole" and ahead < maxf(speed * 0.3, 2.0):
			jump()
		elif h.kind == "log" or h.kind == "hammer":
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
	marker.visible = controlled
