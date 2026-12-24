extends Node

@export var swap_interval_seconds: float = 15.0
@export var match_duration_seconds: float = 180.0 # 3 دقائق
@export var body_count: int = 3
@export var spawn_radius: float = 13.0
@export var goal_radius: float = 4.6
@export var goal_cooldown_seconds: float = 2.5

var active_body_index: int = 0
var time_until_swap: float = 15.0
var match_time_remaining: float = 180.0
var total_swaps: int = 0
var goals_scored: int = 0
var last_swap_flash: float = 0.0
var is_match_over: bool = false

var _hud_label: Label = null
var _flash_rect: ColorRect = null
var _end_panel: PanelContainer = null
var _end_label: Label = null
var _spawn_positions: Array[Vector3] = []
var _goal_cooldowns: Array[float] = []

func _ready() -> void:
	time_until_swap = swap_interval_seconds
	match_time_remaining = match_duration_seconds
	_goal_cooldowns.resize(body_count)
	_goal_cooldowns.fill(0.0)
	call_deferred("_initialize_match")

func _initialize_match() -> void:
	_capture_spawn_positions()
	_apply_clean_spawn_positions()
	_create_hud()
	_sync_active_body_flags()
	_update_hud()

func _process(delta: float) -> void:
	if is_match_over:
		return

	match_time_remaining = maxf(0.0, match_time_remaining - delta)
	if match_time_remaining <= 0.0:
		_finish_match()
		return

	time_until_swap -= delta
	if time_until_swap <= 0.0:
		_perform_swap()
		time_until_swap = swap_interval_seconds

	_check_center_goals(delta)

	if last_swap_flash > 0.0:
		last_swap_flash = maxf(0.0, last_swap_flash - delta)
		if _flash_rect != null:
			var c := _flash_rect.color
			c.a = clampf(last_swap_flash * 0.45, 0.0, 0.28)
			_flash_rect.color = c

	_update_hud()

func _check_center_goals(delta: float) -> void:
	var root := get_parent()
	if root == null:
		return

	for i in range(body_count):
		if i < _goal_cooldowns.size() and _goal_cooldowns[i] > 0.0:
			_goal_cooldowns[i] = maxf(0.0, _goal_cooldowns[i] - delta)
			continue

		var body := root.get_node_or_null("Body_%d" % i) as Node3D
		if body == null:
			continue

		var flat_dist := Vector2(body.global_position.x, body.global_position.z).length()
		if flat_dist <= goal_radius:
			goals_scored += 1
			if i < _goal_cooldowns.size():
				_goal_cooldowns[i] = goal_cooldown_seconds
			last_swap_flash = maxf(last_swap_flash, 0.22)

func _finish_match() -> void:
	is_match_over = true
	set_steer_input(0.0)
	_sync_active_body_flags()
	if _flash_rect != null:
		_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	if _end_panel != null:
		_end_label.text = "TIME UP! (3:00)\nGoals: %d | Swaps: %d" % [goals_scored, total_swaps]
		_end_panel.visible = true
	_update_hud()

func _perform_swap() -> void:
	active_body_index = (active_body_index + 1) % body_count
	total_swaps += 1
	last_swap_flash = 0.65
	_sync_active_body_flags()

func delay_swap(seconds: float = 5.0) -> void:
	if is_match_over:
		return
	time_until_swap += maxf(0.0, seconds)
	_update_hud()

func rush_swap(seconds: float = 5.0) -> void:
	if is_match_over:
		return
	time_until_swap = maxf(1.0, time_until_swap - maxf(0.0, seconds))
	_update_hud()

func set_steer_input(val: float) -> void:
	var root := get_parent()
	if root == null:
		return
	var effective_val := 0.0 if is_match_over else val
	for i in range(body_count):
		var body := root.get_node_or_null("Body_%d" % i)
		if body != null:
			body.set("steer_input", effective_val if i == active_body_index else 0.0)

func trigger_active_dash() -> void:
	if is_match_over:
		return
	var root := get_parent()
	if root == null:
		return
	var body := root.get_node_or_null("Body_%d" % active_body_index)
	if body != null and body.has_method("trigger_dash"):
		body.trigger_dash()

func cycle_next_body() -> void:
	if is_match_over:
		return
	_perform_swap()
	time_until_swap = swap_interval_seconds
	_update_hud()

func restart_match() -> void:
	var root := get_parent()
	if root == null:
		return

	is_match_over = false
	active_body_index = 0
	total_swaps = 0
	goals_scored = 0
	time_until_swap = swap_interval_seconds
	match_time_remaining = match_duration_seconds
	last_swap_flash = 0.35
	_goal_cooldowns.fill(0.0)

	if _end_panel != null:
		_end_panel.visible = false

	_apply_clean_spawn_positions()
	_sync_active_body_flags()
	_update_hud()

func cycle_camera_view() -> void:
	var nodes := get_tree().get_nodes_in_group("view_rescue")
	for n in nodes:
		if n != null and n.has_method("cycle_cam_mode"):
			n.cycle_cam_mode()
			return

func _capture_spawn_positions() -> void:
	_spawn_positions.clear()
	for i in range(body_count):
		var angle := (TAU / float(max(1, body_count))) * float(i) - PI * 0.5
		_spawn_positions.append(Vector3(cos(angle) * spawn_radius, 1.5, sin(angle) * spawn_radius))

func _apply_clean_spawn_positions() -> void:
	var root := get_parent()
	if root == null:
		return
	for i in range(body_count):
		var body := root.get_node_or
