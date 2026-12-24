extends CharacterBody3D

@export var arena_radius: float = 24.0
@export var base_speed: float = 5.5
@export var steer_speed: float = 2.6
@export var dash_impulse: float = 7.0
@export var orbit_assist: float = 0.35

var steer_input: float = 0.0
var is_active_body: bool = false
var _dash_boost: float = 0.0

func _physics_process(delta: float) -> void:
	# توجيه حول المحور الرأسي + التفاف حلزوني خفيف يساعد في القراءة
	var effective_steer := steer_input
	if absf(effective_steer) < 0.05 and is_active_body:
		effective_steer = orbit_assist * 0.25
	rotate_y(effective_steer * steer_speed * delta)

	# تهدئة دفعة الاندفاع تدريجياً
	_dash_boost = move_toward(_dash_boost, 0.0, delta * 14.0)

	var forward := -global_transform.basis.z.normalized()
	var current_speed := base_speed + _dash_boost
	velocity.x = forward.x * current_speed
	velocity.z = forward.z * current_speed

	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = maxf(velocity.y, 0.0)

	move_and_slide()
	_keep_inside_arena()

func trigger_dash() -> void:
	_dash_boost = dash_impulse

func _keep_inside_arena() -> void:
	var pos := global_position
	var flat := Vector2(pos.x, pos.z)
	var dist := flat.length()

	if dist > arena_radius:
		var inward := -flat.normalized()
		var clamped := flat.normalized() * arena_radius
		pos.x = clamped.x
		pos.z = clamped.y
		global_position = pos

		# تدوير المكعب جزئياً نحو المركز حتى لا يعلق على الحافة
		var target_yaw := atan2(-inward.x, -inward.y)
		rotation.y = lerp_angle(rotation.y, target_yaw, 0.45)

	# حماية من السقوط تحت الأرض
	if pos.y < 1.0:
		global_position = Vector3(pos.x * 0.5, 2.0, pos.z * 0.5)
		velocity = Vector3.ZERO
