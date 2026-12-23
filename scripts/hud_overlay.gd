extends CanvasLayer

@export var director_path: NodePath = NodePath("../MatchDirector")
@export var curses_path: NodePath = NodePath("../AsymmetricCurses")
@export var vote_path: NodePath = NodePath("../Vote30mSystem")

var director: Node = null
var curses_node: Node = null
var vote_node: Node = null
var status_label: Label

func _ready() -> void:
	if has_node(director_path):
		director = get_node(director_path)
	if has_node(curses_path):
		curses_node = get_node(curses_path)
	if has_node(vote_path):
		vote_node = get_node(vote_path)

	status_label = Label.new()
	status_label.position = Vector2(24, 20)
	status_label.add_theme_font_size_override("font_size", 22)
	add_child(status_label)

func _process(_delta: float) -> void:
	if director == null or status_label == null:
		return

	var remaining: float = maxf(director.match_duration_sec - director.elapsed_sec, 0.0)
	var mins := int(remaining) / 60
	var secs := int(remaining) % 60
	var idx: int = director.active_body_index

	var curse_text := "NONE"
	var debt_text := "0.0"
	var speed_text := "0.0"

	if idx >= 0 and idx < director.bodies.size():
		var body = director.bodies[idx]
		if "current_curse" in body:
			curse_text = str(body.current_curse)
		if "debt_weight" in body:
			debt_text = "%.2f" % float(body.debt_weight)
		if "momentum" in body:
			speed_text = "%.1f" % float(body.momentum)

	var vote_text := ""
	if vote_node != null and vote_node.is_voting:
		vote_text = " | VOTE 30M: %.1fs" % float(vote_node.time_left)

	status_label.text = "TIME %02d:%02d | BODY_%d | CURSE: %s | SPD: %s | DEBT: %s%s" % [
		mins, secs, idx, curse_text, speed_text, debt_text, vote_text
	]
