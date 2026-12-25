extends Node3D
## The trail beyond the north gate leads to a dimly lit stone threshold.

const MESHES := preload("res://scenes/cinematics/royal_kingdom_meshes.gd")
const VALLEY := preload("res://scenes/cinematics/ember_valley.gd")
const DURATION := 13.0
const ROAD_END := -69.5

var _land: VALLEY
var _stone := MESHES.new()


func build(land: VALLEY) -> void:
	_land = land
	_stone.weathered(&"basalt", Color("313439"), 0.50, 0.88)
	_stone.weathered(&"stone", Color("42413d"), 0.38, 0.69)
	_stone.weathered(&"road", Color("4e4a43"), 0.0, 0.85)
	_stone.weathered(&"trim", Color("635a4e"), 0.0, 0.65)
	_stone.weathered(&"iron", Color("554937"), 0.0, 0.69, 0.60)
	_stone.solid(&"wick", Color("e9a05b"), 0.0, 0.82)
	_build_road()
	_build_entrance()
	_stone.mount(self)


func present(hero: Node3D, camera: Camera3D, time: float, start_z: float, distance_walked: float, gait_time: float) -> void:
	var z := lerpf(start_z, ROAD_END, clampf(time / DURATION, 0.0, 1.0))
	var foot_height := lerpf(0.06, 0.11, smoothstep(0.0, 1.35, time))
	var at := _along(z, foot_height)
	var forward := _along(z - 0.24, foot_height) - at
	hero.position = at
	hero.rotation.y = atan2(forward.x, forward.z)
	hero.present(gait_time + time, distance_walked + start_z - z)

	# The camera keeps a constant follow distance, with a slight lateral drift at the threshold.
	var arrival := smoothstep(8.0, DURATION, time)
	var eye := _along(z + 6.35, 2.94) + Vector3.RIGHT * lerpf(.38, -.17, arrival)
	eye.y += 0.15 * smoothstep(1.75, DURATION, time)
	camera.position = eye
	camera.look_at(_along(z - 1.63, 1.31+.43*arrival))
	camera.fov = lerpf(44.5,48.5,arrival)


func _build_road() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7431
	for row in 54:
		var z := -43.48 - row * 0.59
		_stone.box(_along(z,-.112),Vector3(3.16,.19,.76),&"basalt",Vector3(.1,0,0))
		for column in 5:
			if (row * 11 + column * 7) % 17 < (2 if z < -62.0 else 4):
				continue
			var x := _land.north_path_x(z) + (column - 2) * 0.58 + (row % 2) * 0.17
			var at := _ground(x, z, rng.randf_range(-0.021, 0.018))
			var size := Vector3(rng.randf_range(.53,.57),.16,rng.randf_range(.53,.58))
			_stone.box(at, size, &"road" if (row + column) % 5 != 1 else &"basalt",
				Vector3(0.10, rng.randf_range(-0.10, 0.10), rng.randf_range(-0.07, 0.07)))
	for index in 58:
		var z := -43.1 - rng.randf_range(0.0, 29.2)
		var side := -1.0 if index % 2 == 0 else 1.0
		var x := _land.north_path_x(z) + side * rng.randf_range(2.0, 5.0)
		var size := rng.randf_range(0.21, 1.02)
		_stone.wedge(_ground(x, z, size * 0.12), Vector3(size, size * 0.68, size * 0.83), &"basalt",
			Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.0, TAU), rng.randf_range(-0.6, 0.6)))
	for side: float in [-1.0, 1.0]:
		for index in 7:
			var z := (-48.2 if side < 0.0 else -55.5) - index * 0.85
			var at := _along(z, 0.16) + Vector3.RIGHT * side * 2.45
			at.y = _land.height_at(at.x, at.z)
			var height := 0.58 + (1.0 + sin(index * 1.84)) * 0.44
			_stone.box(at + Vector3.UP * height * 0.30, Vector3(0.60, height, 0.88), &"stone", Vector3(0.17, side * 0.17, 0.1))


func _build_entrance() -> void:
	var gate := _along(-71.6)
	_stone.arch(gate, 2.23, 2.62, 1.78, 0.54, 1.19, &"stone", true)
	_stone.arch(gate + Vector3.BACK * 0.64, 2.24, 2.62, 1.78, 0.16, 0.18, &"trim", true)
	for side: float in [-1.0, 1.0]:
		var pier := gate + Vector3(side * 2.93, 0.0, 0.0)
		_stone.box(pier + Vector3.UP * 1.54, Vector3(1.00, 4.47, 1.63), &"basalt")
		_stone.box(pier + Vector3.UP * 3.67, Vector3(1.30, 0.25, 1.83), &"trim")
		for section in 5:
			var x := gate.x + side * (4.12 + section * 1.58)
			var at := _ground(x, gate.z - section * 0.20)
			_stone.box(at + Vector3.UP * 1.39, Vector3(1.70, 3.19 - section * 0.23, 1.22), &"basalt")
		_way_light(gate + Vector3(side * 2.72, 2.10, 0.96), 1.08)
	# Deep jambs and two receding arches keep the gate from opening onto empty sky.
	for tier in 2:
		var base:=gate+Vector3(0,.17*tier,-3.1-3.6*tier)
		_stone.arch(base,2.03,2.52,1.57,.48,1.13,&"basalt",true)
		_stone.box(base+Vector3(0,-.16,0),Vector3(5.1,.46,4.2),&"road")
		for side: float in [-1.,1.]:
			_stone.box(base+Vector3(side*2.45,1.7,1.2),Vector3(.65,3.7,3.8),&"stone")
			if tier==0: _way_light(base+Vector3(side*1.91,1.78,.62),.56)
	var marker_z := -59.5
	var marker_x := _land.north_path_x(marker_z) - 2.26
	var marker := _ground(marker_x, marker_z)
	_stone.box(marker + Vector3.UP * 0.52, Vector3(0.49, 1.27, 0.60), &"stone", Vector3(0.03, 0.11, -0.08))
	_way_light(marker + Vector3(0.0, 1.20, 0.03), 1.15)
	var post:=_ground(_land.north_path_x(-47.)+1.84,-47.)
	_stone.box(post+Vector3.UP*.61,Vector3(.49,1.32,.61),&"stone")
	_way_light(post+Vector3.UP*1.3,1.05)


func _way_light(at: Vector3, strength: float) -> void:
	_stone.cone(at - Vector3.UP * 0.18, 0.09, 0.17, 0.16, &"iron", 8)
	_stone.cone(at - Vector3.UP * 0.03, 0.08, 0.036, 0.23, &"wick", 7)
	for side: float in [-1.0, 1.0]:
		_stone.rod(at + Vector3(side * 0.12, -0.12, 0.0), at + Vector3(side * 0.105, 0.24, 0.0), 0.017, &"iron")
	var glow := OmniLight3D.new()
	glow.name = "WayLight"
	glow.position = at + Vector3.BACK * 0.18
	glow.light_color = Color("eda861")
	glow.light_energy = strength
	glow.omni_range = 4.0 + strength
	add_child(glow, true)


func _along(z: float, offset := 0.0) -> Vector3:
	return _ground(_land.north_path_x(z), z, offset)


func _ground(x: float, z: float, offset := 0.0) -> Vector3:
	return Vector3(x, _land.height_at(x, z) + offset, z)
