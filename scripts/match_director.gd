extends Node

@export var swap_interval_seconds: float = 15.0 # للاختبار السريع (ارفعها إلى 43.0 لاحقاً)
@export var body_count: int = 3

var active_body_index: int = 0
var time_until_swap: float = 15.0
var total_swaps: int = 0
var _hud_label: Label = null

func _ready() -> void:
	time_until_swap = swap_interval_seconds
	call_deferred("_create_simple_swap_hud")

func _process(delta: float) -> void:
	time_until_swap -= delta
	if time_until_swap <= 0.0:
		_perform_swap()
		time_until_swap = swap_interval_seconds

	_update_hud()

func _perform_swap() -> void:
	active_body_index = (active_body_index + 1) % body_count
	total_swaps += 1

func delay_swap(seconds: float = 5.0) -> void:
	time_until_swap += seconds

func rush_swap(seconds: float = 5.0) -> void:
	time_until_swap = max(1.0, time_until_swap - seconds)

func _create_simple_swap_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "SwapCoreHud"
	layer.layer = 10

	var label := Label.new()
	label.position = Vector2(24, 24)
	label.add_theme_font_size_override("font_size", 32)
	label.add_theme_color_override("font_color", Color.WHITE)
	layer.add_child(label)

	var root := get_parent()
	if root != null:
		root.add_child(layer)
	_hud_label = label

func _update_hud() -> void:
	if _hud_label == null:
		return
	var secs := int(ceil(max(0.0, time_until_swap)))
	var body_names := ["Body_0 (Red)", "Body_1 (Green)", "Body_2 (Yellow)"]
	var current_name := body_names[active_body_index] if active_body_index < body_names.size() else "Body"

	var warn := ""
	if secs <= 3:
		warn = "  [SWAP SOON!]"
		_hud_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
	else:
		_hud_label.add_theme_color_override("font_color", Color.WHITE)

	_hud_label.text = "Active: %s\nNext Swap: %ds%s\nSwaps: %d" % [current_name, secs, warn, total_swaps]
