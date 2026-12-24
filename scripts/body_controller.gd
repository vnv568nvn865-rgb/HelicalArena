extends Node3D

const BASE := 11.0

var lane := 0
var track
var s := 0.0
var offset := 0.0
var speed := 0.0
var boost := 0.0
var slow := 0.0
var cooldown := 0.0
var steer := 0.0
var controlled := false
var trail: MeshInstance3D
var marker: MeshInstance3D

func setup(index: int, color: Color, owner_track) -> void:
	lane = index
	track = owner_track
	_part(Vector3(1.0, 1.2, 1.2), Vector3(0, 0.7, 0), color)
	_part(Vector3(0.6, 0.3, 0.2), Vector3(0, 1.0, -0.65), Color.BLACK)
	trail = _part(Vector3(0.5, 0.3, 2.5), Vector3(0, 0.6, 2.0), Color(0.3, 0.9, 1.0))
	marker = _part(Vector3(0.45, 0.45, 0.45), Vector3(0, 2.4, 0), Color.WHITE)
	reset()

func _part(size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var m: MeshInstance3D = track.box(size, pos, color, true)
	m.reparent(self, false)
	return m

func reset() -> void:
	s = 0.0
	offset = 0.0
	speed = 0.0
	boost = 0.0
	slow = 0.0
	cooldown = 0.0
	steer = 0.0
	trail.visible = false
	_apply(1.0)

func laps() -> int:
	return int(s / track.LAP)

func dash() -> void:
	if cooldown <= 0.0:
		boost = 0.8
		cooldown = 3.0

func step(delta: float) -> void:
	cooldown = maxf(cooldown - delta, 0.0)
	boost = maxf(boost - delta, 0.0)
	slow = maxf(slow - delta, 0.0)
	if not controlled:
		_think()
	offset = clampf(offset + steer * 4.0 * delta, -0.7, 0.7)
	var target := BASE
	if boost > 0.0:
		target = BASE * 1.7
	if slow > 0.0:
		target = BASE * 0.45
	speed = move_toward(speed, target, 25.0 * delta)
	var before := s
	s += speed * delta
	for p in track.pads:
		if p.lane == lane and _crossed(before, p.s):
			boost = maxf(boost, 1.0)
	for q in track.blocks:
		if q.lane == lane and _crossed(before, q.s) and absf(offset - q.side) < 0.85:
			slow = 1.0
			boost = 0.0
	trail.visible = boost > 0.0
	_apply(delta)

func _crossed(before: float, mark: float) -> bool:
	return floorf((s - mark) / track.LAP) > floorf((before - mark) / track.LAP)

func _think() -> void:
	var goal := 0.0
	for q in track.blocks:
		var ahead := fposmod(q.s - s, track.LAP)
		if q.lane == lane and ahead < 7.0:
			goal = -signf(q.side) * 0.6
	steer = clampf((goal - offset) * 3.0, -0.7, 0.7)

func _apply(delta: float) -> void:
	# الموجب في offset = يمين اللاعب = خارج المضمار (اللف عكس الساعة)
	var d: float = (lane - 1) * track.LANE + offset
	var a: Vector3 = track.track_point(s, d)
	var b: Vector3 = track.track_point(s + 1.0, d)
	position = a
	rotation.y = lerp_angle(rotation.y, atan2(a.x - b.x, a.z - b.z), minf(delta * 12.0, 1.0))
	marker.visible = controlled
