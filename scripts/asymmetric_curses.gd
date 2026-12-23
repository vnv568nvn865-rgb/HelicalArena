extends Node

signal curses_rolled(assignments: Dictionary)

const CURSE_POOL: Array[String] = [
	"INVERT_STEER",
	"HEAVY_DEBT",
	"SLIPPERY_DECK",
	"CENTER_MAGNET"
]

var active_assignments: Dictionary = {}

func roll_curses_for_bodies(bodies: Array) -> void:
	active_assignments.clear()
	if bodies.is_empty():
		return

	var pool := CURSE_POOL.duplicate()
	pool.shuffle()

	for i in range(bodies.size()):
		var body = bodies[i]
		var curse: String = pool[i % pool.size()]
		active_assignments[body.name] = curse

		if "current_curse" in body:
			body.current_curse = curse

		match curse:
			"HEAVY_DEBT":
				if "debt_weight" in body:
					body.debt_weight += 1.25
			"SLIPPERY_DECK":
				if "steer_speed" in body:
					body.steer_speed *= 1.35
			"CENTER_MAGNET":
				if "momentum" in body:
					body.momentum += 1.5

	curses_rolled.emit(active_assignments)

func clear_curses(bodies: Array) -> void:
	for body in bodies:
		if "current_curse" in body:
			body.current_curse = "NONE"
	active_assignments.clear()
