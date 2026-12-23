extends CharacterBody3D

@export var min_forward_speed: float = 6.0
@export var steer_speed: float = 2.5
@export var dash_impulse: float = 8.0

var momentum: float = 6.0
var debt_weight: float = 0.0
var has_perk: bool = false
var current_curse: String = "NONE"
var steer_input: float = 0.0

func _physics_process(delta: float) -> void:
	var dir_sign := -1.0 if current_curse == "INVERT_STEER" else 1.0
	rotate_y(steer_input * dir_sign * steer_speed * delta)

	var effective_speed := maxf(min_forward_speed - debt_weight, 2.5)
	momentum = lerpf(momentum, effective_speed, delta * 3.0)

	var forward := -global_transform.basis.z.normalized()
	velocity.x = forward.x * momentum
	velocity.z = forward.z * momentum

	if not is_on_floor():
		velocity.y -= 9.8 * delta

	move_and_slide()

func trigger_dash() -> void:
	var forward := -global_transform.basis.z.normalized()
	velocity += forward * dash_impulse
	debt_weight += 0.5
