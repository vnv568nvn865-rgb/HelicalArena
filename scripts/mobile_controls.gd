extends CanvasLayer

@export var director_path: NodePath = NodePath("../MatchDirector")
var director: Node = null

var left_button: Button
var right_button: Button
var dash_button: Button
var switch_button: Button
var vote_button: Button

func _ready() -> void:
	if has_node(director_path):
		director = get_node(director_path)
	_build_ui()

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	left_button = _make_button("LEFT", Vector2(24, 580), Vector2(120, 96))
	right_button = _make_button("RIGHT", Vector2(160, 580), Vector2(120, 96))
	dash_button = _make_button("DASH", Vector2(1010, 580), Vector2(120, 96))
	switch_button = _make_button("SWITCH", Vector2(1140, 580), Vector2(120, 96))
	vote_button = _make_button("VOTE 30M", Vector2(1080, 24), Vector2(176, 64))

	for btn in [left_button, right_button, dash_button, switch_button, vote_button]:
		root.add_child(btn)

	left_button.button_down.connect(func(): _steer(-1.0))
	left_button.button_up.connect(func(): _steer(0.0))

	right_button.button_down.connect(func(): _steer(1.0))
	right_button.button_up.connect(func(): _steer(0.0))

	dash_button.pressed.connect(func():
		if director and director.has_method("trigger_active_dash"):
			director.trigger_active_dash()
	)

	switch_button.pressed.connect(func():
		if director and director.has_method("cycle_next_body"):
			director.cycle_next_body()
	)

	vote_button.pressed.connect(func():
		if director and director.has_method("request_30m_vote"):
			director.request_30m_vote()
	)

func _make_button(label: String, pos: Vector2, size: Vector2) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.position = pos
	btn.size = size
	return btn

func _steer(val: float) -> void:
	if director and director.has_method("set_steer_input"):
		director.set_steer_input(val)
