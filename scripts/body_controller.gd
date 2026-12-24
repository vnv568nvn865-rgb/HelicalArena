extends CharacterBody3D

@export var arena_radius: float = 24.0
@export var base_speed: float = 6.5
@export var steer_speed: float = 2.6
@export var dash_impulse: float = 7.5
@export var orbit_assist: float = 0.25

var steer_input: float = 0.0
var is_active_body: bool = false
var _dash_boost: float = 0.0

func _physics_process(delta: float) -> void:
	var effective_steer := steer_input
	if absf(effective_steer) < 0.05 and is_active_body:
		effective_steer = orbit_assist * 0.25
	rotate_y(effective_steer * steer_speed * delta)

	_dash_boost = move_toward(_dash_boost, 0.0, delta * 12.0)

	var forward := -global_transform.basis.z.normalized()
	var current_speed := base_speed + _dash_boost
	velocity.x = forward.x * current_speed
	velocity.z = forward.z * current_speed

	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = 0.0

	move_and_slide()
	_keep_inside_arena()

func trigger_dash() -> void:
	_dash_boost = dash_impulse

func _keep_inside_arena() -> void:
	var pos := global_position
	var flat := Vector2(pos.x, pos.z)
	var dist := flat.length()

	if dist > arena_radius:
		var clamped := flat.normalized() * arena_radius
		global_position = Vector3(clamped.x, pos.y, clamped.y)

	if pos.y < 0.5:
		global_position = Vector3(pos.x, 1.5, pos.z)
		velocity.y = 0.0
