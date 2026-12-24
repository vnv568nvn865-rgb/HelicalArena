extends Node

const ROUND := 180.0
const HOLD := 0.28
const NAMES := ["YOU", "BLUE", "YELLOW"]

var bodies: Array
var camera: Camera3D
var time_left := ROUND
var over := false
var buttons := {}
var fingers := {}
var hud: Label
var result: Label
var layer: CanvasLayer

func setup(list: Array, cam: Camera3D, _palette: Array) -> void:
	bodies = list
	camera = cam
	bodies[0].controlled = true
	layer = CanvasLayer.new()
	add_child(layer)
	hud = _label(32)
	result = _label(48)
	for key in ["LEFT", "RIGHT", "JUMP", "BOOST", "PLAY AGAIN"]:
		var panel := ColorRect.new()
		panel.color = Color(1, 1, 1, 0.22)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var text := _label(30, panel)
		text.text = key
		text.set_anchors_preset(Control.PRESET_FULL_RECT)
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		layer.add_child(panel)
		buttons[key] = panel
	get_viewport().size_changed.connect(_layout)
	_layout()
	restart()

func _label(font: int, parent: Node = null) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	(parent if parent else layer).add_child(l)
	return l

func _layout() -> void:
	var v := get_viewport().get_visible_rect().size
	var u := minf(v.x, v.y) * 0.2
	var size := Vector2(u * 1.3, u)
	var left := v.x * 0.09
	var right := v.x - left - size.x
	var low := v.y * 0.92 - u
	var high := low - u - 20.0
	_put("LEFT", Vector2(left, low), size)
	_put("BOOST", Vector2(left, high), size)
	_put("RIGHT", Vector2(right, low), size)
	_put("JUMP", Vector2(right, high), size)
	_put("PLAY AGAIN", Vector2((v.x - size.x * 1.6) / 2.0, v.y * 0.68), Vector2(size.x * 1.6, u))
	for pair in [[hud, 20.0], [result, v.y * 0.28]]:
		pair[0].position = Vector2(0, pair[1])
		pair[0].size.x = v.x

func _put(key: String, pos: Vector2, size: Vector2) -> void:
	buttons[key].position = pos
	buttons[key].size = size

func restart() -> void:
	time_left = ROUND
	over = false
	result.text = ""
	fingers.clear()
	buttons["PLAY AGAIN"].visible = false
	for b in bodies:
		b.reset()

func _input(event: InputEvent) -> void:
	if not event is InputEventScreenTouch:
		return
	if not event.pressed:
		fingers.erase(event.index)
		return
	for key in buttons:
		var button: ColorRect = buttons[key]
		if not button.visible or not button.get_rect().has_point(event.position):
			continue
		if key == "PLAY AGAIN":
			restart()
		elif not over:
			if key == "JUMP":
				bodies[0].jump()
			elif key == "BOOST":
				bodies[0].dash()
			else:
				var dir := -1 if key == "LEFT" else 1
				bodies[0].move(dir)
				fingers[event.index] = {"dir": dir, "time": 0.0}
		return

func _physics_process(delta: float) -> void:
	if not over:
		time_left -= delta
		# الضغط المطول ينقل مساراً ثانياً
		for f in fingers.values():
			var before: float = f.time
			f.time += delta
			if before < HOLD and f.time >= HOLD:
				bodies[0].move(f.dir)
		for b in bodies:
			b.step(delta)
		var lead = _ranking()[0]
		if time_left <= 0.0 or lead.s >= lead.track.length:
			_finish()
	buttons["BOOST"].modulate.a = 0.35 if bodies[0].cooldown > 0.0 else 1.0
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
		parts.append("%s %d%%" % [NAMES[b.lane], int(100.0 * b.s / b.track.length)])
	hud.text = "v4   %d:%02d\n%s" % [t / 60, t % 60, "  >  ".join(parts)]

func _finish() -> void:
	over = true
	var winner: int = _ranking()[0].lane
	result.text = "YOU WIN!" if winner == 0 else "%s WINS" % NAMES[winner]
	buttons["PLAY AGAIN"].visible = true

func _camera(delta: float) -> void:
	var b: Node3D = bodies[0]
	var goal := b.position + b.global_transform.basis.z * 10.0 + Vector3(0, 6.5, 0)
	camera.position = camera.position.lerp(goal, minf(delta * 5.0, 1.0))
	camera.look_at(b.position + Vector3(0, 1.0, 0))
