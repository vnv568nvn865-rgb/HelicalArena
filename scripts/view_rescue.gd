extends Node3D

const HX := 14.0
const HZ := 22.0
const LANE := 2.6
const LAP := 4.0 * (HX + HZ)
const Body := preload("res://scripts/body_controller.gd")
const Director := preload("res://scripts/match_director.gd")
const COLORS := [Color(0.95, 0.2, 0.2), Color(0.2, 0.85, 0.3), Color(1.0, 0.85, 0.1)]

var pads: Array = []
var blocks: Array = []

# s = المسافة على خط المنتصف، d = الإزاحة عنه (موجب = للخارج)
static func track_point(s: float, d: float) -> Vector3:
	var w := HX + d
	var l := HZ + d
	var u := fposmod(s + HZ, LAP)
	var c := [Vector3(w, 0, l), Vector3(w, 0, -l), Vector3(-w, 0, -l), Vector3(-w, 0, l)]
	var lengths := [2.0 * HZ, 2.0 * HX, 2.0 * HZ, 2.0 * HX]
	for i in 4:
		if u <= lengths[i]:
			return c[i].lerp(c[(i + 1) % 4], u / lengths[i])
		u -= lengths[i]
	return c[0]

func _ready() -> void:
	for child in get_children():
		child.free()
	_build_world()
	var bodies: Array = []
	for i in 3:
		var b := Body.new()
		b.name = "Body_%d" % i
		add_child(b)
		b.setup(i, COLORS[i], self)
		bodies.append(b)
	var camera := Camera3D.new()
	camera.fov = 70
	add_child(camera)
	camera.make_current()
	var director := Director.new()
	director.name = "MatchDirector"
	add_child(director)
	director.setup(bodies, camera, COLORS)

func box(size: Vector3, pos: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if glow:
		mat.emission_enabled = true
		mat.emission = color
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	add_child(node)
	return node

func _strip(d: float, width: float, height: float, color: Color) -> void:
	var w := HX + d
	var l := HZ + d
	for side in [-1.0, 1.0]:
		box(Vector3(width, height, 2.0 * l + width), Vector3(side * w, height / 2.0, 0), color)
		box(Vector3(2.0 * w + width, height, width), Vector3(0, height / 2.0, side * l), color)

func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.05, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.5
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	add_child(sun)
	_strip(0.0, LANE * 3.0, 0.1, Color(0.13, 0.14, 0.17))
	for i in 3:
		_strip((i - 1) * LANE, 0.12, 0.13, COLORS[i])
	for d in [-LANE * 1.5 - 0.2, LANE * 1.5 + 0.2]:
		_strip(d, 0.35, 0.8, Color(0.4, 0.45, 0.55))
	for k in 7:
		box(Vector3(0.6, 0.05, 1.2), Vector3(HX - LANE * 1.5 + 0.6 + k * 1.1, 0.16, 0), Color.WHITE if k % 2 == 0 else Color.BLACK)
	for side in [-1.0, 1.0]:
		box(Vector3(0.4, 4, 0.4), Vector3(HX + side * (LANE * 1.5 + 0.2), 2, 0), Color.WHITE)
	box(Vector3(LANE * 3.0 + 0.8, 0.5, 0.4), Vector3(HX, 4, 0), Color.WHITE, true)
	# نفس التوزيع لكل مسار (مزاح قليلاً) حتى يبقى السباق عادلاً
	for lane in 3:
		for k in 3:
			var p := {"lane": lane, "s": 20.0 + k * 45.0 + lane * 5.0}
			var q := {"lane": lane, "s": 40.0 + k * 45.0 + lane * 5.0, "side": 0.6 if (k + lane) % 2 == 0 else -0.6}
			pads.append(p)
			blocks.append(q)
			_place(box(Vector3(1.6, 0.06, 2.0), Vector3.ZERO, Color(0.1, 0.8, 1.0), true), p.s, (lane - 1) * LANE, 0.17)
			_place(box(Vector3(1.0, 1.0, 0.6), Vector3.ZERO, Color(1.0, 0.45, 0.1)), q.s, (lane - 1) * LANE + q.side, 0.6)

func _place(node: Node3D, s: float, d: float, y: float) -> void:
	var a := track_point(s, d)
	var b := track_point(s + 0.5, d)
	node.position = a + Vector3(0, y, 0)
	node.rotation.y = atan2(a.x - b.x, a.z - b.z)
