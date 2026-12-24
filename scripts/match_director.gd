extends Node

const ROUND := 180.0
const NAMES := ["YOU", "BLUE", "YELLOW"]

var bodies: Array
var camera: Camera3D
var time_left := ROUND
var over := false
var buttons := {}
var wait := 0.0
var started := false
var last_count := 0
var players := {}
var minimap: Control
var root: Control
var hud: Label
var result: Label
var layer: CanvasLayer

func setup(list: Array, cam: Camera3D, _palette: Array) -> void:
	bodies = list
	camera = cam
	bodies[0].controlled = true
	layer = CanvasLayer.new()
	add_child(layer)
	# قياس ثابت للواجهة مهما كانت إعدادات المشروع
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	var window := get_window()
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	window.content_scale_size = Vector2i(1280, 720)
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud = _label(30)
	_anchor(hud, 0.0, 0.0, 1.0, 0.0, Rect2(0, 16, 0, 90))
	result = _label(72)
	_anchor(result, 0.0, 0.3, 1.0, 0.3, Rect2(0, 0, 0, 100))
	# الأزرار مثبتة على الزوايا: x = المسافة من الحافة، y = من الأسفل
	_button("LEFT", 0.0, Rect2(90, -190, 180, 140))
	_button("BOOST", 0.0, Rect2(90, -350, 180, 140))
	_button("RIGHT", 1.0, Rect2(-270, -190, 180, 140))
	_button("JUMP", 1.0, Rect2(-270, -350, 180, 140))
	_button("PLAY", 0.5, Rect2(-150, -250, 300, 120))
	minimap = Control.new()
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(minimap)
	_anchor(minimap, 1.0, 0.0, 1.0, 0.0, Rect2(-290, 30, 200, 200))
	minimap.draw.connect(_draw_map)
	_sound("jump", 350.0, 700.0, 0.15)
	_sound("boost", 200.0, 900.0, 0.4)
	_sound("hit", 180.0, 60.0, 0.25)
	_sound("beep", 600.0, 600.0, 0.12)
	_sound("go", 900.0, 900.0, 0.35)
	restart()
	started = false
	buttons["PLAY"].visible = true
	result.text = "HELICAL ARENA"

func _anchor(c: Control, l: float, t: float, r: float, b: float, rect: Rect2) -> void:
	c.anchor_left = l
	c.anchor_top = t
	c.anchor_right = r
	c.anchor_bottom = b
	c.offset_left = rect.position.x
	c.offset_top = rect.position.y
	c.offset_right = rect.position.x + rect.size.x
	c.offset_bottom = rect.position.y + rect.size.y

func _button(key: String, side: float, rect: Rect2) -> void:
	var panel := ColorRect.new()
	panel.color = Color(1, 1, 1, 0.22)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)
	_anchor(panel, side, 1.0, side, 1.0, rect)
	var text := _label(34, panel)
	text.text = key
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	buttons[key] = panel

# أصوات قصيرة مولدة بالكود، دون ملفات
func _sound(key: String, from: float, to: float, length: float) -> void:
	var rate := 22050
	var count := int(rate * length)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var k := float(i) / count
		phase += TAU * lerpf(from, to, k) / rate
		data.encode_s16(i * 2, int(sin(phase) * (1.0 - k) * 9000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	var player := AudioStreamPlayer.new()
	player.stream = wav
	add_child(player)
	players[key] = player

func _draw_map() -> void:
	var half := minimap.size / 2.0
	var k := half.x / 155.0
	minimap.draw_circle(half, half.x, Color(0, 0, 0, 0.45))
	for body in bodies:
		var track = body.track
		var line := PackedVector2Array()
		for i in 121:
			var p: Vector3 = track.point(body.lane, track.length * i / 120.0, 0.0)
			line.append(half + Vector2(p.x, p.z) * k)
		minimap.draw_polyline(line, Color(track.COLORS[body.lane], 0.5), 2.0)
	for body in bodies:
		var dot := half + Vector2(body.position.x, body.position.z) * k
		minimap.draw_circle(dot, 7.0 if body.lane == 0 else 5.0, body.track.COLORS[body.lane])
	minimap.draw_circle(half, 5.0, Color.WHITE)

func _label(font: int, parent: Node = null) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	(parent if parent else root).add_child(l)
	return l

func restart() -> void:
	time_left = ROUND
	over = false
	started = true
	wait = 3.0
	last_count = 0
	result.text = ""
	buttons["PLAY"].visible = false
	for b in bodies:
		b.reset()

func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch and event.pressed):
		return
	for key in buttons:
		var button: ColorRect = buttons[key]
		if not button.visible or not button.get_global_rect().has_point(event.position):
			continue
		if key == "PLAY":
			restart()
		elif started and not over and wait <= 0.0:
			if key == "JUMP":
				bodies[0].jump()
			elif key == "BOOST":
				bodies[0].dash()
			else:
				bodies[0].move(-1 if key == "LEFT" else 1)
		return

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if started and not over:
		if wait > 0.0:
			var count := ceili(wait)
			if count != last_count:
				last_count = count
				result.text = str(count)
				players["beep"].play()
			wait -= delta
			if wait <= 0.0:
				result.text = ""
				players["go"].play()
		else:
			time_left -= delta
			for b in bodies:
				b.step(delta)
			if bodies[0].sfx != "":
				players[bodies[0].sfx].play()
				bodies[0].sfx = ""
			var lead = _ranking()[0]
			if time_left <= 0.0 or lead.s >= lead.track.length:
				_finish()
	buttons["BOOST"].modulate.a = 0.35 if bodies[0].cooldown > 0.0 else 1.0
	_camera(delta)
	_hud()
	minimap.queue_redraw()

func _ranking() -> Array:
	var order := bodies.duplicate()
	order.sort_custom(func(a, b): return a.s > b.s)
	return order

func _hud() -> void:
	var t := ceili(maxf(time_left, 0.0))
	var parts: Array = []
	for b in _ranking():
		parts.append("%s %d%%" % [NAMES[b.lane], int(100.0 * b.s / b.track.length)])
	hud.text = "v5   %d:%02d\n%s" % [t / 60, t % 60, "  >  ".join(parts)]

func _finish() -> void:
	over = true
	var winner: int = _ranking()[0].lane
	result.text = "YOU WIN!" if winner == 0 else "%s WINS" % NAMES[winner]
	buttons["PLAY"].visible = true
	buttons["PLAY"].get_child(0).text = "PLAY AGAIN"

func _camera(delta: float) -> void:
	var b: Node3D = bodies[0]
	var goal := b.position + b.global_transform.basis.z * 10.0 + Vector3(0, 6.5, 0)
	camera.position = camera.position.lerp(goal, 1.0 - exp(-7.0 * delta))
	camera.look_at(b.position + Vector3(0, 1.0, 0))
