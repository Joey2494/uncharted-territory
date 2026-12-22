extends "res://scenes/dungeon/level04/observatory_castle_art_base.gd"
## A tall, axial summit sanctuary assembled from the campaign's stone and brass kit.

const FIT := preload("res://scenes/dungeon/castle_stone_finish.gd")
const FLAGSTONE := preload("res://assets/dungeon/almsyone/SM_Floor_Stone.glb")
const CORE := preload("res://scenes/cinematics/night_lantern_core.gdshader")
const VEGETATION := preload("res://scenes/cinematics/kingdom_vegetation.gd")
const LAMP_CENTER := Vector3(0, 9.15, 1.3)
const LIMESTONE := Color("c4b593")
const STEP_STONE := Color("a28e6f")

var _kit := FIT.new()
var _flame: ShaderMaterial


func _ready() -> void:
	_kit.visuals.stone_brightness = 0.76
	_build_terrace()
	_build_nave()
	_build_lantern()


func kindle(time: float, energy: float) -> void:
	_flame.set_shader_parameter("shot_time", time)
	_flame.set_shader_parameter("power", energy)


func _build_terrace() -> void:
	var platform := _scope(self, "SteppedSummitCourt")
	_box(platform, Vector3(0, -0.2, 1), Vector3(19, 2.3, 26), STEP_STONE)
	_box(platform, Vector3(0, 1.15, 0.4), Vector3(15.5, 1.12, 23.8), LIMESTONE)
	for row in range(-4, 5):
		for column in range(-2, 3):
			_kit.fit(platform, FLAGSTONE, "CourtFlagstone", Vector3(column * 2.95, 1.78, row * 2.58),
				Vector3(2.92, 0.20, 2.55))
	for step in 6:
		_box(platform, Vector3(0, 1.54 - step * 0.58, 12.0 + step * 1.55), Vector3(8.6 + step * 1.35, 0.66, 2.13), LIMESTONE)
	_box(platform, Vector3(0, -3.67, 16.2), Vector3(12.2, 4.01, 12.5), STEP_STONE)
	_kit.fit(platform, FLAGSTONE, "TrailheadLanding", Vector3(0, -1.75, 21.85), Vector3(16.5, 0.38, 3.2))
	for side in [-1.0, 1.0]:
		_box(platform, Vector3(side * 8.12, 0.65, 2.9), Vector3(1.14, 1.5, 20.4), STEP_STONE)
		for z in [0.7, 5.8, 10.1]:
			_kit.fit(platform, FIT.PILLAR, "ParapetPier", Vector3(side * 8.10, 2.09, z), Vector3(1.30, 2.96, 1.30))
			_box(platform, Vector3(side * 8.10, 3.76, z), Vector3(1.65, 0.32, 1.55), LIMESTONE)
		_box(platform, Vector3(side * 6.66, 1.97, 8.75), Vector3(1.18, 0.42, 2.75), STEP_STONE)
	var courtyard_trees: Array[Vector4] = [Vector4(-6.66, 2.16, 8.75, 0.75), Vector4(6.66, 2.16, 8.75, 0.75)]
	VEGETATION.plant(platform, courtyard_trees)
	_batch(platform)


func _build_nave() -> void:
	var nave := _scope(self, "GothicLanternNave")
	for z in [-7.4, 0.1, 7.6]:
		for side in [-1.0, 1.0]:
			var x: float = side * 5.7
			_kit.fit(nave, FIT.PILLAR, "ClusteredColumn", Vector3(x, 6.42, z), Vector3(1.38, 9.14, 1.55))
			_box(nave, Vector3(x, 2.14, z), Vector3(2.34, 0.47, 1.95), DARK)
			_box(nave, Vector3(x, 10.87, z), Vector3(2.03, 0.42, 2.02), STONE)
		_rib(nave, Vector3(-5.7, 11.03, z), Vector3(5.7, 11.03, z), 6.48, 0.41, LIMESTONE)
		_rib(nave, Vector3(-5.7, 10.73, z + 0.23), Vector3(5.7, 10.73, z + 0.23), 6.30, 0.093, GOLD, true)
	for side in [-1.0, 1.0]:
		var x: float = side * 5.7
		_rib(nave, Vector3(x, 10.95, -7.4), Vector3(x, 10.95, 0.1), 3.48, 0.30, LIMESTONE)
		_rib(nave, Vector3(x, 10.95, 0.1), Vector3(x, 10.95, 7.6), 3.48, 0.30, LIMESTONE)
		for z in [-7.4, 7.6]:
			var spire := CylinderMesh.new()
			spire.top_radius = 0.04
			spire.bottom_radius = 0.97
			spire.height = 4.05
			spire.radial_segments = 6
			_mesh(nave, spire, Vector3(x, 13.15, z), DARK)
			_rod(nave, Vector3(x, 15.16, z), Vector3(x, 16.12, z), 0.072, GOLD)
	_kit.fit(nave, FIT.WALL, "ApsidalMasonry", Vector3(0, 5.6, -9.2), Vector3(11.3, 7.4, 1.17))
	for x in [-3.4, 0, 3.4]:
		_box(nave, Vector3(x, 7.75, -8.55), Vector3(0.58, 2.44, 0.14), BRASS, true)
		_rib(nave, Vector3(x - 0.69, 8.68, -8.46), Vector3(x + 0.69, 8.68, -8.46), 1.12, 0.12, PALE)
	for child: MeshInstance3D in nave.find_children("*", "MeshInstance3D", true, false):
		child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _build_lantern() -> void:
	var lamp := _scope(self, "CrownedSacredLantern", LAMP_CENTER)
	_box(lamp, Vector3(0, -5.43, 0), Vector3(4.72, 2.14, 4.31), STONE)
	_box(lamp, Vector3(0, -4.17, 0), Vector3(5.08, 0.44, 4.74), DARK, true)
	_ring(lamp, Vector3(0, -3.8, 0), 2.78, 0.16, GOLD)
	_ring(lamp, Vector3(0, 2.57, 0), 1.51, 0.11, BRASS)
	for index in 8:
		var angle := TAU * index / 8.0
		var outward := Vector3(cos(angle), 0.0, sin(angle))
		var last := outward * 2.72 + Vector3.DOWN * 3.78
		for segment in range(1, 9):
			var unit := float(segment) / 8.0
			var radius := lerpf(2.72, 1.48, unit) + sin(unit * PI) * 0.91
			var next := outward * radius + Vector3.UP * lerpf(-3.78, 2.55, unit)
			_rod(lamp, last, next, 0.075, GOLD)
			last = next
	for tilt in [Vector3(0.24, 0.0, 0.13), Vector3(1.16, 0.51, -0.24)]:
		var ring := _ring(lamp, Vector3.ZERO, 3.18, 0.06, BRASS)
		ring.rotation = tilt
	var flame := SphereMesh.new()
	flame.radius = 1.46
	flame.height = 3.25
	var core := _mesh(lamp, flame, Vector3.ZERO, GOLD)
	core.name = "LivingFlame"
	_flame = ShaderMaterial.new()
	_flame.shader = CORE
	core.material_override = _flame
	_batch(lamp)
