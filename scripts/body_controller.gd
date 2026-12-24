extends Node3D

const BASE := 11.0
const SLOPE_STEP := 1.0

var lane := 0
var track
var s := 0.0
var offset := 0.0
var speed := 0.0
var boost := 0.0
var cooldown := 0.0
var safe := 0.0
var height := 0.0
var rise := 0.0
var slot := 0
var mud := 0.0
var got := 0
var shook := 0.0
var hat: Node3D
var dust: CPUParticles3D
var sfx := ""
var steer := 0.0
var controlled := false
var pivot: Node3D
var limbs: Array = []
var stride := 0.0
var shield := 0.0
var spring := 0.0
var slowed := 0.0
var bubble: MeshInstance3D
var marker: MeshInstance3D

var _cached_slope_s := -999999.0
var _cached_slope := 0.0

func setup(index: int, color: Color, owner_track) -> void:
	lane = index
	track = owner_track
	if pivot != null and is_instance_valid(pivot):
		pivot.queue_free()
	limbs.clear()

	pivot = Node3D.new()
	add_child(pivot)

	var torso := CapsuleMesh.new()
	torso.radius = 0.36
	torso.height = 1.0
	_part(torso, Vector3(0, 1.15, 0), color, pivot)

	var fur_list := [Color(1.0, 0.5, 0.15), Color(0.85, 0.87, 0.95), Color(0.6, 0.4, 0.2)]
	var fur: Color = fur_list[clampi(index, 0, fur_list.size() - 1)]
	var skin := fur

	_part(_round(0.55), Vector3(0, 2.05, 0), fur, pivot)
	_part(_round(0.26), Vector3(0, 1.92, -0.47), Color.WHITE, pivot)
	_part(_round(0.09), Vector3(0, 2.0, -0.72), Color.BLACK, pivot)

	var ear_heights := [0.6, 1.1, 0.4]
	var ear_h: float = ear_heights[clampi(index, 0, ear_heights.size() - 1)]
	for side in [-1.0, 1.0]:
		_part(_round(0.09), Vector3(side * 0.22, 2.2, -0.47), Color.BLACK, pivot)
		var ear := CapsuleMesh.new()
		ear.radius = 0.2 if index == 2 else 0.14
		ear.height = ear_h
		_part(ear, Vector3(side * 0.34, 2.45 + ear.height / 3.0, 0), fur, pivot)

	_part(_round(0.3 if index == 0 else 0.2), Vector3(0, 0.95, 0.5), Color.WHITE, pivot)

	for limb in [[-0.18, 0.75, 0.75, Color(0.15, 0.15, 0.25)], [0.18, 0.75, 0.75, Color(0.15, 0.15, 0.25)], [-0.48, 1.45, 0.65, skin], [0.48, 1.45, 0.65, skin]]:
		var joint := Node3D.new()
		joint.position = Vector3(limb[0], limb[1], 0)
		pivot.add_child(joint)
		var mesh := CapsuleMesh.new()
		mesh.radius = 0.13
		mesh.height = limb[2]
		_part(mesh, Vector3(0, -limb[2] / 2.0, 0), limb[3], joint)
		limbs.append(joint)

	marker = _part(_round(0.14), Vector3(0, 3.7, 0), Color.WHITE, pivot)
	bubble = _part(_round(1.4), Vector3(0, 1.2, 0), Color(0.4, 0.8, 1.0, 0.3), pivot)
	var bubble_mesh := bubble.mesh as SphereMesh
	if bubble_mesh != null and bubble_mesh.material is StandardMaterial3D:
		var glass := (bubble_mesh.material as StandardMaterial3D).duplicate() as StandardMaterial3D
		glass.albedo_color = Color(0.4, 0.8, 1.0, 0.3)
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bubble_mesh.material = glass

	reset()

func _round(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	return mesh

func _part(mesh: PrimitiveMesh, pos: Vector3, color: Color, parent: Node3D) -> MeshInstance3D:
	if track != null and track.has_method("material"):
		mesh.material = track.material(color)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child
