extends Node

const ROUND := 180.0
const NAMES := ["YOU", "BLUE", "YELLOW"]
const SHOP := [["CAP", 10], ["CROWN", 30], ["PARTY HAT", 20]]
const SFX_DIR := "res://assets/sfx"
const AUDIO_EXTS := ["ogg", "wav", "mp3"]

var bodies: Array = []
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
var wallet := 0
var best_time := -1.0
var owned: Array = []
var item := -1
var worn := -1
var muted := false
var hud: Label
var flow_label: Label
var result: Label
var layer: CanvasLayer
var _app_paused := false
var _map_timer := 0.0
var _music_player: AudioStreamPlayer
var _flow := 0
var _flow_timer := 0.0
var _race_elapsed := 0.0
var _base_fov := 75.0

func setup(list: Array, cam: Camera3D, _palette: Array) -> void:
	bodies = list
	camera = cam
	if bodies.is_empty():
		return
	bodies[0].controlled = true

	if camera != null and is_instance_valid(camera):
		_base_fov = camera.fov

	if layer != null and is_instance_valid(layer):
		layer.queue_free()
	buttons.clear()
	players.clear()

	layer = CanvasLayer.new()
	add_child(layer)

	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	var window := get_window()
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	window.content_scale_size = Vector2i(1280, 720)

	root = Control.new()
	root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	hud = _label(28)
	_anchor(hud, 0.0, 0.0, 0.72, 0.0, Rect2(20, 14, 0, 96))
	hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	flow_label = _label(32)
	_anchor(flow_label, 0.0, 0.14, 0.55, 0.0, Rect2(20, 0, 0, 48))
	flow_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	flow_label.modulate = Color(0.3, 1.0, 0.9)

	result = _label(68)
	_anchor(result, 0.0, 0.28, 1.0, 0.3, Rect2(0, 0, 0, 130))

	_button("LEFT", 0.0, Rect2(80, -195, 190, 145), Color(0.15, 0.45, 0.95, 0.35))
	_button("BOOST", 0.0, Rect2(80, -355, 190, 145), Color(0.0, 0.85, 0.95, 0.42))
	_button("RIGHT", 1.0, Rect2(-270, -195, 190, 145), Color(0.15, 0.45, 0.95, 0.35))
	_button("JUMP", 1.0, Rect2(-270, -355, 190, 145), Color(1.0, 0.72, 0.15, 0.42))
	_button("PLAY", 0.5, Rect2(-165, -255, 330, 125), Color(0.1, 0.82, 0.45, 0.65))

	minimap = Control.new()
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(minimap)
	_anchor(minimap, 1.0, 0.0, 1.0, 0.0, Rect2(-290, 24, 210, 210))
	minimap.draw.connect(_draw_map)

	for key in ["jump", "boost", "hit", "beep", "go", "shield", "spring", "slow", "coin"]:
		_load_sfx(key)
	_load_music()

	_button("SHOP", 0.5, Rect2(-325, -118, 205, 82), Color(0.2, 0.22, 0.3, 0.6))
	_button("BUY", 0.5, Rect2(-102, -118, 205, 82), Color(0.95, 0.68, 0.1, 0.6))
	_button("SOUND", 0.5, Rect2(121, -118, 205, 82), Color(0.2, 0.22, 0.3, 0.6))

	var file := ConfigFile.new()
	if file.load("user://save.cfg") == OK:
		wallet = file.get_value("p", "wallet", 0)
		owned = file.get_value("p", "owned", [])
		worn = file.get_value("p", "worn", -1)
		muted = file.get_value("p", "muted", false)
		best_time = file.get_value("p", "best_time", -1.0)
	AudioServer.set_bus_mute(0, muted)
	bodies[0].wear(worn)

	restart()
	_menu(true)
	started = false
	if buttons.has("PLAY") and is_instance_valid(buttons["PLAY"]):
		buttons["PLAY"].visible = true
	result.text = "HELICAL ARENA"

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			_app_paused = true
			AudioServer.set_bus_mute(0, true)
			if _music_player != null and is_instance_valid(_music_player):
				_music_player.stream_paused = true
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			_app_paused = false
			AudioServer.set_bus_mute(0, muted)
			if _music_player != null and is_instance_valid(_music_player):
				_music_player.stream_paused = false
			if minimap != null and is_instance_valid(minimap):
				minimap.queue_redraw()

func _anchor(c: Control, l: float, t: float, r: float, b: float, rect: Rect2) -> void:
	c.anchor_left = l
	c.anchor_top = t
	c.anchor_right = r
	c.anchor_bottom = b
	c.offset_left = rect.position.x
	c.offset_top = rect.position.y
	c.offset_right = rect.position.x + rect.size.x
	c.offset_bottom = rect.position.y + rect.size.y

func _button(key: String, side: float, rect: Rect2, tint := Color(1, 1, 1, 0.25)) -> void:
	var panel := ColorRect.new()
	panel.color = tint
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)
	_anchor(panel, side, 1.0, side, 1.0, rect)
	var text := _label(34, panel)
	text.text = key
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	buttons[key] = panel

func _load_audio_stream(base_name: String) -> AudioStream:
	for ext in AUDIO_EXTS:
		var path := "%s/%s.%s" % [SFX_DIR, base_name, ext]
		if ResourceLoader.exists(path):
			var res := ResourceLoader.load(path)
			if res is AudioStream:
				return res as AudioStream
	return null

func _load_sfx(key: String) -> void:
	var stream := _load_audio_stream(key)
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	add_child(player)
	players[key] = player

func _load_music() -> void:
	if _music_player != null and is_instance_valid(_music_player):
		_music_player.queue_free()
		_music_player = null
	var stream := _load_audio_stream("music")
	if stream == null:
		return
	_music_player = AudioStreamPlayer.new()
	_music_player.stream = stream
	_music_player.volume_db = -6.0
	add_child(_music_player)
	_music_player.play()

func _play_sound(key: String) -> void:
	if _app_paused:
		return
	if players.has(key) and is_instance_valid(players[key]):
		players[key].play()

func _clash() -> void:
	if bodies.size() < 3:
		return
	for i in 3:
		var a = bodies[i]
		var b = bodies[(i + 1) % 3]
		if a.position.distance_to(b.position) < 2.5 and a.safe <= 0.0 and b.safe <= 0.0:
			var loser = a if a.s < b.s else b
			if loser.shield <= 0.0:
				loser.speed *= 0.4
				loser.safe = 1.0
				if loser == bodies[0]:
					_flow = 0
					_flow_timer = 0.0

func _draw_map() -> void:
	if minimap == null or bodies.is_empty():
		return
	var half := minimap.size / 2.0
	var k := half.x / 155.0
	minimap.draw_circle(half, half.x, Color(0.03, 0.05, 0.1, 0.55))
	for body in bodies:
		var track = body.track
		if track == null:
			continue
		var line := PackedVector2Array()
		for i in 25:
			var p: Vector3 = track.point(body.lane, track.length * i / 24.0, 0.0)
			line.append(half + Vector2(p.x, p.z) * k)
		minimap.draw_polyline(line, Color(track.COLORS[body.lane], 0.55), 2.2)
	for body in bodies:
		var track = body.track
		if track == null:
			continue
		var dot := half + Vector2(body.position.x, body.position.z) * k
		minimap.draw_circle(dot, 8.0 if body.lane == 0 else 5.5, track.COLORS[body.lane])
	minimap.draw_circle(half, 4.5, Color.WHITE)

func _label(font: int, parent: Node = null) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	(parent if parent else root).add_child(l)
	return l

func _menu(show: bool) -> void:
	for key in ["SHOP", "BUY", "SOUND"]:
		if buttons.has(key) and is_instance_valid(buttons[key]):
			buttons[key].visible = show

func _save() -> void:
	var file := ConfigFile.new()
	file.set_value("p", "wallet", wallet)
	file.set_value("p", "owned", owned)
	file.set_value("p", "worn", worn)
	file.set_value("p", "muted", muted)
	file.set_value("p", "best_time", best_time)
	file.save("user://save.cfg")

func _shop(key: String) -> void:
	if key == "SOUND":
		muted = not muted
		AudioServer.set_bus_mute(0, muted)
		if _music_player != null and is_instance_valid(_music_player):
			_music_player.stream_paused = muted
		result.text = "SOUND OFF" if muted else "SOUND ON"
	else:
		if key == "SHOP":
			item = (item + 1) % SHOP.size()
		if item < 0:
			return
		var mine: bool = item in owned
		if key == "BUY" and not mine and wallet >= SHOP[item][1]:
			wallet -= SHOP[item][1]
			owned.append(item)
			mine = true
		if mine:
			worn = item
		bodies[0].wear(item)
		result.text = "%s  %s" % [SHOP[item][0], "OWNED" if mine else str(SHOP[item][1])]
	_save()

func restart() -> void:
	_menu(false)
	bodies[0].wear(worn)
	var track = bodies[0].track
	if track != null and "coins" in track:
		for c in track.coins:
			if c is Dictionary:
				c["taken"] = false
				var n = c.get("node", null)
				if n != null and is_instance_valid(n) and n is CanvasItem:
					n.visible = true
		if track.has_method("reset_coins"):
			track.reset_coins()
	time_left = ROUND
	_race_elapsed = 0.0
	_flow = 0
	_flow_timer = 0.0
	over = false
	started = true
	wait = 3.0
	last_count = 0
	result.text = ""
	if buttons.has("PLAY") and is_instance_valid(buttons["PLAY"]):
		buttons["PLAY"].visible = false
	for b in bodies:
		if b.has_method("reset_state"):
			b.reset_state()
		else:
			b.reset()

func _input(event: InputEvent) -> void:
	if _app_paused:
		return
	if not (event is InputEventScreenTouch and event.pressed):
		return
	for key in buttons:
		var button: ColorRect = buttons[key]
		if not is_instance_valid(button) or not button.visible or not button.get_global_rect().has_point(event.position):
			continue
		if key == "PLAY":
			restart()
		elif key in ["SHOP", "BUY", "SOUND"]:
			_shop(key)
		elif started and not over and wait <= 0.0:
			if key == "JUMP":
				bodies[0].jump()
			elif key == "BOOST":
				bodies[0].dash()
			else:
				bodies[0].move(-1 if key == "LEFT" else 1)
		return

func _process(delta: float) -> void:
	if _app_paused or bodies.is_empty():
		return
	var dt := minf(delta, 0.05)
	if _flow_timer > 0.0:
		_flow_timer = maxf(_flow_timer - dt, 0.0)
		if _flow_timer <= 0.0:
			_flow = 0

	if started and not over:
		if wait > 0.0:
			var count := ceili(wait)
			if count != last_count:
				last_count = count
				result.text = str(count)
				_play_sound("beep")
			wait -= dt
			if wait <= 0.0:
				result.text = ""
				_play_sound("go")
		else:
			time_left -= dt
			_race_elapsed += dt
			for b in bodies:
				b.step(dt)
			var ranking := _ranking()
			for b in bodies:
				if b.sfx == "slow":
					var rivals := ranking.duplicate()
					rivals.erase(b)
					if not rivals.is_empty() and rivals[0].shield <= 0.0:
						rivals[0].slowed = 3.0
					if b != bodies[0]:
						b.sfx = ""
			_clash()
			if bodies[0].got > 0:
				var gained: int = bodies[0].got
				_flow += gained
				_flow_timer = 4.5
				var bonus := int(_flow / 3)
				wallet += gained + bonus
				bodies[0].got = 0
				if _flow >= 3 and bodies[0].boost < 0.35:
					bodies[0].boost = maxf(bodies[0].boost, 0.35)
			if bodies[0].sfx == "hit":
				_flow = 0
				_flow_timer = 0.0
			if bodies[0].sfx != "":
				_play_sound(bodies[0].sfx)
				bodies[0].sfx = ""
			var lead = ranking[0]
			if time_left <= 0.0 or (lead.track != null and lead.s >= lead.track.length):
				_finish()

	if buttons.has("BOOST") and is_instance_valid(buttons["BOOST"]):
		buttons["BOOST"].modulate.a = 0.35 if bodies[0].cooldown > 0.0 else 1.0
	_camera(dt)
	_hud()
	_map_timer += dt
	if _map_timer >= 0.25 and minimap != null and is_instance_valid(minimap):
		_map_timer = 0.0
		minimap.queue_redraw()

func _ranking() -> Array:
	var order := bodies.duplicate()
	order.sort_custom(func(a, b): return a.s > b.s)
	return order

func _hud() -> void:
	var t := ceili(maxf(time_left, 0.0))
	var parts: Array = []
	for b in _ranking():
		var track_len: float = float(b.track.length) if b.track != null else 1.0
		parts.append("%s %d%%" % [NAMES[b.lane], int(100.0 * b.s / maxf(track_len, 0.001))])
	var best_txt := "--:--" if best_time < 0.0 else "%d:%02d" % [int(best_time) / 60, int(best_time) % 60]
	hud.text = "v10   %d:%02d   COINS %d   BEST %s\n%s" % [t / 60, t % 60, wallet, best_txt, "  >  ".join(parts)]
	if flow_label != null and is_instance_valid(flow_label):
		if _flow >= 2 and started and not over:
			flow_label.visible = true
			flow_label.text = "FLOW x%d  (%.1fs)" % [_flow, _flow_timer]
		else:
			flow_label.visible = false

func _finish() -> void:
	over = true
	_menu(true)
	var ranking := _ranking()
	var winner: int = ranking[0].lane
	if winner == 0 and (best_time < 0.0 or _race_elapsed < best_time):
		best_time = _race_elapsed
	_save()
	var best_txt := "%d:%02d" % [int(best_time) / 60, int(best_time) % 60] if best_time >= 0.0 else "--:--"
	result.text = ("YOU WIN!  BEST %s" % best_txt) if winner == 0 else "%s WINS" % NAMES[winner]
	if buttons.has("PLAY") and is_instance_valid(buttons["PLAY"]):
		buttons["PLAY"].visible = true
		buttons["PLAY"].get_child(0).text = "PLAY AGAIN"

func _camera(delta: float) -> void:
	if camera == null or bodies.is_empty():
		return
	var b: Node3D = bodies[0]
	var track = b.track
	if track == null:
		return
	var at: float = minf(b.s, track.length - 1.0)
	var offset: float = b.offset
	var ahead: Vector3 = track.point(0, at + 1.0, offset) - track.point(0, at, offset)
	ahead.y = 0.0
	if ahead.length_squared() > 0.0001:
		ahead = ahead.normalized()
	else:
		ahead = Vector3.FORWARD
	var target_fov := _base_fov
	if b.boost > 0.0:
		target_fov += 11.0
	elif b.spring > 0.0:
		target_fov += 6.0
	elif b.slowed > 0.0 or b.mud > 0.0:
		target_fov -= 5.0
	camera.fov = lerpf(camera.fov, target_fov, minf(delta * 7.0, 1.0))

	camera.position = b.position - ahead * 9.0 + Vector3(0, 5.0, 0)
	camera.look_at(b.position + ahead * 7.0 + Vector3(0, 1.5, 0))
	var shake: float = b.shook
	camera.h_offset = randf_range(-0.2, 0.2) * shake
	camera.v_offset = randf_range(-0.2, 0.2) * shake
