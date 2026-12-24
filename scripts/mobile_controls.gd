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
	director = _resolve_director()
	_build_ui()

func _resolve_director() -> Node:
	if has_node(director_path):
		return get_node(director_path)
	var parent := get_parent()
	if parent != null:
		var found := parent.get_node_or_null("MatchDirector")
		if found != null:
			return found
	return null

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	left_button = _make_button("LEFT", Vector2(24, 580), Vector2(120, 96))
	right_button = _make_button("RIGHT", Vector2(160, 580), Vector2(120, 96))
	dash_button = _make_button("DASH", Vector2(960, 580), Vector2(120, 96))
	switch_button = _make_button("SWITCH", Vector2(1096, 580), Vector2(140, 96))

	delay_button = _make_button("DELAY +5s", Vector2(920, 24), Vector2(150, 56))
	rush_button = _make_button("RUSH -5s", Vector2(1082, 24), Vector2(150, 56))

	for btn in [left_button, right_button, dash_button, switch_button, delay_button, rush_button]:
		root.add_child(btn)

	left_button.button_down.connect(func(): _steer(-1.0))
	left_button.button_up.connect(func(): _steer(0.0))

	right_button.button_down.connect(func(): _steer(1.0))
	right_button.button_up.connect(func(): _steer(0.0))

	dash_button.pressed.connect(func():
		if director != null and director.has_method("trigger_active_dash"):
			director.trigger_active_dash()
	)

	switch_button.pressed.connect(func():
		if director != null and director.has_method("cycle_next_body"):
			director.cycle_next_body()
	)

	delay_button.pressed.connect(func():
		if director != null and director.has_method("delay_swap"):
			director.delay_swap(5.0)
	)

	rush_button.pressed.connect(func():
		if director != null and director.has_method("rush_swap"):
			director.rush_swap(5.0)
	)

func _make_button(label: String, pos: Vector2, size: Vector2) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.position = pos
	btn.size = size
	return btn

func _steer(val: float) -> void:
	if director != null and director.has_method("set_steer_input"):
		director.set_steer_input(val)
