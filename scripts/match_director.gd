extends Node

signal switch_window_opened(window_index: int)
signal body_switched(from_index: int, to_index: int)
signal match_ended

@export var match_duration_sec: float = 300.0
@export var switch_windows_count: int = 6
@export var greedy_center_pull: float = 1.5
@export var max_center_pull_bonus: float = 4.5
@export var max_speed_bonus: float = 6.0

@export var curses_node_path: NodePath = NodePath("../AsymmetricCurses")
@export var vote_node_path: NodePath = NodePath("../Vote30mSystem")

var elapsed_sec: float = 0.0
var active_body_index: int = 0
var bodies: Array[CharacterBody3D] = []
var triggered_windows: Array[int] = []
var is_finished: bool = false

var curses_node: Node = null
var vote_node: Node = null

func _ready() -> void:
	var parent_node := get_parent()
	if parent_node != null:
		for child in parent_node.get_children():
			if child is CharacterBody3D:
				bodies.append(child as CharacterBody3D)

	if has_node(curses_node_path):
		curses_node = get_node(curses_node_path)
	if has_node(vote_node_path):
		vote_node = get_node(vote_node_path)
		if vote_node.has_signal("vote_resolved"):
			vote_node.vote_resolved.connect(_on_vote_resolved)

func _process(delta: float) -> void:
	if is_finished:
		return

	elapsed_sec += delta
	var progress := clampf(elapsed_sec / maxf(match_duration_sec, 1.0), 0.0, 1.0)

	_sync_pace_with_time(progress)
	_check_switch_windows()
	_apply_greedy_center_pull(delta, progress)

	if elapsed_sec >= match_duration_sec:
		is_finished = true
		match_ended.emit()

func _sync_pace_with_time(progress: float) -> void:
	for body in bodies:
		if "min_forward_speed" in body:
			var base_min := 6.0
			body.min_forward_speed = base_min + (max_speed_bonus * progress)

func _check_switch_windows() -> void:
	var window_interval := match_duration_sec / float(switch_windows_count + 1)
	for i in range(1, switch_windows_count + 1):
		if i in triggered_windows:
			continue
		if elapsed_sec >= window_interval * float(i):
			triggered_windows.append(i)
			switch_window_opened.emit(i)
			if curses_node != null and curses_node.has_method("roll_curses_for_bodies"):
				curses_node.roll_curses_for_bodies(bodies)

func switch_to_body(target_index: int) -> void:
	if bodies.is_empty():
		return
	var wrapped_index := posmod(target_index, bodies.size())
	if wrapped_index == active_body_index:
		return

	var old_body: CharacterBody3D = bodies[active_body_index]
	var new_body: CharacterBody3D = bodies[wrapped_index]

	var inherited_velocity: Vector3 = old_body.velocity
	var inherited_debt: float = old_body.debt_weight if "debt_weight" in old_body else 0.0

	new_body.velocity = inherited_velocity
	if "debt_weight" in new_body:
		new_body.debt_weight = inherited_debt + 0.75
	if "momentum" in old_body and "momentum" in new_body:
		new_body.momentum = old_body.momentum

	var prev_index := active_body_index
	active_body_index = wrapped_index
	body_switched.emit(prev_index, wrapped_index)

func cycle_next_body() -> void:
	switch_to_body(active_body_index + 1)

func trigger_active_dash() -> void:
	if bodies.is_empty():
		return
	var active_body: CharacterBody3D = bodies[active_body_index]
	if active_body.has_method("trigger_dash"):
		active_body.trigger_dash()

func set_steer_input(value: float) -> void:
	if bodies.is_empty():
		return
	var active_body: CharacterBody3D = bodies[active_body_index]
	if "steer_input" in active_body:
		active_body.steer_input = clampf(value, -1.0, 1.0)

func request_30m_vote() -> void:
	if vote_node != null and vote_node.has_method("start_vote"):
		vote_node.start_vote()

func _on_vote_resolved(passed: bool, _yes_votes: int, _total_voters: int) -> void:
	if passed and vote_node != null and vote_node.has_method("apply_regress_to_bodies"):
		vote_node.apply_regress_to_bodies(bodies)

func _apply_greedy_center_pull(delta: float, progress: float) -> void:
	var pull := greedy_center_pull + (max_center_pull_bonus * progress)
	for body in bodies:
		if body is CharacterBody3D:
			var char_body := body as CharacterBody3D
			var to_center: Vector3 = Vector3.ZERO - char_body.global_position
			to_center.y = 0.0
			if to_center.length() > 0.1:
				char_body.velocity += to_center.normalized() * pull * delta
