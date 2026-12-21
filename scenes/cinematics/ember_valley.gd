extends Node3D
## The pass and village share one terrain surface and a winding approach road.

const TERRAIN := preload("res://scenes/cinematics/royal_kingdom_terrain.gdshader")
const PLAZA_HEIGHT := 3.25
const TOWER_SITE := Vector2(-0.72, -13.25)

var firebearer_route := false
var wide_tracking_shot := false
var _noise := FastNoiseLite.new()


func _ready() -> void:
	_noise.seed = 634
	_noise.frequency = 0.080
	_noise.fractal_octaves = 4
	_build_ground()


func road_x(z: float) -> float:
	return -17.0 * smoothstep(38.0, 112.0, z) + 1.45 * sin(z * 0.092)


func north_path_x(z: float) -> float:
	var village_bend := (1.0 - smoothstep(-48.0, -25.2, z)) * 3.14
	var ridge_bend := 4.0 * smoothstep(46.0, 57.0, -z) - 2.4 * smoothstep(57.0, 66.0, -z)
	return -0.92 + village_bend + ridge_bend


func height_at(x: float, z: float) -> float:
	var n := _noise.get_noise_2d(x, z)
	var height := 2.42 + n * 1.74 + 0.63 * cos(z * 0.041)
	height += _ridge(x, z, Vector2(-26, 88), Vector2(14, 23), 20.2)
	height += _ridge(x, z, Vector2(15, 85), Vector2(18, 27), 29.0)
	height += _ridge(x, z, Vector2(-28, 41), Vector2(21, 30), 27.0)
	height += _ridge(x, z, Vector2(29, 32), Vector2(15, 26), 22.0)
	height += _ridge(x, z, Vector2(-19, -6), Vector2(14, 24), 17.8)
	height += _ridge(x, z, Vector2(19, -17), Vector2(19, 25), 24.0)
	height += _ridge(x, z, Vector2(-49, -31), Vector2(31, 25), 41.0)
	height += _ridge(x, z, Vector2(48, -54), Vector2(35, 19), 44.0)
	height += _ridge(x, z, Vector2(-11, -49), Vector2(22, 20), 29.0)
	var flank := smoothstep(4.0, 21.0, absf(x - road_x(z)))
	height += pow(absf(n), 1.4) * 5.0 * flank
	var floor_height := PLAZA_HEIGHT - smoothstep(8.0, 96.0, z) * 1.25
	floor_height += smoothstep(-26.0, -8.0, z) * 0.15
	var road_bed := (1.0 - smoothstep(2.65, 10.0, absf(x - road_x(z)))) * smoothstep(-24.0, -12.0, z)
	height = lerpf(height, floor_height, road_bed)
	var plaza := (1.0 - smoothstep(2.8, 6.2, absf(x))) * (1.0 - smoothstep(2.7, 7.0, absf(z)))
	height = lerpf(height, PLAZA_HEIGHT, plaza)
	if firebearer_route:
		height += _ridge(x, z, Vector2(-30, -82), Vector2(23, 17), 31.0)
		height += _ridge(x, z, Vector2(27, -83), Vector2(23, 18), 27.0)
		var tower := 1.0 - smoothstep(4.4, 5.8, Vector2(x, z).distance_to(TOWER_SITE))
		height = lerpf(height, 3.72, tower)
		var offset:=absf(x-north_path_x(z))
		var path_width := 1.0 - (smoothstep(2.85,7.35,offset) if wide_tracking_shot else smoothstep(2.05,5.85,offset))
		var path_length := smoothstep(18.0, 25.0, -z)
		var ascent := 4.12 + maxf(-z - 23.0, 0.0) * 0.103
		height = lerpf(height, ascent, path_width * path_length)
	return height


func _ridge(x: float, z: float, center: Vector2, size: Vector2, elevation: float) -> float:
	var distance := (Vector2(x, z) - center) / size
	return elevation * exp(-distance.length_squared() * 1.88)


func _build_ground() -> void:
	const COLUMNS := 151
	const ROWS := 164
	const SPACING := 1.38
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in ROWS:
		var z := -86.8 + row * SPACING
		for column in COLUMNS:
			var x := -103.0 + column * SPACING
			surface.add_vertex(Vector3(x, height_at(x, z), z))
	for row in ROWS - 1:
		for column in COLUMNS - 1:
			var index := row * COLUMNS + column
			for corner in [index, index + 1, index + COLUMNS, index + 1, index + COLUMNS + 1, index + COLUMNS]:
				surface.add_index(corner)
	surface.generate_normals()
	var land := MeshInstance3D.new()
	land.name = "MountainPass"
	land.mesh = surface.commit()
	var ink := ShaderMaterial.new()
	ink.shader = TERRAIN
	land.material_override = ink
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(land)
