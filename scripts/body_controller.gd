extends CharacterBody3D

@export var arena_radius: float = 24.0
@export var base_speed: float = 6.5
@export var steer_speed: float = 2.6
@export var dash_impulse: float = 7.5
@export var orbit_assist: float = 0.25
@export var end_bounce_turn: float = 2.2

var steer_input: float = 0.0
var is_active_body: bool = false
var _dash_boost: float = 0.0
var _turn_cooldown: float = 0.0

func _physics_process(delta: float) -> void:
	if _turn_cooldown > 0.0:
		_turn_cooldown = maxf(0.0, _turn_cooldown - delta)

	var effective_steer := steer_input
	if absf(effective_steer) < 0.05 and is_active_body:
		effective_steer = orbit_assist * 0.25
	rotate_y(effective_steer * steer_speed * delta)

	_dash_boost = move_toward(_dash_boost, 0.0, delta * 12.0)

	var forward := -global_transform.basis.z.normalized()
	var current_speed := base_speed + _dash_boost
	velocity.x = forward.x * current_speed
	velocity.z = forward.z * current_speed

	# تثبيت الارتفاع لتجنب القفز المتكرر عند الحافة أو النهاية
	if global_position.y > 1.55:
		velocity.y = -6.0
	elif global_position.y < 1.45:
		velocity.y = 2.0
	else:
		velocity.y = 0.0

	move_and_slide()
	_handle_arena_bounds()

func trigger_dash() -> void:
	_dash_boost = dash_impulse

func _handle_arena_bounds() -> void:
	var pos := global_position
	var flat := Vector2(pos.x, pos.z)
	var dist := flat.length()

	if dist > arena_radius:
		var dir := flat.normalized()
		var clamped := dir * (arena_radius - 0.6)
		global_position = Vector3(clamped.x, 1.5, clamped.y)
		velocity.y = 0.0

		if _turn_cooldown <= 0.0:
			# تدوير واضح للداخل حتى لا يعلق أو يقفز في آخر نقطة
			var inward_yaw := atan2(dir.x, dir.z) + PI
			rotation.y = lerp_angle(rotation.y, inward_yaw, 0.85)
			_turn_cooldown = 0.45
