extends CharacterBody3D

@export var lane_index: int = 0
@export var lane_x: float = -6.0
@export var track_length: float = 48.0
@export var start_z: float = 22.0
@export var finish_z: float = -22.0
@export var base_speed: float = 10.5
@export var steer_speed: float = 2.2
@export var dash_impulse: float = 9.0

var steer_input: float = 0.0
var is_active_body: bool = false
var _dash_boost: float = 0.0
var _lane_offset: float = 0.0

signal crossed_finish(body_index: int)

func _ready() -> void:
	_lane_offset = 0.0
	reset_to_start()

func reset_to_start() -> void:
	_lane_offset = 0.0
	_dash_boost = 0.0
	steer_input = 0.0
	velocity = Vector3.ZERO
	rotation = Vector3.ZERO
	global_position = Vector3(lane_x, 1.3, start_z)

func trigger_dash() -> void:
	_dash_boost = dash_impulse

func _physics_process(delta: float) -> void:
	_dash_boost = move_toward(_dash_boost, 0.0, delta * 14.0)

	# توجيه جانبي محدود داخل عرض المسار فقط (بدون دوران عشوائي أو قفز)
	var target_offset := clampf(_lane_offset + steer_input * steer_speed * delta * 2.2, -2.2, 2.2)
	_lane_offset = lerpf(_lane_offset, target_offset, min(1.0, delta * 10.0))

	var speed := base_speed + _dash_boost
	var desired_x := lane_x + _lane_offset
	var desired_z := global_position.z - speed * delta

	velocity = Vector3((desired_x - global_position.x) / max(delta, 0.001), 0.0, -speed)
	global_position = Vector3(desired_x, 1.3, desired_z)

	# ميلان خفيف جداً للاندفاع أو التوجيه لإعطاء إحساس سرعة
	rotation.z = lerpf(rotation.z, -steer_input * 0.14, min(1.0, delta * 10.0))
	rotation.x = lerpf(rotation.x, -0.08 if _dash_boost > 1.0 else 0.0, min(1.0, delta * 10.0))

	if global_position.z <= finish_z:
		emit_signal("crossed_finish", lane_index)
		global_position.z = start_z
		_lane_offset = 0.0
