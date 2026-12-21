extends RefCounted
## Modest, inhabited buildings in the same dark masonry as the kingdom.

const MESHES := preload("res://scenes/cinematics/royal_kingdom_meshes.gd")
const VALLEY := preload("res://scenes/cinematics/ember_valley.gd")

var _masonry := MESHES.new()
var _rng := RandomNumberGenerator.new()
var _land: VALLEY


var _window_centres: Array[Vector3]=[]

func _init() -> void:
	_rng.seed = 4080
	_masonry.weathered(&"walls", Color("43423e"), 0.40, 0.77)
	_masonry.weathered(&"basalt", Color("303536"), 0.46, 0.90)
	_masonry.weathered(&"trim", Color("605549"), 0.0, 0.72)
	_masonry.weathered(&"setts", Color("49453d"), 0.0, 0.90)
	_masonry.weathered(&"slate", Color("2c353d"), 0.0, 0.53)
	_masonry.weathered(&"tile", Color("443932"), 0.0, 0.62)
	_masonry.weathered(&"brass", Color("82653e"), 0.0, 0.75, 0.63)
	_masonry.stone(&"oak", Color("45352c"), 0.94)
	_masonry.solid(&"unlit", Color("171614"))
	_masonry.solid(&"hearth", Color("d98a43"), 0.0, 0.62)
	_masonry.solid(&"near_hearth", Color("ffae5a"), 0.0, 1.1)
	_masonry.vegetation(&"scrub", Color("34382b"))


func build(land: VALLEY, buildings: Node3D, road: Node3D, hearth: Node3D) -> void:
	_land = land
	_hamlet(buildings)
	_approach(road)
	_square(hearth)


func _hamlet(parent: Node3D) -> void:
	var count := 0
	for row in 7:
		var z := 21.0 - row * 6.2
		for side: float in [-1.0, 1.0]:
			var x := _land.road_x(z) + side * (5.45 + _rng.randf_range(-0.22, 0.88))
			var at := _ground(x, z + _rng.randf_range(-1.3, 1.3))
			var lit := (row in [1, 3] and side < 0) or (row in [2, 5] and side > 0)
			_house(at, Vector3(_rng.randf_range(3.60, 4.78), _rng.randf_range(3.04, 4.31),
				_rng.randf_range(3.50, 5.14)), count, lit, parent)
			count += 1
	for index in 8:
		var z := 14.0 - (index / 2) * 7.25 + _rng.randf_range(-1.4, 1.4)
		var x := (-1.0 if index % 2 == 0 else 1.0) * (11.1 + _rng.randf_range(0.0, 3.2))
		_house(_ground(x, z), Vector3(4.28, 3.45, 4.35), count + index, index == 4, parent)
	_masonry.mount(parent)
	parent.set_meta("window_centres",_window_centres)
	parent.set_meta("house_count", count + 8)


func _house(foot: Vector3, size: Vector3, index: int, lit: bool, parent: Node3D) -> void:
	var wall := &"basalt" if index % 3 == 1 else &"walls"
	var roof := &"tile" if index % 4 == 2 else &"slate"
	var lowest := foot.y
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.5, 0.5]:
			lowest = minf(lowest, _land.height_at(foot.x + size.x * sx, foot.z + size.z * sz))
	var plinth := foot.y - lowest + 0.53
	_masonry.box(foot - Vector3.UP * plinth * 0.52, Vector3(size.x + 0.16, plinth + 0.27, size.z + 0.13), &"basalt")
	_masonry.box(foot + Vector3.UP * size.y * 0.48, size, wall)
	var crown := foot + Vector3.UP * size.y * 0.98
	_masonry.gable(crown, Vector3(size.x + 0.14, size.x * 0.32, size.z + 0.10), wall, roof, &"oak")
	_masonry.box(crown + Vector3(size.x * 0.23, 0.90, -size.z * 0.27), Vector3(0.56, 1.40, 0.66), &"basalt")
	_masonry.box(crown + Vector3(size.x * 0.23, 1.59, -size.z * 0.27), Vector3(0.69, 0.17, 0.77), &"trim")
	var wall_face := foot + Vector3.BACK * (size.z * 0.5 + 0.045)
	for i in 2:
		var window := wall_face + Vector3((i - 0.5) * size.x * 0.48, size.y * 0.66, 0)
		_window(window, lit and i == index % 2)
	var door := wall_face + Vector3(-size.x * 0.19, 0.07, 0.023)
	_masonry.box(door + Vector3.UP * 0.81, Vector3(0.89, 1.63, 0.15), &"oak")
	_masonry.arch(door, 0.49, 1.34, 0.37, 0.13, 0.29, &"trim", false)
	_masonry.box(door + Vector3(0.17, 0.85, 0.09), Vector3(0.045, 0.12, 0.07), &"brass")
	for step in 2:
		_masonry.box(door + Vector3(0, -0.12 - step * 0.14, 0.12 + step * 0.22),
			Vector3(1.25, 0.24, 0.38), &"setts")
	if lit:
		var glow := OmniLight3D.new()
		glow.name = "OccupiedWindow"
		glow.light_color = Color("eeaa62")
		glow.light_energy = 0.52
		glow.omni_range = 3.40
		parent.add_child(glow, true)
		glow.position = wall_face + Vector3((index % 2 - 0.5) * size.x * 0.48, size.y * 0.66, 0.24)


func _window(at: Vector3, lit: bool) -> void:
	_masonry.box(at, Vector3(0.69, 0.86, 0.14), &"unlit")
	for side: float in [-1, 1]:
		_window_centres.append(at+Vector3(side*.152,.013,.126))
		_masonry.box(at + Vector3(side * 0.152, 0.013, 0.08), Vector3(0.233, 0.66, 0.075),
			(&"near_hearth" if side < 0 else &"hearth") if lit else &"unlit")
		_masonry.box(at + Vector3(side * 0.355, 0.0, 0.14), Vector3(0.095, 0.93, 0.15), &"oak")
	_masonry.box(at + Vector3(0, 0.11, 0.139), Vector3(0.62, 0.052, 0.09), &"oak")
	_masonry.box(at + Vector3(0, -0.42, 0.104), Vector3(0.92, 0.14, 0.27), &"trim")


func _approach(parent: Node3D) -> void:
	for row in 74:
		var z := -8.0 + row * 0.74
		var bend := _land.road_x(z)
		var width := 8 if z > -6.0 and z < 4.7 else 6
		for index in width:
			if (row * 9 + index * 17) % 61 < 2:
				continue
			var x := bend + (index - (width - 1) * 0.5) * 0.76 + (row % 2) * 0.32
			var tilt := Vector3(_rng.randf_range(-0.031, 0.031), _rng.randf_range(-0.09, 0.09), 0)
			_masonry.box(_ground(x, z, 0.09), Vector3(0.69, 0.16, 0.68),
				&"basalt" if (row + index) % 8 == 0 else &"setts", tilt)
	var gate_z := 26.7
	var gate_x := _land.road_x(gate_z)
	var gate := _ground(gate_x, gate_z, -0.09)
	_masonry.arch(gate, 2.43, 3.22, 1.79, 0.52, 1.44, &"walls", true)
	_masonry.arch(gate + Vector3.BACK * 0.65, 2.38, 3.22, 1.78, 0.19, 0.27, &"trim", true)
	for side: float in [-1, 1]:
		for section in 5:
			var x := gate_x + side * (4.65 + section * 2.56)
			var at := _ground(x, gate_z - section * 0.37)
			var height := 2.0 + sin(section * 1.65 + side) * 0.39
			_masonry.box(at + Vector3.UP * height * 0.39, Vector3(2.79, height * 1.39, 1.38), &"basalt")
			for merlon in 3:
				if (merlon + section) % 4 == 1:
					continue
				_masonry.box(at + Vector3(-0.84 + merlon * 0.81, height * 1.11, 0.26),
					Vector3(0.44, 0.42, 0.59), &"walls", Vector3(0.09 * merlon, 0, 0))
		_masonry.box(gate + Vector3(side * 2.91, 1.89, -0.21), Vector3(1.12, 4.33, 2.09), &"basalt")
	for index in 67:
		var z := _rng.randf_range(-6.0, 99.0)
		var x := _land.road_x(z) + _rng.randf_range(3.3, 13.5) * (-1.0 if index % 2 == 0 else 1.0)
		var at := _ground(x, z)
		if index % 4 < 2:
			var span := _rng.randf_range(0.30, 1.12)
			_masonry.wedge(at, Vector3(span, span * 0.79, span * 0.84), &"basalt",
				Vector3(_rng.randf_range(-0.49, 0.41), _rng.randf_range(-PI, PI), 0.24))
		else:
			_scrub(at, _rng.randf_range(0.19, 0.44))
	_masonry.mount(parent)


func _square(parent: Node3D) -> void:
	var floor_y := VALLEY.PLAZA_HEIGHT
	for side: float in [-1, 1]:
		for step in 4:
			var at := _ground(side * (2.42 + step * 0.51), 0.32 + step * 0.34, 0.21)
			_masonry.box(at, Vector3(0.73, 0.43, 1.45 + step * 0.18), &"basalt")
	for index in 3:
		_masonry.box(Vector3(0.28 + index * 0.53, floor_y + 0.18, -0.32),
			Vector3(0.38, 0.39, 0.41), &"basalt")
	_masonry.box(Vector3(0.78, floor_y + 0.43, -0.34), Vector3(1.90, 0.18, 0.66), &"trim")
	var altar := Vector3(-0.60, floor_y, 0.12)
	_masonry.cone(altar, 0.45, 0.42, 0.19, &"basalt")
	_masonry.cone(altar + Vector3.UP * 0.18, 0.31, 0.26, 0.59, &"walls")
	_masonry.cone(altar + Vector3.UP * 0.76, 0.34, 0.34, 0.14, &"trim")
	_masonry.box(altar + Vector3(0, 0.49, 0.29), Vector3(0.24, 0.24, 0.036), &"brass", Vector3(0, 0, PI * 0.25))
	for i in 6:
		var at := _ground(2.2 + i * 0.31, -0.96 + sin(i) * 0.36)
		_scrub(at, 0.29)
	for i in 3:
		var z := -3.7 - i * 0.29
		var at := _ground(-2.1, z, 0.22)
		_masonry.box(at, Vector3(0.54, 0.61, 0.55), &"oak", Vector3(0.10, i * 0.21, 0.07))
	_masonry.mount(parent)


func _ground(x: float, z: float, offset := 0.0) -> Vector3:
	return Vector3(x, _land.height_at(x, z) + offset, z)


func _scrub(at: Vector3, height: float) -> void:
	for i in 5:
		var angle := i * TAU / 5.0
		var facing := Vector3(cos(angle), 0, sin(angle))
		_masonry.blade(at + facing * 0.054, at + facing * height * 0.63 + Vector3.UP * height * (0.54 + i * 0.057),
			facing, 0.047, &"scrub")
