@tool
extends Node3D
const Art = preload("art.gd")
@export_enum("palace_maid", "headless_guard", "crown_shadow", "lightless_king") var enemy_id := "palace_maid"
var body: Node3D
var right_arm: Node3D
var left_arm: Node3D
var crown: Node3D
var lantern: Node3D
var flame: MeshInstance3D
var blade: Node3D
var chair: Node3D
var _clock := 0.0
var _gold := Art.material(Color("927847"), true)
var _ivory := Art.material(Color("c8c0a3"))
var _black := Art.material(Color("242b2a"))
var _silver := Art.material(Color("a0aaa4"), true)
var _ruby := Art.material(Color("b42e40"), true, true)
var _fire := Art.material(Color("ffd585"), false, true)
var _cloth := Art.material(Color("234d48"))
var _red := Art.material(Color("732e3d"))
var _skin := Art.material(Color("9e9885"))

func _ready() -> void: build(enemy_id)

func _pivot(parent: Node3D, at: Vector3, label: String) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = label
	parent.add_child(pivot)
	pivot.position = at
	return pivot

func build(id: String) -> void:
	if is_instance_valid(body): return
	enemy_id = id
	body = _pivot(self, Vector3.ZERO, "Body")
	match id:
		"palace_maid": _maid()
		"headless_guard": _guard()
		"crown_shadow": _shadow()
		"lightless_king": _king()

func _face(parent: Node3D, at: Vector3, old := false) -> void:
	Art.ellipsoid(parent, at, Vector3(0.48, 0.61, 0.43), _skin if old else _ivory)
	Art.ellipsoid(parent, at + Vector3(0, -0.02, -0.23), Vector3(0.11, 0.21, 0.13), _skin if old else _gold)
	for side in [-1, 1]:
		Art.ellipsoid(parent, at + Vector3(side * 0.125, 0.07, -0.19), Vector3(0.12, 0.055, 0.07), _black)
		Art.rod(parent, at + Vector3(side * 0.06, 0.14, -0.19), at + Vector3(side * 0.21, 0.11, -0.14), 0.028, _silver if old else _gold)
		Art.ellipsoid(parent, at + Vector3(side * 0.2, -0.07, -0.13), Vector3(0.09, 0.14, 0.06), _skin if old else _gold)
		for i in 3:
			Art.rod(parent, at + Vector3(side * 0.09, -0.12 - i * 0.035, -0.2), at + Vector3(side * 0.19, -0.1 - i * 0.04, -0.14), 0.008, _black if old else _gold)
	Art.rod(parent, at + Vector3(-0.09, -0.16, -0.21), at + Vector3(0.09, -0.17, -0.21), 0.014, _black)
	if old:
		for i in 9:
			var x := (i - 4) * 0.038
			Art.rod(parent, at + Vector3(x, -0.16, -0.17), at + Vector3(x * 0.75, -0.35 - 0.08 * (1.0 - absf(x) * 5), -0.2), 0.03, _silver, 0.3)
		Art.ellipsoid(parent, at + Vector3(0, 0.24, 0.025), Vector3(0.49, 0.13, 0.4), _silver)

func _maid() -> void:
	Art.cloth(body, Vector3(0, 1.65, 0), 0.26, 0.62, 1.55, _cloth)
	Art.cloth(body, Vector3(0, 1.58, 0), 0.28, 0.66, 1.43, _red, true)
	for side in [-1, 1]:
		Art.rod(body, Vector3(side * 0.2, 1.68, -0.12), Vector3(side * 0.12, 1.03, -0.36), 0.035, _gold)
		Art.rod(body, Vector3(side * 0.12, 1.03, -0.36), Vector3(side * 0.44, 0.22, -0.41), 0.025, _gold)
	Art.ring(body, Vector3(0, 1.05, 0), 0.41, 0.045, _gold)
	_face(body, Vector3(0, 1.93, -0.03))
	Art.cloth(body, Vector3(0, 2.14, 0.06), 0.22, 0.37, 0.5, _gold, true)
	Art.ring(body, Vector3(0, 2.19, 0), 0.25, 0.055, _red)
	for i in 5:
		var a := i * TAU / 5
		Art.rod(body, Vector3(sin(a) * 0.21, 2.18, cos(a) * 0.21), Vector3(sin(a) * 0.31, 2.53 - (i % 2) * 0.12, cos(a) * 0.28), 0.12, _red, 0)
	right_arm = _pivot(body, Vector3(-0.34, 1.58, 0), "LanternArm")
	left_arm = _pivot(body, Vector3(0.34, 1.58, 0), "SleeveArm")
	for arm in [right_arm, left_arm]:
		Art.cloth(arm, Vector3.ZERO, 0.15, 0.23, 0.64, _cloth)
		Art.ellipsoid(arm, Vector3(0, -0.63, -0.04), Vector3(0.16, 0.22, 0.16), _ivory)
	Art.rod(right_arm, Vector3(0, -0.63, -0.04), Vector3(-0.25, -0.68, -0.22), 0.025, _gold)
	lantern = _pivot(right_arm, Vector3(-0.25, -0.54, -0.22), "PalaceLantern")
	Art.ring(lantern, Vector3(0, -0.14, 0), 0.16, 0.025, _gold).rotation.x = PI * 0.5
	Art.box(lantern, Vector3(0, -0.63, 0), Vector3(0.42, 0.08, 0.42), _gold)
	Art.box(lantern, Vector3(0, -0.28, 0), Vector3(0.46, 0.08, 0.46), _gold)
	for x in [-0.17, 0.17]:
		for z in [-0.17, 0.17]:
			Art.rod(lantern, Vector3(x, -0.62, z), Vector3(x, -0.3, z), 0.018, _gold)
	Art.ellipsoid(lantern, Vector3(0, -0.46, 0), Vector3(0.32, 0.33, 0.32), Art.material(Color(0.8, 0.65, 0.37, 0.3)))
	flame = Art.ellipsoid(lantern, Vector3(0, -0.45, 0), Vector3(0.10, 0.24, 0.1), _fire)
	Art.rod(lantern, Vector3(0, -0.66, 0), Vector3(0, -0.89, 0), 0.018, _red)

func _guard() -> void:
	Art.cloth(body, Vector3(0, 1.17, 0), 0.33, 0.52, 0.95, _black)
	Art.box(body, Vector3(0, 1.36, 0), Vector3(0.72, 0.68, 0.47), _silver)
	# The open neck is intentional: no head, helmet or substitute face.
	Art.ring(body, Vector3(0, 1.77, 0), 0.22, 0.065, _gold)
	Art.ellipsoid(body, Vector3(0, 1.74, 0), Vector3(0.36, 0.05, 0.36), _black)
	for i in 5:
		Art.box(body, Vector3(0, 1.11 + i * 0.115, -0.255), Vector3(0.68, 0.065, 0.055), _gold if i % 2 else _black)
	for side in [-1, 1]:
		Art.rod(body, Vector3(side * 0.22, 0.78, 0), Vector3(side * 0.25, 0.17, -0.02), 0.12, _silver)
		Art.box(body, Vector3(side * 0.25, 0.12, -0.09), Vector3(0.25, 0.2, 0.43), _black)
		Art.ellipsoid(body, Vector3(side * 0.48, 1.64, 0), Vector3(0.42, 0.25, 0.57), _gold)
	right_arm = _pivot(body, Vector3(-0.47, 1.54, 0), "SwordArm")
	left_arm = _pivot(body, Vector3(0.47, 1.54, 0), "OffArm")
	for arm in [right_arm, left_arm]:
		Art.rod(arm, Vector3.ZERO, Vector3(0, -0.64, -0.1), 0.12, _black)
		Art.rod(arm, Vector3(0, -0.35, -0.05), Vector3(0, -0.63, -0.1), 0.14, _silver)
		Art.ellipsoid(arm, Vector3(0, -0.65, -0.1), Vector3.ONE * 0.21, _ivory)
	blade = _pivot(right_arm, Vector3(0, -0.66, -0.1), "Sabre")
	Art.rod(blade, Vector3(0, 0, 0.13), Vector3(0, 0, -0.22), 0.045, _black)
	Art.box(blade, Vector3(0, 0, -0.17), Vector3(0.4, 0.07, 0.06), _gold)
	for i in 9:
		var t := float(i) / 9
		Art.rod(blade, Vector3(t * t * 0.16, 0, -0.2 - t * 1.65), Vector3(pow(t + 1.0 / 9, 2) * 0.16, 0, -0.2 - (t + 1.0 / 9) * 1.65), 0.07 * (1.0 - t * 0.75), _silver, 0.8)
	Art.cloth(body, Vector3(0, 1.66, 0.22), 0.44, 0.64, 1.43, _red, true).rotation.y = PI

func _shadow() -> void:
	# Low crawling silhouette, not a second humanoid wearing a crown.
	Art.ellipsoid(body, Vector3(0, 0.22, 0), Vector3(1.35, 0.34, 1.6), _black)
	crown = Art.crown(body, Vector3(0, 0.44, -0.12), 1.15, _silver, _ruby)
	for i in 8:
		var a := i * TAU / 8.0
		var start := Vector3(sin(a) * 0.36, 0.24, cos(a) * 0.42)
		var knee := Vector3(sin(a) * 0.77, 0.17, cos(a) * 0.85)
		var tip := Vector3(sin(a + 0.25) * 1.02, 0.045, cos(a + 0.25) * 1.16)
		Art.rod(body, start, knee, 0.09, _black)
		Art.rod(body, knee, tip, 0.065, _black, 0.0)
		Art.rod(body, tip, tip + Vector3(0, 0, -0.16), 0.025, _silver, 0.0)

func _king() -> void:
	chair = _pivot(self, Vector3.ZERO, "SunkenThrone")
	Art.box(chair, Vector3(0, 0.42, 0.25), Vector3(1.62, 0.3, 1.2), _black)
	Art.box(chair, Vector3(0, 1.53, 0.76), Vector3(1.5, 2.4, 0.22), _gold)
	Art.box(chair, Vector3(0, 1.53, 0.61), Vector3(1.23, 2.09, 0.14), _red)
	for side in [-1, 1]:
		Art.box(chair, Vector3(side * 0.83, 0.85, 0.2), Vector3(0.2, 0.78, 1.34), _gold)
		Art.rod(chair, Vector3(side * 0.65, 2.6, 0.76), Vector3(side * 0.85, 3.08, 0.76), 0.12, _gold, 0)
		Art.ellipsoid(chair, Vector3(side * 0.83, 1.3, -0.42), Vector3.ONE * 0.29, _ivory)
	Art.cloth(body, Vector3(0, 1.75, 0.1), 0.38, 0.83, 1.63, _black)
	Art.cloth(body, Vector3(0, 1.9, 0.18), 0.51, 0.97, 1.72, Art.material(Color("4a5650")), true).rotation.y = PI
	for side in [-1, 1]:
		Art.rod(body, Vector3(side * 0.37, 1.92, -0.1), Vector3(side * 0.21, 1.18, -0.44), 0.055, _gold)
		Art.rod(body, Vector3(side * 0.21, 1.18, -0.44), Vector3(side * 0.65, 0.16, -0.48), 0.035, _gold)
		Art.ellipsoid(body, Vector3(side * 0.37, 1.88, 0.05), Vector3(0.52, 0.17, 0.54), _gold)
	_face(body, Vector3(0, 2.18, -0.1), true)
	crown = Art.crown(body, Vector3(0, 2.45, -0.06), 0.64, _gold, _ruby)
	right_arm = _pivot(body, Vector3(-0.51, 1.84, 0.04), "SceptreArm")
	left_arm = _pivot(body, Vector3(0.51, 1.84, 0.04), "DecreeArm")
	for arm in [right_arm, left_arm]:
		Art.cloth(arm, Vector3.ZERO, 0.17, 0.25, 0.63, _black)
		Art.ellipsoid(arm, Vector3(0, -0.65, -0.1), Vector3(0.19, 0.24, 0.17), _skin)
	blade = _pivot(right_arm, Vector3(0, -0.64, -0.12), "Sceptre")
	Art.rod(blade, Vector3(0, -0.54, 0), Vector3(0, 1.0, 0), 0.047, _gold)
	Art.crown(blade, Vector3(0, 1.02, 0), 0.3, _gold, _ruby)
	for i in 4:
		Art.rod(body, Vector3(0, 2.46, 0.02), Vector3(sin(i * 1.7) * 0.55, 1.55, 0.45), 0.018, _black)

func set_crown_broken(broken: bool) -> void:
	if crown != null:
		crown.rotation.z = 0.23 if broken else 0
		if broken: Art.rod(crown, Vector3(0, 0, -0.57), Vector3(0.12, 0.7, -0.57), 0.024, _fire)

func pose(phase: int, progress: float, moving: float, delta: float, move := "") -> void:
	_clock += delta
	if body == null: return
	body.rotation = Vector3.ZERO
	body.position.y = sin(_clock * 2.1) * 0.025
	if right_arm != null:
		right_arm.rotation = Vector3.ZERO
		left_arm.rotation = Vector3.ZERO
	var prep := progress if phase == 1 else (1.0 - progress if phase == 3 else 0.0)
	if enemy_id == "crown_shadow":
		body.position.y += sin(_clock * 7) * minf(moving, 1.0) * 0.035
		body.scale = Vector3(1.0 + prep * 0.22, 1.0 - prep * 0.3, 1.0 + prep * 0.1)
		crown.rotation.z = sin(_clock * 1.7) * 0.08
		if phase == 2: body.rotation.x = -sin(progress * PI) * 0.2
		return
	if phase == 0:
		body.rotation.z = sin(_clock * 5) * minf(moving, 1.0) * 0.025
		right_arm.rotation.x = sin(_clock * 5) * minf(moving, 1.0) * 0.12
		left_arm.rotation.x = -right_arm.rotation.x
	body.rotation.x = prep * 0.12
	match enemy_id:
		"palace_maid":
			right_arm.rotation.x = prep * 1.25
			left_arm.rotation.x = prep * 0.65
			flame.scale = Vector3(0.1, 0.24 + prep * 0.24, 0.1)
			flame.visible = phase != 0
			if phase == 2:
				right_arm.rotation.x = 1.25 - progress * 0.5
				body.rotation.x = -sin(progress * PI) * 0.18
		"headless_guard":
			right_arm.rotation.x = 0.35 + prep * 0.95
			right_arm.rotation.y = -prep * 1.3
			if phase == 2:
				if move == "sabre":
					var t := progress*1.04
					var swing := -cos(PI*clampf(t/.24,0.,1.)) if t<.74 else cos(PI*clampf((t-.74)/.24,0.,1.))
					right_arm.rotation.y = swing * 1.3
					right_arm.rotation.x = 0.1
				else:
					right_arm.rotation.x = 0.0
					body.rotation.x = -sin(progress * PI) * 0.28
		"lightless_king":
			left_arm.rotation.x = prep * 1.55
			right_arm.rotation.x = prep * (1.4 if move == "sceptre" else 0.5)
			if phase == 2:
				left_arm.rotation.x = 1.55 - progress * 0.55
				if move == "sceptre": right_arm.rotation.x = 1.4 - progress * 1.6
			if crown.get_parent() == body: crown.visible = not (phase == 2 and move == "eclipse")

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): pose(0, 0, 0, delta)
