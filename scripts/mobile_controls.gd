extends CanvasLayer

@export var director_path: NodePath = NodePath("../MatchDirector")
var director: Node = null

var left_button: Button
var right_button: Button
var dash_button: Button
var switch_button: Button
var delay_button: Button
var rush_button: Button

func _ready() -> void:
	layer = 20
	director = _resolve_director()
	_build_ui()

func _resolve_director() -> Node:
	if director != null and is_instance_valid(director):
		return director
	if has_node(director_path):
		director = get_node(director_path)
		return director
	var parent := get_parent()
	if parent != null:
		var found := parent.get_node_or_null("MatchDirector")
		if found != null:
			director = found
			return director
	return null

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# شريط علوي يمين: تقديم / تأخير موعد التبديل
	var top_right := HBoxContainer.new()
	top_right.anchor_left = 1.0
	top_right.anchor_right = 1.0
	top_right.anchor_top = 0.0
	top_right.anchor_bottom = 0.0
	top_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_right.offset_left = -280.0
	top_right.offset_right = -20.0
	top_right.offset_top = 20.0
	top_right.offset_bottom = 76.0
	top_right.add_theme_constant_override("separation", 10)
	root.add_child(top_right)

	delay_button = _make_button("DELAY +5s", Vector2(130, 56), 18)
	rush_button = _make_button("RUSH -5s", Vector2(130, 56), 18)
	top_right.add_child(delay_button)
	top_right.add_child(rush_button)

	# شريط سفلي يسار: التوجيه (LEFT / RIGHT)
	var bottom_left := HBoxContainer.new()
	bottom_left.anchor_left = 0.0
	bottom_left.anchor_right = 0.0
	bottom_left.anchor_top = 1.0
	bottom_left.anchor_bottom = 1.0
	bottom_left.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom_left.offset_left = 20.0
	bottom_left.offset_right = 260.0
	bottom_left.offset_top = -116.0
	bottom_left.offset_bottom = -20.0
	bottom_left.add_theme_constant_override("separation", 12)
	root.add_child(bottom_left)

	left_button = _make_button("LEFT", Vector2(116, 92), 22)
	right_button = _make_button("RIGHT", Vector2(116, 92), 22)
	bottom_left.add_child(left_button)
	bottom_left.add_child(right_button)

	# شريط سفلي يمين: الاندفاع والتبديل اليدوي (DASH / SWITCH)
	var bottom_right := HBoxContainer.new()
	bottom_right.anchor_left = 1.0
	bottom_right.anchor_right = 1.0
	bottom_right.anchor_top = 1.0
	bottom_right.anchor_bottom = 1.0
	bottom_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bottom_right.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom_right.offset_left = -276.0
	bottom_right.offset_right = -20.0
	bottom_right.offset_top = -116.0
	bottom_right.offset_bottom = -20.0
	bottom_right.add_theme_constant_override("separation", 12)
	root.add_child(bottom_right)

	dash_button = _make_button("DASH", Vector2(114, 92), 22)
	switch_button = _make_button("SWITCH", Vector2(138, 92), 22)
	bottom_right.add_child(dash_button)
	bottom_right.add_child(switch_button)

	left_button.button_down.connect(func(): _steer(-1.0))
	left_button.button_up.connect(func(): _steer(0.0))

	right_button.button_down.connect(func(): _steer(1.0))
	right_button.button_up.connect(func(): _steer(0.0))

	dash_button.pressed.connect(func():
		var d := _resolve_director()
		if d != null and d.has_method("trigger_active_dash"):
			d.trigger_active_dash()
	)

	switch_button.pressed.connect(func():
		var d := _resolve_director()
		if d != null and d.has_method("cycle_next_body"):
			d.cycle_next_body()
	)

	delay_button.pressed.connect(func():
		var d := _resolve_director()
		if d != null and d.has_method("delay_swap"):
			d.delay_swap(5.0)
	)

	rush_button.pressed.connect(func():
		var d := _resolve_director()
		if d != null and d.has_method("rush_swap"):
			d.rush_swap(5.0)
	)

func _make_button(label: String, min_size: Vector2, font_size: int) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.custom_minimum_size = min_size
	btn.add_theme_font_size_override("font_size", font_size)
	btn.focus_mode = Control.FOCUS_NONE
	return btn

func _steer(val: float) -> void:
	var d := _resolve_director()
	if d != null and d.has_method("set_steer_input"):
		d.set_steer_input(val)
