extends RefCounted
## Fractured masonry and street props built around the original city plots.

const MESHES := preload("res://scenes/cinematics/royal_kingdom_meshes.gd")
const STATUE := preload("res://assets/dungeon/almsyone/SM_Statue_Knight.glb")
const RUBBLE := preload("res://assets/dungeon/almsyone/SM_Rubble.glb")
const BARREL := preload("res://assets/dungeon/almsyone/SM_Barrel_Broken.glb")
const CRATE := preload("res://assets/dungeon/almsyone/SM_Crate_Small.glb")

var _stone := MESHES.new()
var _rng := RandomNumberGenerator.new()
var _rubble_skin: ShaderMaterial
var _oak_skin: ShaderMaterial
var _bronze_skin: ShaderMaterial


func _init() -> void:
	_rng.seed = 11911
	_stone.weathered(&"ashlar", Color("4a4943"), 0.46, 0.83)
	_stone.weathered(&"foundation", Color("383731"), 0.59, 0.98)
	_stone.weathered(&"edge", Color("615a4c"), 0.0, 0.61)
	_stone.weathered(&"paving", Color("4e4a42"), 0.0, 0.91)
	_stone.weathered(&"slate", Color("333c43"), 0.0, 0.55)
	_stone.stone(&"boards", Color("575044"), 0.98)
	_stone.stone(&"oak", Color("3e3933"), 0.83)
	_stone.stone(&"rust", Color("694a38"))
	_stone.solid(&"iron", Color("47484a"), 0.33)
	_stone.weathered(&"brass", Color("80633b"), 0.0, 0.77, 0.64)
	_stone.solid(&"fissure", Color("211e1c"))
	_stone.solid(&"vines", Color("323924"))
	_stone.vegetation(&"ivy", Color("4d572f"))
	_stone.vegetation(&"ivy_shadow", Color("343e24"))
	_stone.vegetation(&"weeds", Color("61613a"))
	_stone.solid(&"coals", Color("e3622f"), 0.0, 1.54)
	_rubble_skin = MESHES.weathered_surface(Color("59544b"), 0.0, 0.79)
	_oak_skin = MESHES.weathered_surface(Color("524436"), 0.0, 0.55)
	_bronze_skin = MESHES.weathered_surface(Color("72613f"), 0.0, 0.71, 0.53)


func broken_house(at: Vector3, width: float, depth: float, height: float, variant: int) -> void:
	var back := at - Vector3.BACK * (depth * 0.43)
	var left := at - Vector3.RIGHT * (width * 0.43)
	var lower := height * (0.38 if variant % 3 == 0 else 0.59)
	_stone.box(left + Vector3.UP * lower * 0.44, Vector3(0.44, lower, depth * 0.89), &"ashlar")
	_stone.box(back + Vector3.UP * height * 0.37, Vector3(width * 0.87, height * 0.86, 0.43), &"ashlar")
	_stone.wedge(back + Vector3.UP * height * 0.83 + Vector3.RIGHT * width * 0.14,
		Vector3(width * 0.65, 0.70, 0.46), &"ashlar", Vector3(0, 0, 0.12))
	for index in 4:
		var x := width * (-0.38 + index * 0.22)
		var h := lower * (0.35 + (1.0 + sin(index * 2.9 + variant)) * 0.28)
		_stone.box(at + Vector3(x, h * 0.45, depth * 0.43), Vector3(width * 0.23, h, 0.40), &"foundation")
		_stone.wedge(at + Vector3(x, h * 0.92, depth * 0.43),
			Vector3(width * 0.22, 0.38, 0.41), &"ashlar", Vector3(0, 0, sin(float(index)) * 0.28))
	if variant % 4 != 0:
		_stone.rod(back + Vector3(0.17, height * 0.80, 0),
			at + Vector3(width * 0.4, 0.31, depth * 0.48), 0.12, &"oak", 4)
		_stone.box(at + Vector3(0.30, 0.55, -0.18), Vector3(width * 0.86, 0.14, depth * 0.62),
			&"slate", Vector3(0.26, 0.35, -0.27))
	scatter(at + Vector3(0.15, 0, 0.60), minf(width, 2.7) * 0.55, 7, 0.38)


func fissure(at: Vector3, length: float, direction: float) -> void:
	var point := at
	for index in 6:
		var shift := (0.054 + sin(index * 2.66) * 0.088) * direction
		var next := point + Vector3(shift, -length / 6.0, 0)
		var thickness := lerpf(0.034, 0.012, float(index) / 5.0)
		_stone.rod(point, next, thickness, &"fissure", 4)
		if index in [1, 3]:
			_stone.rod(next, next + Vector3(direction * 0.17, -0.21, 0), thickness * 0.57, &"fissure", 4)
		point = next


func ivy(at: Vector3, reach: float, phase: int) -> void:
	for stem in 3:
		var point := at + Vector3((stem - 1) * 0.11, 0, stem * 0.015)
		for index in 9:
			var angle := phase * 1.19 + index * 0.76 + stem * 1.23
			var next := point + Vector3(sin(angle) * 0.084 + (stem - 1) * 0.032, reach / 9.0, 0)
			_stone.rod(point, next, 0.021 - index * 0.0012, &"vines", 4)
			for side: float in [-1, 1]:
				var start := next + Vector3.BACK * 0.017
				var leaf_tip := start + Vector3(side * (0.15 + sin(angle + side) * 0.044), 0.035 + sin(angle * 2) * 0.069, 0.02)
				_stone.blade(start, leaf_tip, Vector3.BACK, 0.058,
					&"ivy" if (phase + index + stem) % 3 == 1 else &"ivy_shadow")
			point = next


func weed_tuft(at: Vector3, height: float) -> void:
	for index in 5:
		var angle := _rng.randf_range(-PI, PI)
		var direction := Vector3(cos(angle), 0, sin(angle))
		var foot := at + direction * _rng.randf_range(0.036, 0.18)
		var tip := foot + Vector3.UP * height * _rng.randf_range(0.44, 1.02) + direction * height * 0.51
		_stone.blade(foot, tip, direction, height * 0.13, &"weeds" if index % 3 == 0 else &"ivy")


func retaining_base(at: Vector3, width: float, depth: float, height: float) -> void:
	_stone.box(at + Vector3.UP * (0.04 - height * 0.5), Vector3(width + 0.08, height + 0.08, depth + 0.08),
		&"foundation")


func scatter(at: Vector3, radius: float, count: int, block: float) -> void:
	for index in count:
		var offset := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)) * radius
		var size := block * _rng.randf_range(0.35, 1.35)
		offset.y = size * _rng.randf_range(0.04, 0.31)
		var pose := Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(-PI, PI), _rng.randf_range(-0.7, 0.7))
		var stone_size := Vector3(size * 1.44, size * 0.65, size * 1.02)
		if index % 3 == 0:
			_stone.wedge(at + offset, stone_size, &"edge", pose)
		else:
			_stone.box(at + offset, stone_size, &"foundation" if index % 2 == 0 else &"ashlar", pose)


func chapel(parent: Node3D, foot: Vector3) -> void:
	_stone.box(foot + Vector3(0, -0.62, -2.4), Vector3(9.6, 1.82, 11.0), &"foundation")
	for step in 3:
		_stone.box(foot + Vector3(0, 0.14 + step * 0.19, 3.48 - step * 0.46), Vector3(6.45, 0.31, 0.89), &"edge")
	for side: float in [-1, 1]:
		var wing := foot + Vector3(side * 3.59, 0.48, 0.7)
		var tower_height := 8.8 if side == -1 else 6.2
		_stone.box(wing + Vector3.UP * tower_height * 0.43, Vector3(2.38, tower_height * 0.86, 2.47), &"ashlar")
		for course: float in [1.0, 3.22, 5.25]:
			_stone.box(wing + Vector3.UP * course, Vector3(2.54, 0.17, 2.61), &"edge")
		_stone.arch(wing + Vector3(0, tower_height * 0.52, 1.32), 0.42, 1.02, 0.57, 0.16, 0.35, &"edge", true)
		_stone.rod(wing + Vector3(0, tower_height * 0.52, 1.52),
			wing + Vector3(0, tower_height * 0.52 + 1.54, 1.52), 0.033, &"brass")
		if side == -1:
			_stone.cone(wing + Vector3.UP * tower_height * 0.85, 1.67, 0.035, 4.54, &"slate", 4)
			_stone.rod(wing + Vector3.UP * 11.99, wing + Vector3.UP * 12.95, 0.042, &"brass")
		else:
			scatter(wing + Vector3.UP * tower_height * 0.86, 0.94, 7, 0.64)
			fissure(wing + Vector3(0.63, 4.46, 1.249), 1.82, -1.0)
		_stone.box(foot + Vector3(side * 3.12, 3.25, -4.36), Vector3(0.65, 6.48, 8.6), &"ashlar")
		for index in 3:
			var buttress := foot + Vector3(side * 3.65, 1.0, -1.9 - index * 2.20)
			_stone.box(buttress + Vector3.UP * 1.32, Vector3(0.75, 3.15, 0.80), &"foundation")
			_stone.rod(buttress + Vector3(side * 0.4, 1.03, 0),
				buttress + Vector3(-side * 0.53, 4.09, 0), 0.16, &"edge", 4)
	_stone.arch(foot + Vector3(0, 0.62, 2.36), 1.50, 2.35, 1.85, 0.48, 1.32, &"edge", true)
	_stone.arch(foot + Vector3(0, 0.61, 2.91), 1.79, 2.35, 2.06, 0.20, 0.30, &"ashlar", true)
	_stone.box(foot + Vector3(0, 5.21, 1.48), Vector3(4.95, 0.68, 1.06), &"ashlar")
	_stone.gable(foot + Vector3(0, 5.46, -0.26), Vector3(6.93, 2.22, 3.63), &"ashlar", &"slate", &"iron")
	for index in 4:
		var z := -2.35 - index * 1.17
		_stone.rod(foot + Vector3(-3.11, 6.31, z), foot + Vector3(0.19, 8.44, z + 0.07), 0.14, &"oak", 4)
	ivy(foot + Vector3(-3.42, 0.72, 1.99), 3.3, 1)
	ivy(foot + Vector3(3.54, 0.79, 1.98), 2.02, 4)
	_stone.mount(parent)


func paving(at: Vector3, size: Vector2, damaged: bool) -> void:
	var angle := _rng.randf_range(-0.045, 0.045)
	if damaged:
		_stone.wedge(at + Vector3(-size.x * 0.22, -0.05, 0.04),
			Vector3(size.x * 0.48, 0.19, size.y * 0.92), &"paving", Vector3(0, angle, -0.08))
		_stone.box(at + Vector3(size.x * 0.26, -0.063, -0.03), Vector3(size.x * 0.39, 0.16, size.y * 0.90),
			&"ashlar", Vector3(0.05, angle, 0.1))
	else:
		_stone.box(at, Vector3(size.x * 0.93, 0.17, size.y * 0.91), &"paving", Vector3(0, angle, 0))


func fallen_monument(parent: Node3D, at: Vector3) -> void:
	_stone.box(at + Vector3(-0.77, 0.06, 0), Vector3(2.9, 0.57, 2.75), &"foundation")
	_stone.box(at + Vector3(-0.93, 0.37, 0.09), Vector3(2.36, 0.29, 2.22), &"edge",
		Vector3(0.04, -0.07, 0.10))
	var statue_skin := MESHES.weathered_surface(Color("666154"), 0.0, 0.66)
	statue_skin.set_shader_parameter("chipped_crown", 1.0)
	_prop(parent, STATUE, "FallenKnight", at + Vector3(-1.0, 0.72, 0.17), 1.45,
		Vector3(-0.29, -0.37, -1.48), [statue_skin])
	scatter(at + Vector3(0.51, 0, 0.12), 1.7, 13, 0.48)
	_stone.wedge(at + Vector3(0.84, 0.21, 1.04), Vector3(0.38, 0.32, 0.51), &"edge", Vector3(0.43, -0.54, -0.42))
	_stone.box(at + Vector3(-1.67, 0.67, 0.99), Vector3(0.74, 0.38, 0.48), &"brass", Vector3(-0.42, 0.49, -0.32))
	_stone.mount(parent)


func stall(parent: Node3D, at: Vector3, yaw: float, fallen: bool) -> void:
	var frame := Node3D.new()
	frame.name = "EmptyMarketStall"
	parent.add_child(frame)
	frame.position = at
	frame.rotation.y = yaw
	for x: float in [-1.04, 1.04]:
		for z: float in [-0.69, 0.69]:
			var peg := Vector3(x, 0.0, z)
			var top := peg + Vector3(0.065 * signf(x), 2.31 - z * 0.27, 0.045)
			if fallen and x > 0 and z > 0:
				top = peg + Vector3(0.77, 0.46, 0.65)
			_stone.rod(peg, top, 0.075, &"oak", 4)
	for index in 5:
		_stone.box(Vector3(-0.83 + index * 0.415, 0.79, 0.20), Vector3(0.38, 0.10, 1.11),
			&"boards", Vector3(0.015, index * 0.035, (0.42 if index == 3 and fallen else 0)))
	for index in 4:
		var x := -0.99 + index * 0.50
		_stone.rod(Vector3(x, 2.55, -0.79), Vector3(x + 0.14, 2.12, 0.81), 0.044, &"oak", 4)
		_stone.box(Vector3(x, 2.43, -0.46), Vector3(0.43, 0.065, 0.93 - index * 0.13),
			&"boards", Vector3(-0.19 - index * 0.032, 0, 0.018 * index))
	_stone.rod(Vector3(-1.21, 2.53, -0.70), Vector3(1.24, 2.49, -0.70), 0.063, &"oak", 4)
	_stone.mount(frame)


func carriage(parent: Node3D, at: Vector3) -> void:
	var body := Node3D.new()
	body.name = "AbandonedCarriage"
	parent.add_child(body)
	body.position = at
	body.rotation = Vector3(-0.09, -0.82, -0.14)
	for index in 6:
		var x := -0.72 + index * 0.29
		_stone.box(Vector3(x, 0.68, -0.02), Vector3(0.27, 0.14, 2.66), &"boards",
			Vector3(0.02 * index, 0.017 * index, 0))
	for side: float in [-1, 1]:
		for tier in 3:
			if side < 0 and tier == 2:
				continue
			_stone.box(Vector3(side * 0.85, 0.78 + tier * 0.205, -0.15), Vector3(0.12, 0.18, 2.53),
				&"boards", Vector3(0.04, 0.026 * tier, -side * 0.12))
		_stone.box(Vector3(side * 0.78, 0.83, -1.16), Vector3(0.13, 0.72, 0.16), &"rust")
		_stone.rod(Vector3(side * 0.61, 0.67, 1.21),
			Vector3(side * 0.49, 0.29 + side * 0.14, 2.81), 0.074, &"oak", 4)
		_wheel(Vector3(side * 1.00, 0.71, -0.44), 0.70, 0.0 if side < 0 else 0.19)
	_stone.rod(Vector3(-1.10, 0.70, -0.44), Vector3(1.10, 0.70, -0.44), 0.095, &"iron")
	_stone.mount(body)


func _wheel(center: Vector3, radius: float, tilt: float) -> void:
	var tilt_basis := Basis(Vector3.BACK, tilt)
	for index in 16:
		var a := index * TAU / 16.0
		var b := (index + 1) * TAU / 16.0
		var start := tilt_basis * Vector3(0, cos(a), sin(a)) * radius
		var end := tilt_basis * Vector3(0, cos(b), sin(b)) * radius
		_stone.rod(center + start, center + end, 0.061, &"oak", 5)
		_stone.rod(center + start * 1.045, center + end * 1.045, 0.023, &"rust", 5)
		if index % 2 == 0:
			_stone.rod(center, center + start, 0.032, &"boards", 5)


func clutter(parent: Node3D, at: Vector3, index: int) -> void:
	match index % 3:
		0: _prop(parent, RUBBLE, "TumbledMasonry", at, 1.04, Vector3(0, index * 0.76, 0), [_rubble_skin])
		1: _prop(parent, BARREL, "BrokenBarrel", at + Vector3.UP * 0.13, 0.80,
			Vector3(0.26, index * 1.2, 0.92), [_oak_skin, _bronze_skin])
		2: _prop(parent, CRATE, "DiscardedCrate", at, 0.82, Vector3(0, index, -0.19), [_oak_skin])


func embers(parent: Node3D, at: Vector3) -> OmniLight3D:
	_stone.cone(at + Vector3.UP * 0.47, 0.19, 0.35, 0.19, &"iron")
	_stone.cone(at + Vector3.UP * 0.63, 0.36, 0.35, 0.069, &"rust")
	for index in 3:
		var theta := TAU * index / 3.0
		var radial := Vector3(cos(theta), 0, sin(theta))
		_stone.rod(at + radial * 0.32, at + radial * 0.19 + Vector3.UP * 0.59, 0.032, &"iron", 5)
	for index in 7:
		_stone.box(at + Vector3(sin(index * 2.5) * 0.21, 0.68 + sin(index * 2.1) * 0.045, cos(index * 2.5) * 0.18),
			Vector3(0.08, 0.047, 0.069), &"coals", Vector3(0.23, index, 0))
	_stone.mount(parent)
	var light := OmniLight3D.new()
	light.name = "LowEmberLight"
	parent.add_child(light)
	light.position = at + Vector3.UP * 0.85
	light.light_color = Color("f18956")
	light.light_energy = 0.95
	light.omni_range = 5.6
	light.omni_attenuation = 1.33
	return light


func mount(parent: Node3D) -> void:
	_stone.mount(parent)


func _prop(parent: Node3D, asset: PackedScene, label: String, at: Vector3, size: float, pose: Vector3,
		palette: Array[Material]) -> void:
	var prop := asset.instantiate() as Node3D
	prop.name = label
	parent.add_child(prop, true)
	prop.position = at
	prop.rotation = pose
	prop.scale = Vector3.ONE * size
	var models := prop.find_children("*", "MeshInstance3D", true, false)
	if prop is MeshInstance3D:
		models.push_front(prop)
	for model: MeshInstance3D in models:
		for surface in model.mesh.get_surface_count():
			model.set_surface_override_material(surface, palette[mini(surface, palette.size() - 1)])
