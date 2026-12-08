extends Node3D
## Mountain ridges, river ravine and building elevations share the same height function.

const TERRAIN := preload("res://scenes/cinematics/royal_kingdom_terrain.gdshader")
const SURFACE_WATER := preload("res://scenes/cinematics/royal_kingdom_water.gdshader")
const SUMMIT := Vector3(-19, 39.4, -34)
const CASTLE := Vector3(31, 19.0, -8)

class HousePlot:
	var position: Vector3
	var width: float
	var depth: float
	var height: float


@export var ruined_market := false

var _noise := FastNoiseLite.new()
var _water: ShaderMaterial


func _ready() -> void:
	_noise.seed = 414
	_noise.frequency = 0.092
	_noise.fractal_octaves = 4
	_mesh_land()
	_mesh_river()


func height_at(x: float, z: float) -> float:
	var n := _noise.get_noise_2d(x, z)
	var base := 2.05 + n * 4.6 + sin(x * 0.082) * 1.24 + cos(z * 0.12) * 0.81
	var waterway := absf(x - river_x(z))
	base -= 6.7 * exp(-pow(waterway * 0.21, 2.0)) * smoothstep(-29.0, 8.0, z)
	var gorge := absf(x - (58.0 + sin(z * 0.035) * 5.5))
	base -= 13.2 * exp(-pow(gorge * 0.10, 2.0)) * smoothstep(17.0, 38.0, z)
	base += _hill(x, z, Vector2(-23, -43), Vector2(38, 37), 40)
	base += _hill(x, z, Vector2(31, -9), Vector2(25, 19), 18)
	base += _hill(x, z, Vector2(-76, -63), Vector2(29, 27), 46)
	base += _hill(x, z, Vector2(-61, -104), Vector2(33, 26), 59)
	base += _hill(x, z, Vector2(-116, -101), Vector2(45, 35), 70)
	base += _hill(x, z, Vector2(15, -119), Vector2(47, 32), 47)
	base += _hill(x, z, Vector2(76, -104), Vector2(42, 39), 49)
	base += _hill(x, z, Vector2(120, -124), Vector2(41, 29), 51)
	base += _hill(x, z, Vector2(-57, 83), Vector2(28, 20), 21.0)
	base += _hill(x, z, Vector2(-33, 80), Vector2(16, 12), 18.0)
	base += _hill(x, z, Vector2(65, 94), Vector2(24, 32), 17.0)
	base += absf(_noise.get_noise_2d(x * 0.55, z * 0.65)) * 24.0 * smoothstep(34.0, 97.0, -z)
	var dome_dist := Vector2(x - SUMMIT.x, z - SUMMIT.z).length()
	base = lerpf(base, SUMMIT.y - 2.94 + n * 0.85, 1.0 - smoothstep(15.0, 26.0, dome_dist))
	var castle_dist := Vector2((x - CASTLE.x) * 0.58, z - CASTLE.z).length()
	base = lerpf(base, CASTLE.y - 2.08 + n * 0.65, 1.0 - smoothstep(11.2, 19.0, castle_dist))
	var route_distance := absf(x - (-21.0 + (z + 14.0) * 4.6 / 2.65))
	var route_edge := smoothstep(-17.0, -13.7, z) * (1.0 - smoothstep(3.9, 8.0, z))
	var route_height := lerpf(34.4, 6.8, clampf((z + 14.0) / 18.6, 0.0, 1.0))
	base = lerpf(base, route_height, route_edge * (1.0 - smoothstep(2.2, 7.4, route_distance)))
	if ruined_market:
		var width := 1.0 - smoothstep(7.0, 12.0, absf(x - 26.5))
		var length := smoothstep(9.5, 16.0, z) * (1.0 - smoothstep(41.0, 49.0, z))
		base = lerpf(base, 3.85 + (31.0 - z) * 0.071, width * length)
	return base


func river_x(z: float) -> float:
	return -27.0 + sin((z - 9.0) * 0.038) * 11.4


func house_plots() -> Array[HousePlot]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3814
	var plots: Array[HousePlot] = []
	for row in 10:
		var z := -4.0 + row * 4.66
		for column in 30:
			var x := -67.6 + column * 4.45 + sin(row * 2.04) * 1.20
			var at := Vector3(x + rng.randf_range(-0.79, 0.79), 0, z + rng.randf_range(-0.82, 0.82))
			if absf(at.x - river_x(at.z)) < 5.1 or absf(at.x - (16.5 + at.z * 0.36)) < 2.5:
				continue
			if at.x > 54.5 + sin(at.z * 0.1) * 7.0 or (at.x > 12 and at.x < 52 and at.z < 5.4):
				continue
			if (row + column * 2) % 13 == 7:
				continue
			var plot := HousePlot.new()
			plot.position = Vector3(at.x, height_at(at.x, at.z) - 0.10, at.z)
			plot.width = rng.randf_range(2.26, 3.80)
			plot.depth = rng.randf_range(2.52, 3.92)
			plot.height = rng.randf_range(2.78, 5.28)
			plots.append(plot)
	return plots


func animate(time: float) -> void:
	_water.set_shader_parameter("shot_time", time)


func _hill(x: float, z: float, center: Vector2, size: Vector2, elevation: float) -> float:
	var shape := (Vector2(x, z) - center) / size
	return elevation * exp(-shape.length_squared() * 1.56)


func _mesh_land() -> void:
	var columns := 151
	var rows := 121
	var vertices := PackedVector3Array()
	vertices.resize(columns * rows)
	for row in rows:
		for col in columns:
			var x := -202.0 + col * 2.75
			var z := -198.0 + row * 2.75
			vertices[row * columns + col] = Vector3(x, height_at(x, z), z)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex in vertices:
		surface.add_vertex(vertex)
	for row in rows - 1:
		for col in columns - 1:
			var i := row * columns + col
			for index in [i, i + 1, i + columns, i + 1, i + columns + 1, i + columns]:
				surface.add_index(index)
	surface.generate_normals()
	var terrain := MeshInstance3D.new()
	terrain.name = "MountainAndValley"
	terrain.mesh = surface.commit()
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = TERRAIN
	terrain.material_override = material
	add_child(terrain)


func _mesh_river() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 24:
		var z := -11.0 + i * 3.75
		var next := z + 3.75
		var a := Vector3(river_x(z) - 3.7, 0.51, z)
		var b := Vector3(river_x(z) + 3.7, 0.51, z)
		var c := Vector3(river_x(next) - 3.7, 0.51, next)
		var d := Vector3(river_x(next) + 3.7, 0.51, next)
		for p in [a, b, c, b, d, c]:
			surface.add_vertex(p)
	surface.generate_normals()
	var river := MeshInstance3D.new()
	river.name = "ValleyRiver"
	river.mesh = surface.commit()
	_water = ShaderMaterial.new()
	_water.shader = SURFACE_WATER
	river.material_override = _water
	river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(river)
