extends Node

signal vote_started(duration_sec: float)
signal vote_resolved(passed: bool, yes_votes: int, total_voters: int)

@export var regress_distance: float = 30.0
@export var vote_duration_sec: float = 12.0
@export var quorum_ratio: float = 0.6

var is_voting: bool = false
var time_left: float = 0.0
var ballots: Dictionary = {}

func start_vote() -> void:
	if is_voting:
		return
	ballots.clear()
	time_left = vote_duration_sec
	is_voting = true
	vote_started.emit(vote_duration_sec)

func cast_vote(player_id: String, vote_yes: bool) -> void:
	if not is_voting:
		return
	ballots[player_id] = vote_yes

func _process(delta: float) -> void:
	if not is_voting:
		return

	time_left -= delta
	if time_left <= 0.0:
		_resolve_vote()

func _resolve_vote() -> void:
	is_voting = false
	var total := ballots.size()
	var yes_count := 0

	for voter_id in ballots.keys():
		if ballots[voter_id]:
			yes_count += 1

	var passed := false
	if total > 0:
		passed = (float(yes_count) / float(total)) >= quorum_ratio

	vote_resolved.emit(passed, yes_count, total)

func apply_regress_to_bodies(bodies: Array) -> void:
	for body in bodies:
		if body is CharacterBody3D:
			var char_body := body as CharacterBody3D
			var back: Vector3 = char_body.global_transform.basis.z.normalized()
			char_body.global_position += back * regress_distance
			char_body.velocity *= 0.5
			if "debt_weight" in char_body:
				char_body.debt_weight += 1.0
