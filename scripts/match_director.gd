extends Node

const ROUND := 180.0
const SWAP_EVERY := 15.0
const NAMES := ["R", "G", "Y"]

var bodies: Array
var camera: Camera3D
var colors: Array
var active := 0
var time_left := ROUND
var swap_left := SWAP_EVERY
var view := 0
var over := false
var buttons := {}
var fingers := {}
var hud: Label
var warn: Label
var result: Label
var layer: CanvasLayer

func setup(list: Array, cam: Camera3D, palette: Array) -> void:
	bodies = list
	camera = cam
	colors = palette
	layer = CanvasLayer.new()
	add_child(layer)
	hud = _label(32)
	warn = _label(44)
	result = _label(48)
	for key in ["LEFT", "RIGHT", "DASH", "SWAP", "CAM VIEW", "RESTART", "DELAY +5s", "RUSH -5s"]:
		var panel := ColorRect.new()
		panel.color = Color(1, 1, 1, 0.18)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var text := Label.new()
		text.text = key
		text.set_anchors_preset(Control.PRESET_FULL_RECT)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text.add_theme_font_size_override("font_size", 26)
		panel.add_child(text)
		layer.add_child(panel)
		buttons[key] = panel
	get_viewport().size_changed.connect(_layout)
	_layout()
	restart()

func _label(font: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(l)
	return l

func _layout() -> void:
	var v := get_viewport().get_visible_rect().size
	var u := minf(v.x, v.y) * 0.18
	var big := Vector2(u * 1.2, u)
	# هامش أمان من الحواف والزوايا المنحنية وفتحة الكاميرا
	var mx := v.x * 0.09
	var my := v.y * 0.08
	var left := mx
	var left2 := mx + big.x + 15.0
	var right := v.x - mx - big.x
	var bottom := v.y - my - u
	_put("LEFT", Vector2(left, bottom), big)
	_put("RIGHT", Vector2(left2, bottom), big)
	_put("DELAY +5s", Vector2(left, bottom - u * 0.6 - 15.0), Vector2(big.x, u * 0.6))
	_put("RUSH -5s", Vector2(left2, bottom - u * 0.6 - 15.0), Vector2(big.x, u * 0.6))
	_put("DASH", Vector2(right, bottom), big)
	_put("SWAP", Vector2(right, bottom - u - 15.0), big)
	_put("CAM VIEW", Vector2(right, my), Vector2(big.x, u * 0.6))
	_put("RESTART", Vector2(right, my + u * 0.6 + 10.0), Vector2(big.x, u * 0.6))
	for pair in [[hud, 20.0], [warn, v.y * 0.24], [result, v.y * 0.32]]:
		pair[0].position = Vector2(0, pair[1])
		pair[0].size.x = v.x

func _put(key: String, pos: Vector2, size: Vector2) -> void:
	buttons[key].position = pos
	buttons[key].size = size

func restart() -> void:
	time_left = ROUND
	swap_left = SWAP_EVERY
	over = false
	result.text = ""
	warn.text = ""
	buttons["RESTART"].get_child(0).text = "RESTART"
	for b in bodies:
		b.reset()
	_control(0)

func _control(index: int) -> void:
	active = index
	for i in bodies.size():
		bodies[i].controlled = i == active

func _swap() -> void:
	_control((active + 1) % bodies.size())
	swap_left = SWAP_EVERY

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			fingers.erase(event.index)
	elif event is InputEventScreenDrag:
		var key: String = fingers.get(event.index, "")
		if key == "LEFT" or key == "RIGHT":
			for other in ["LEFT", "RIGHT"]:
				if buttons[other].get_rect().has_point(event.position):
					fingers[event.index] = other

func _press(finger: int, pos: Vector2) -> void:
	for key in buttons:
		if not buttons[key].get_rect().has_point(pos):
			continue
		fingers[finger] = key
		if key == "CAM VIEW":
			view = (view + 1) % 3
		elif key == "RESTART":
			restart()
		elif not over and key == "DASH":
			bodies[active].dash()
		elif not over and key == "SWAP":
			_swap()
		elif not over and key == "DELAY +5s":
			swap_left = minf(swap_left + 5.0, 30.0)
		elif not over and key == "RUSH -5s":
			swap_left = maxf(swap_left - 5.0, 1.0)

func _physics_process(delta: float) -> void:
	if not over:
		time_left -= delta
		swap_left -= delta
		if swap_left <= 0.0:
			_swap()
		var held := fingers.values()
		bodies[active].steer = float("RIGHT" in held) - float("LEFT" in held)
		for b in bodies:
			b.step(delta)
		warn.text = "SWAP IN %d" % ceili(swap_left) if swap_left <= 3.0 else ""
		warn.modulate = Color.ORANGE
		if time_left <= 0.0:
			_finish()
	_camera(delta)
	_hud()

func _ranking() -> Array:
	var order := bodies.duplicate()
	order.sort_custom(func(a, b): return a.s > b.s)
	return order

func _hud() -> void:
	var t := ceili(maxf(time_left, 0.0))
	var parts: Array = []
	for b in _ranking():
		parts.append("%s:%d" % [NAMES[b.lane], b.laps()])
	hud.text = "%d:%02d   SWAP %d\n%s\nYOU: %s" % [t / 60, t % 60, ceili(swap_left), " > ".join(parts), NAMES[active]]

func _finish() -> void:
	over = true
	warn.text = ""
	var order := _ranking()
	var text := "WINNER: %s\n" % NAMES[order[0].lane]
	for b in order:
		text += "\n%s   laps %d   %d m" % [NAMES[b.lane], b.laps(), int(b.s)]
	result.text = text
	result.modulate = colors[order[0].lane]
	buttons["RESTART"].get_child(0).text = "PLAY AGAIN"

func _camera(delta: float) -> void:
	var b: Node3D = bodies[active]
	var goal := Vector3(0, 60, 25)
	var look := Vector3.ZERO
	if view < 2:
		var back := b.global_transform.basis.z
		goal = b.position + back * (8.0 if view == 0 else 14.0) + Vector3(0, 5.0 if view == 0 else 14.0, 0)
		look = b.position - back * 4.0
	camera.position = camera.position.lerp(goal, minf(delta * 6.0, 1.0))
	camera.look_at(look)
