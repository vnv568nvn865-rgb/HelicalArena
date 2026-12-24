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
	var root := get_parent()
	if root == null:
		return
	for child in root.get_children():
		if child.has_method("cycle_cam_mode"):
			child.cycle_cam_mode()
			return
		var rescue := child.get_node_or_null("ViewRescue")
		if rescue != null and rescue.has_method("cycle_cam_mode"):
			rescue.cycle_cam_mode()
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
		var body := root.get_node_or_null("Body_%d" % i) as CharacterBody3D
		if body != null:
			if i < _spawn_positions.size():
				body.global_position = _spawn_positions[i]
			body.velocity = Vector3.ZERO
			var angle := (TAU / float(max(1, body_count))) * float(i) - PI * 0.5
			body.rotation = Vector3(0.0, -angle + PI * 0.5, 0.0)
			body.set("steer_input", 0.0)

func _sync_active_body_flags() -> void:
	var root := get_parent()
	if root == null:
		return
	for i in range(body_count):
		var body := root.get_node_or_null("Body_%d" % i)
		if body != null:
			body.set("is_active_body", i == active_body_index and not is_match_over)
			if i != active_body_index or is_match_over:
				body.set("steer_input", 0.0)

func _create_hud() -> void:
	var root := get_parent()
	if root == null:
		return

	var old := root.get_node_or_null("SwapCoreHud")
	if old != null:
		old.queue_free()

	var layer := CanvasLayer.new()
	layer.name = "SwapCoreHud"
	layer.layer = 10

	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(overlay)

	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	overlay.add_child(_flash_rect)

	var top_bar := VBoxContainer.new()
	top_bar.anchor_left = 0.0
	top_bar.anchor_top = 0.0
	top_bar.offset_left = 20.0
	top_bar.offset_top = 20.0
	top_bar.offset_right = 460.0
	top_bar.offset_bottom = 250.0
	top_bar.add_theme_constant_override("separation", 10)
	overlay.add_child(top_bar)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 152)
	top_bar.add_child(panel)

	var label := Label.new()
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color.WHITE)
	panel.add_child(label)
	_hud_label = label

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	top_bar.add_child(actions)

	var restart_btn := Button.new()
	restart_btn.text = "RESTART"
	restart_btn.custom_minimum_size = Vector2(140, 52)
	restart_btn.focus_mode = Control.FOCUS_NONE
	restart_btn.pressed.connect(restart_match)
	actions.add_child(restart_btn)

	var cam_btn := Button.new()
	cam_btn.text = "CAM VIEW"
	cam_btn.custom_minimum_size = Vector2(140, 52)
	cam_btn.focus_mode = Control.FOCUS_NONE
	cam_btn.pressed.connect(cycle_camera_view)
	actions.add_child(cam_btn)

	_end_panel = PanelContainer.new()
	_end_panel.visible = false
	_end_panel.anchor_left = 0.5
	_end_panel.anchor_right = 0.5
	_end_panel.anchor_top = 0.5
	_end_panel.anchor_bottom = 0.5
	_end_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_end_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_end_panel.custom_minimum_size = Vector2(380, 200)
	overlay.add_child(_end_panel)

	var end_box := VBoxContainer.new()
	end_box.alignment = BoxContainer.ALIGNMENT_CENTER
	end_box.add_theme_constant_override("separation", 14)
	_end_panel.add_child(end_box)

	_end_label = Label.new()
	_end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_label.add_theme_font_size_override("font_size", 28)
	end_box.add_child(_end_label)

	var play_again_btn := Button.new()
	play_again_btn.text = "PLAY AGAIN"
	play_again_btn.custom_minimum_size = Vector2(180, 56)
	play_again_btn.focus_mode = Control.FOCUS_NONE
	play_again_btn.pressed.connect(restart_match)
	end_box.add_child(play_again_btn)

	root.add_child(layer)

func _update_hud() -> void:
	if _hud_label == null:
		return
	var secs := int(ceil(max(0.0, time_until_swap)))
	var total_secs := int(ceil(max(0.0, match_time_remaining)))
	var mins := total_secs / 60
	var rem_secs := total_secs % 60
	var body_names := ["Body_0 (Red)", "Body_1 (Green)", "Body_2 (Yellow)"]
	var current_name := body_names[active_body_index] if active_body_index < body_names.size() else "Body"

	var warn := ""
	if not is_match_over and secs <= 3:
		warn = "  [SWAP SOON!]"
		_hud_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
	else:
		_hud_label.add_theme_color_override("font_color", Color.WHITE)

	_hud_label.text = "Match: %02d:%02d | Goals: %d\nActive: %s\nNext Swap: %ds%s\nSwaps: %d" % [mins, rem_secs, goals_scored, current_name, secs, warn, total_swaps]
