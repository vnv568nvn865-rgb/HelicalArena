extends Node

signal switch_window_opened(window_index: int)
signal body_switched(from_index: int, to_index: int)
signal match_ended

@export var match_duration_sec: float = 300.0
@export var switch_windows_count: int = 6
@export var greedy_center_pull: float = 1.5

var elapsed_sec: float = 0.0
var active_body_index: int = 0
var bodies: Array = []
var triggered_windows: Array[int] = []
var is_finished: bool = false

func _ready() -> void:
	for child in get_parent().get_children():
		if child is CharacterBody3D:
			bodies.append(child)

func _process(delta: float) -> void:
	if is_finished:
		return

	elapsed_sec += delta
	_check_switch_windows()
	_apply_greedy_center_pull(delta)

	if elapsed_sec >= match_duration_sec:
		is_finished = true
		match_ended.emit()

func _check_switch_windows() -> void:
	var window_interval := match_duration_sec / float(switch_windows_count + 1)
	for i in range(1, switch_windows_count + 1):
		if i in triggered_windows:
			continue
		if elapsed_sec >= window_interval * float(i):
			triggered_windows.append(i)
			switch_window_opened.emit(i)

func switch_to_body(target_index: int) -> void:
	if target_index < 0 or target_index >= bodies.size() or target_index == active_body_index:
		return

	var old_body: CharacterBody3D = bodies[active_body_index]
	var new_body: CharacterBody3D = bodies[target_index]

	var inherited_velocity := old_body.velocity
	var inherited_debt: float = old_body.debt_weight if "debt_weight" in old_body else 0.0

	new_body.velocity = inherited_velocity
	if "debt_weight" in new_body:
		new_body.debt_weight = inherited_debt + 0.75
	if "momentum" in old_body and "momentum" in new_body:
		new_body.momentum = old_body.momentum

	var prev_index := active_body_index
	active_body_index = target_index
	body_switched.emit(prev_index, target_index)

func _apply_greedy_center_pull(delta: float) -> void:
	for body in bodies:
		if body is CharacterBody3D:
			var to_center := Vector3.ZERO - body.global_position
			to_center.y = 0.0
			if to_center.length() > 0.1:
				body.velocity += to_center.normalized() * greedy_center_pull * delta
