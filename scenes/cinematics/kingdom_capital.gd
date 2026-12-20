extends "res://scenes/dungeon/level04/observatory_castle_art_base.gd"
## A walled seat above two river districts, with lanes, crossings and occupied houses.

const FIT := preload("res://scenes/dungeon/castle_stone_finish.gd")
const PRECINCT := preload("res://scenes/cinematics/RoyalPrecinct.tscn")
const CRATE := preload("res://assets/dungeon/almsyone/SM_Crate.glb")
const BARREL := preload("res://assets/dungeon/almsyone/SM_Barrel.glb")
const VEGETATION := preload("res://scenes/cinematics/kingdom_vegetation.gd")
const WATER := preload("res://scenes/cinematics/kingdom_day_river.gdshader")
const RIVER_LEVEL := -12.25
const CITY_LEVEL := -10.3
const LIMESTONE := Color("c1ad87")
const ROAD := Color("b39b74")
const MEADOW := Color("879752")
const AVENUE_X := 27.6
const QUAY_Z := 18.5
const ROOFS := [Color("a3614b"), Color("826849"), Color("526b67")]
const STREET_WALLS := [Color("bea78b"), Color("b89673"), Color("a39d81"), Color("c2ad90")]

var _kit := FIT.new()
var _windows := PackedVector3Array()
var _water: ShaderMaterial
var _pedestrians: Array[Node3D] = []


func _ready() -> void:
	_kit.visuals.stone_brightness = 0.94
	_build_banks()
	_build_castle()
	_build_districts()
	_build_plaza()
	_build_gardens()
	_build_market()
	_mount_windows()


func present_day(time: float) -> void:
	_water.set_shader_parameter("shot_time", time)
	for index in _pedestrians.size():
		var person := _pedestrians[index]
		var pace := 0.58 + index * 0.045
		person.position.z = 7.0 + fposmod(1.83 * index + time * pace, 10.9)
		person.position.y = CITY_LEVEL + 0.10 + sin(time * 9.1 + index) * 0.045


func _build_banks() -> void:
	var terrain := _scope(self, "RiverBanks")
	_box(terrain, Vector3(30.9, CITY_LEVEL - 1.5, -8.5), Vector3(37.0, 3.0, 67.0), MEADOW)
	_box(terrain, Vector3(-11.8, CITY_LEVEL - 1.30, 15.25), Vector3(38.0, 2.60, 28.9), MEADOW)
	_box(terrain, Vector3(28.9, CITY_LEVEL + 0.02, QUAY_Z), Vector3(32.2, 0.16, 3.12), ROAD)
	_box(terrain, Vector3(-10.6, CITY_LEVEL + 0.02, QUAY_Z), Vector3(34.5, 0.16, 3.12), ROAD)
	_box(terrain, Vector3(AVENUE_X, CITY_LEVEL + 0.024, 1.3), Vector3(3.85, 0.17, 37.55), ROAD)
	_box(terrain, Vector3(20.05, CITY_LEVEL + 0.05, 13.6), Vector3(11.2, 0.21, 7.1), ROAD.lightened(0.13))
	var river := _scope(self, "River")
	var course := PackedVector3Array([
		Vector3(9.7, RIVER_LEVEL, -56), Vector3(8.1, RIVER_LEVEL, -22),
		Vector3(9.4, RIVER_LEVEL, 0), Vector3(9.8, RIVER_LEVEL, 14),
		Vector3(10.5, RIVER_LEVEL, 28), Vector3(17.3, RIVER_LEVEL, 57)
	])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for segment in course.size() - 1:
		var head := course[segment]
		var tail := course[segment + 1]
		var width := Vector3.RIGHT * 3.32
		for point in [head - width, tail - width, head + width, head + width, tail - width, tail + width]:
			surface.set_uv(Vector2(point.x, point.z) * 0.12)
			surface.add_vertex(point)
	surface.generate_normals()
	var water := _mesh(river, surface.commit(), Vector3.ZERO, Color("304b50"))
	_water = ShaderMaterial.new()
	_water.shader = WATER
	water.material_override = _water
	for crossing in [8.3, QUAY_Z]:
		_box(river, Vector3(9.75, CITY_LEVEL + 0.43, crossing), Vector3(10.27, 0.44, 2.9), LIMESTONE)
		for side in [-1.0, 1.0]:
			var z: float = crossing + side * 1.26
			_rib(river, Vector3(5.1, RIVER_LEVEL - 0.18, z), Vector3(14.3, RIVER_LEVEL - 0.18, z), 2.53, 0.26, PALE)
			_box(river, Vector3(9.75, CITY_LEVEL + 0.81, z), Vector3(10.25, 0.36, 0.24), LIMESTONE)
	_batch(terrain)
	_batch(river)


func _build_castle() -> void:
	var castle := PRECINCT.instantiate() as Node3D
	castle.position = Vector3(27.6, CITY_LEVEL, -27.3)
	add_child(castle)


func _build_districts() -> void:
	var homes := _scope(self, "QuaysAndMarket")
	for district in [
		[Vector2(18.3, -12.0), 5, 3],
		[Vector2(14.8, 7.0), 4, 3],
		[Vector2(40.8, -5.3), 2, 3],
		[Vector2(-15.1, 6.4), 4, 4],
		[Vector2(-3.2, 14.2), 2, 3]
	]:
		var center: Vector2 = district[0]
		for row in range(district[2]):
			for column in range(district[1]):
				if (row * 7 + column * 3) % 13 == 11:
					continue
				var height := 2.75 + fposmod(sin(row * 2.72 + column * 7.5) * 4.3, 2.25)
				var x := center.x + column * 4.65 + sin(row * 2.17) * 0.68
				var z := center.y + row * 5.56 + cos(column * 3.06 + row) * 0.76
				if absf(z - QUAY_Z) < 3.25 or (absf(x - AVENUE_X) < 3.45 and z < 21.4):
					continue
				if x > 14.0 and x < 26.0 and z > 8.4 and z < 17.0:
					continue
				_house(homes, Vector3(x, CITY_LEVEL + 0.04, z),
					Vector3(3.08 + column % 2 * 0.57, height, 3.65), (row * 3 + column * 2 + int(center.x)) % 12)
	_batch(homes)


func _house(parent: Node3D, foot: Vector3, size: Vector3, variant: int) -> void:
	var tile_color: Color = ROOFS[posmod(variant, ROOFS.size())]
	var plaster: Color = STREET_WALLS[posmod(variant, STREET_WALLS.size())]
	var upper := size.y - 1.49
	_box(parent, foot + Vector3.UP * 0.74, Vector3(size.x, 1.48, size.z), LIMESTONE.darkened(0.10))
	_box(parent, foot + Vector3.UP * (1.49 + upper * 0.5), Vector3(size.x * 1.07, upper, size.z * 1.05), plaster)
	var front := size.z * 0.532
	_box(parent, foot + Vector3(0, 1.50, front), Vector3(size.x * 1.08, 0.13, 0.17), Color("634d3c"))
	_box(parent, foot + Vector3(-size.x * 0.25, 0.64, front), Vector3(0.51, 1.28, 0.07), Color("5e4b3b"))
	var rise := size.x * (0.31 + float(posmod(variant, 3)) * 0.075)
	var gable := PrismMesh.new()
	gable.size = Vector3(size.x * 1.045, rise, size.z * 1.05)
	_mesh(parent, gable, foot + Vector3.UP * (size.y + rise * 0.5), plaster)
	for side: float in [-1.0, 1.0]:
		var slope := -side * atan2(rise, size.x * 0.5)
		var span := Vector2(size.x * 0.5, rise).length() + 0.21
		var roof_center := foot + Vector3(side * size.x * 0.25, size.y + rise * 0.50, 0)
		_box(parent, roof_center, Vector3(span, 0.15, size.z * 1.13), tile_color).rotation.z = slope
		for row in [-0.31, 0.31]:
			var band := Basis(Vector3.BACK, slope) * Vector3(span * row, 0.085, 0)
			_box(parent, roof_center + band, Vector3(0.055, 0.065, size.z * 1.13), tile_color.darkened(0.16)).rotation.z = slope
		var shutter_x: float = size.x * side * 0.26
		var window := foot + Vector3(shutter_x, size.y * 0.70, front + 0.035)
		_windows.append(window)
		_box(parent, window + Vector3(0.24, 0, 0), Vector3(0.12, 0.57, 0.06), tile_color.darkened(0.24))
		_box(parent, window - Vector3(0.24, 0, 0), Vector3(0.12, 0.57, 0.06), tile_color.darkened(0.24))
	if posmod(variant, 3) == 0:
		_box(parent, foot + Vector3(0.59, size.y + rise * 0.51, -0.77),
			Vector3(0.44, 1.26, 0.45), LIMESTONE.darkened(0.19))


func _build_plaza() -> void:
	var plaza := _scope(self, "FountainSquare", Vector3(20.45, CITY_LEVEL + 0.07, 10.9))
	for row in range(-2, 3):
		for column in range(-4, 5):
			var paver := Color("bcaa8b") if (row + column) % 2 == 0 else Color("a99a7c")
			_box(plaza, Vector3(column * 0.94, 0.08, row * 0.85), Vector3(0.925, 0.17, 0.835), paver)
	var pool := CylinderMesh.new()
	pool.top_radius = 1.28
	pool.bottom_radius = 1.54
	pool.height = 0.37
	pool.radial_segments = 16
	_mesh(plaza, pool, Vector3(0, 0.30, 0), LIMESTONE)
	_ring(plaza, Vector3(0, 0.56, 0), 1.34, 0.093, LIMESTONE)
	_ring(plaza, Vector3(0, 0.26, 0), 1.48, 0.039, BRASS, true)
	var water := CylinderMesh.new()
	water.top_radius = 1.22
	water.bottom_radius = 1.22
	water.height = 0.035
	water.radial_segments = 24
	_mesh(plaza, water, Vector3(0, 0.54, 0), Color("64898a")).material_override = _water
	_box(plaza, Vector3(0, 0.77, 0), Vector3(0.45, 0.57, 0.45), LIMESTONE)
	_ring(plaza, Vector3(0, 1.08, 0), 0.44, 0.061, BRASS, true)
	_batch(plaza)


func _build_gardens() -> void:
	var gardens := _scope(self, "RiverGardensAndOrchards")
	var trees: Array[Vector4] = [
		Vector4(13.7, CITY_LEVEL, -7.0, 1.2), Vector4(14.1, CITY_LEVEL, -0.9, 1.35),
		Vector4(13.5, CITY_LEVEL, 6.1, 0.95), Vector4(13.8, CITY_LEVEL, 14.2, 1.18),
		Vector4(14.6, CITY_LEVEL, 24.5, 1.22), Vector4(4.9, CITY_LEVEL, 5.45, 1.15),
		Vector4(5.15, CITY_LEVEL, 12.4, 1.38), Vector4(5.25, CITY_LEVEL, 22.9, 1.15),
		Vector4(16.2, CITY_LEVEL, -18.1, 1.40), Vector4(38.6, CITY_LEVEL, -18.7, 1.53),
		Vector4(42.3, CITY_LEVEL, 20.8, 1.27), Vector4(44.6, CITY_LEVEL, 25.2, 1.56)
	]
	for row in 3:
		for column in 4:
			trees.append(Vector4(-27.6 + column * 2.4 + (0.38 if row % 2 else 0.0),
				CITY_LEVEL, 7.2 + row * 2.91, 0.77 + float((row + column) % 3) * 0.11))
	for row in 4:
		_box(gardens, Vector3(-24.0, CITY_LEVEL + 0.08, 22.5 + row * 1.49),
			Vector3(9.3, 0.17, 1.14), Color("78934f") if row % 2 else Color("aa9b55"))
	VEGETATION.plant(gardens, trees)
	_batch(gardens)


func _build_market() -> void:
	var market := _scope(self, "MarketAndWalkers")
	var awning_colors: Array[Color] = [Color("b45940"), Color("4e7983"), Color("ba863f")]
	for i in awning_colors.size():
		var origin := Vector3(16.4 + i * 3.36, CITY_LEVEL + 0.12, 14.45)
		for x in [-1.27, 1.27]:
			for z in [-0.85, 0.85]:
				_rod(market, origin + Vector3(x, 0, z), origin + Vector3(x, 2.05, z), 0.072, BRASS)
		for stripe in 7:
			var ink := awning_colors[i] if stripe % 2 == 0 else Color("ddc69c")
			var strip := _box(market, origin + Vector3(-1.26 + stripe * 0.42, 2.0, 0), Vector3(0.416, 0.13, 2.05), ink)
			strip.rotation.x = 0.16
		_kit.fit(market, CRATE, "MarketStock", origin + Vector3(-0.68, 0.38, 0.56), Vector3(0.79, 0.76, 0.74))
		_kit.fit(market, BARREL, "QuayBarrel", origin + Vector3(0.78, 0.44, 0.28), Vector3(0.71, 0.87, 0.71))
	_batch(market)

	var head := SphereMesh.new()
	head.radial_segments = 7
	head.rings = 4
	head.radius = 0.16
	head.height = 0.34
	var coat := CapsuleMesh.new()
	coat.radial_segments = 7
	coat.rings = 3
	coat.radius = 0.258
	coat.height = 0.91
	for index in 5:
		var person := _scope(market, "PromenadeWalker",
			Vector3(AVENUE_X + (-0.89 if index % 2 else 0.91), CITY_LEVEL, 6 + index * 2.28))
		_mesh(person, coat, Vector3(0, 0.75, 0), awning_colors[index % awning_colors.size()])
		_mesh(person, head, Vector3(0, 1.28, 0), Color("ab7e5d"))
		for side in [-1.0, 1.0]:
			_box(person, Vector3(side * 0.095, 0.21, 0), Vector3(0.16, 0.44, 0.18), Color("51493c"))
		_pedestrians.append(person)


func _mount_windows() -> void:
	var pane := QuadMesh.new()
	pane.size = Vector2(0.21, 0.55)
	var windows := MultiMesh.new()
	windows.transform_format = MultiMesh.TRANSFORM_3D
	windows.mesh = pane
	windows.instance_count = _windows.size()
	for index in windows.instance_count:
		windows.set_instance_transform(index, Transform3D(Basis.IDENTITY, _windows[index]))
	var view := MultiMeshInstance3D.new()
	view.name = "LivingWindows"
	view.multimesh = windows
	view.material_override = _mat(Color("b99158"), false, 0.27)
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
