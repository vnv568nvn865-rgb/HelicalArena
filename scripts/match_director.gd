extends Node

@export var swap_interval_seconds: float = 15.0
@export var match_duration_seconds: float = 180.0
@export var body_count: int = 3

var active_body_index: int = 0
var time_until_swap: float = 15.0
var match_time_remaining: float = 180.0
var total_swaps: int = 0
var finishes_count: int = 0
var body_finishes: Array[int] = [0, 0, 0]
var last_swap_flash: float = 0.0
var is_match_over: bool = false

var _hud_label: Label = null
var _flash_rect: ColorRect = null
var _end_panel: PanelContainer = null
var _end_label: Label = null
var _held_steer: float = 0.0

func _ready() -> void:
	time_until_swap = swap_interval_seconds
	match_time_remaining = match_duration_seconds
	call_deferred("_initialize_match")

func _initialize_match() -> void:
	_bind_bodies()
	_create_hud()
	_sync_active_body_flags()
	_update_hud()

func _bind_bodies() -> void:
	var root := get_parent()
	if root == null:
		return
	var lane_xs := [-6.5, 0.0, 6.5]
	for i in range(body_count):
		var body := root.get_node_or_null("Body_%d" % i) as Node
		if body == null:
			continue
		body.set("lane_index", i)
		body.set("lane_x", lane_xs[i] if i < lane_xs.size() else float(i - 1) * 6.5)
		if body.has_signal("crossed_finish") and not body.is_connected("crossed_finish", _on_body_crossed_finish):
			body.crossed_finish.connect(_on_body_crossed_finish)
		if body.has_method("reset_to_start"):
			body.reset_to_start()

func _on_body_crossed_finish(body_index: int) -> void:
	if is_match_over:
		return
	finishes_count += 1
	if body_index >= 0 and body_index < body_finishes.size():
		body_finishes[body_index] += 1
	last_swap_flash = 0.25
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

	if last_swap_flash > 0.0:
		last_swap_flash = maxf(0.0, last_swap_flash - delta)
		if _flash_rect != null:
			var c := _flash_rect.color
			c.a = clampf(last_swap_flash * 0.45, 0.0, 0.25)
			_flash_rect.color = c

	_update_hud()

func _finish_match() -> void:
	is_match_over = true
	_held_steer = 0.0
	set_steer_input(0.0)
	_sync_active_body_flags()
	if _flash_rect != null:
		_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	if _end_panel != null:
		_end_label.text = "RACE COMPLETE! (3:00)\nFinishes: %d | Swaps: %d\nR:%d  G:%d  Y:%d" % [
			finishes_count, total_swaps, body_finishes[0], body_finishes[1], body_finishes[2]
		]
		_end_panel.visible = true
	_update_hud()

func _perform_swap() -> void:
	active_body_index = (active_body_index + 1) % body_count
	total_swaps += 1
	last_swap_flash = 0.55
	_sync_active_body_flags()
	set_steer_input(_held_steer)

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
	is_match_over = false
	_held_steer = 0.0
	active_body_index = 0
	total_swaps = 0
	finishes_count = 0
	body_finishes = [0, 0, 0]
	time_until_swap = swap_interval_seconds
	match_time_remaining = match_duration_seconds
	last_swap_flash = 0.3

	if _end_panel != null:
		_end_panel.visible = false

	_bind_bodies()
	_sync_active_body_flags()
	_update_hud()

func cycle_camera_view() -> void:
	var nodes := get_tree().get_nodes_in_group("view_rescue")
	for n in nodes:
		if n != null and n.has_method("cycle_cam_mode"):
			n.cycle_cam_mode()
			return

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

func _on_steer_down(val: float) -> void:
	_held_steer = val
	set_steer_input(_held_steer)

func _on_steer_up(val: float) -> void:
	if is_equal_approx(_held_steer, val):
		_held_steer = 0.0
		set_steer_input(0.0)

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
	top_bar.offset_left = 20.0
	top_bar.offset_top = 20.0
	top_bar.offset_right = 490.0
	top_bar.offset_bottom = 250.0
	top_bar.add_theme_constant_override("separation", 10)
	overlay.add_child(top_bar)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(430, 148)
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
	restart_btn.custom_minimum_size = Vector2(130, 52)
	restart_btn.focus_mode = Control.FOCUS_NONE
	restart_btn.pressed.connect(restart_match)
	actions.add_child(restart_btn)

	var cam_btn := Button.new()
	cam_btn.text = "CAM VIEW"
	cam_btn.custom_minimum_size = Vector2(130, 52)
	cam_btn.focus_mode = Control.FOCUS_NONE
	cam_btn.pressed.connect(cycle_camera_view)
	actions.add_child(cam_btn)

	var swap_btn := Button.new()
	swap_btn.text = "SWAP"
	swap_btn.custom_minimum_size = Vector2(110, 52)
	swap_btn.focus_mode = Control.FOCUS_NONE
	swap_btn.pressed.connect(cycle_next_body)
	actions.add_child(swap_btn)

	# أزرار التحكم اللمسية بالأسفل
	var bottom_bar := HBoxContainer.new()
	bottom_bar.anchor_left = 0.0
	bottom_bar.anchor_right = 1.0
	bottom_bar.anchor_top = 1.0
	bottom_bar.anchor_bottom = 1.0
	bottom_bar.offset_left = 24.0
	bottom_bar.offset_right = -24.0
	bottom_bar.offset_top = -124.0
	bottom_bar.offset_bottom = -24.0
	bottom_bar.add_theme_constant_override("separation", 16)
	overlay.add_child(bottom_bar)

	var left_btn := Button.new()
	left_btn.text = "◀ LEFT"
	left_btn.custom_minimum_size = Vector2(180, 96)
	left_btn.add_theme_font_size_override("font_size", 26)
	left_btn.focus_mode = Control.FOCUS_NONE
	left_btn.button_down.connect(_on_steer_down.bind(-1.0))
	left_btn.button_up.connect(_on_steer_up.bind(-1.0))
	bottom_bar.add_child(left_btn)

	var right_btn := Button.new()
	right_btn.text = "RIGHT ▶"
	right_btn.custom_minimum_size = Vector2(180, 96)
	right_btn.add_theme_font_size_override("font_size", 26)
	right_btn.focus_mode = Control.FOCUS_NONE
	right_btn.button_down.connect(_on_steer_down.bind(1.0))
	right_btn.button_up.connect(_on_steer_up.bind(1.0))
	bottom_bar.add_child(right_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(spacer)

	var dash_btn := Button.new()
	dash_btn.text = "⚡ DASH"
	dash_btn.custom_minimum_size = Vector2(210, 96)
	dash_btn.add_theme_font_size_override("font_size", 26)
	dash_btn.focus_mode = Control.FOCUS_NONE
	dash_btn.pressed.connect(trigger_active_dash)
	bottom_bar.add_child(dash_btn)

	_end_panel = PanelContainer.new()
	_end_panel.visible = false
	_end_panel.anchor_left = 0.5
	_end_panel.anchor_right = 0.5
	_end_panel.anchor_top = 0.5
	_end_panel.anchor_bottom = 0.5
	_end_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_end_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_end_panel.custom_minimum_size = Vector2(400, 220)
	overlay.add_child(_end_panel)

	var end_box := VBoxContainer.new()
	end_box.alignment = BoxContainer.ALIGNMENT_CENTER
	end_box.add_theme_constant_override("separation", 14)
	_end_panel.add_child(end_box)

	_end_label = Label.new()
	_end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_label.add_theme_font_size_override("font_size", 26)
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

	_hud_label.text = "Time: %02d:%02d | Laps: %d\nActive: %s\nNext Swap: %ds%s\nSwaps: %d" % [
		mins, rem_secs, finishes_count, current_name, secs, warn, total_swaps
	]
