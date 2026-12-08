extends Node3D
## The village's lamp tower, with the lens assembly and fuel bench inside its stone shell.

const MESHES := preload("res://scenes/cinematics/royal_kingdom_meshes.gd")
const CORE := preload("res://scenes/cinematics/night_lantern_core.gdshader")
const FUEL_REST := Vector3(-0.30, 0.92, -1.06)

@onready var lens: Node3D = $RotatingLens
@onready var _keeper: Node3D = $EmberKeeper
@onready var _extra: Node3D = $Fittings
var _parts := MESHES.new()
var _pinion: Node3D
var _checked_fuel: Node3D
var _wick: ShaderMaterial
var _light: OmniLight3D


func _ready() -> void:
	_parts.weathered(&"basalt", Color("373838"), 0.48, 0.82)
	_parts.weathered(&"stone", Color("494640"), 0.45, 0.70)
	_parts.weathered(&"trim", Color("655849"), 0.0, 0.69)
	_parts.weathered(&"brass", Color("836740"), 0.0, 0.77, 0.65)
	_parts.weathered(&"iron", Color("4c463a"), 0.0, 0.59, 0.47)
	_parts.stone(&"oak", Color("4c392b"), 0.75)
	_parts.solid(&"coal", Color("383330"))
	_parts.solid(&"gold_glass", Color("c08043"), 0.12, 0.43)
	_shell()
	_machine()
	_workbench()
	light_at(self, Vector3(1.35, 2.31, 1.25), Color("e2a46c"), 1.08, 5.5)
	light_at(self, Vector3(-1.0, 3.2, 2.6), Color("9cacc6"), 0.71, 6.8)


func _shell() -> void:
	const RADIUS := 4.01
	for i in 16:
		var a := TAU * i / 16.0
		var axis := Vector3(sin(a), 0, cos(a))
		var rotation := Vector3(0, a, 0)
		if i not in [0, 1, 15]:
			_parts.box(axis * RADIUS + Vector3.UP * 2.64, Vector3(1.72, 5.8, 0.64), &"basalt", rotation)
		_parts.box(axis * RADIUS + Vector3.UP * 4.99, Vector3(1.80, 0.70, 0.75), &"stone", rotation)
		_parts.box(axis * (RADIUS - 0.29) + Vector3.UP * 5.46, Vector3(1.84, 0.23, 0.89), &"trim", rotation)
		if i % 4 == 2:
			_parts.box(axis * (RADIUS + 0.26) + Vector3.UP * 2.4, Vector3(0.43, 5.2, 0.62), &"stone", rotation)
		_parts.box(axis * (RADIUS - 0.70) + Vector3.UP * 6.36, Vector3(0.45, 1.55, 0.38), &"basalt", rotation)
		if i % 3 == 0:
			_parts.box(axis * (RADIUS - 0.68) + Vector3.UP * 6.50, Vector3(0.60, 0.65, 0.08), &"gold_glass", rotation)
	_parts.cone(Vector3.DOWN * 1.1, 4.33, 4.23, 1.08, &"basalt", 16)
	_parts.cone(Vector3.UP * 7.12, 3.86, 0.20, 2.6, &"iron", 16)
	_parts.rod(Vector3.UP * 9.67, Vector3.UP * 10.13, 0.071, &"brass")
	_parts.arch(Vector3(0, -0.02, 3.95), 1.23, 2.61, 1.27, 0.32, 0.91, &"stone", true)
	_parts.arch(Vector3(0, -0.02, 4.42), 1.29, 2.62, 1.29, 0.15, 0.17, &"trim", true)
	for side: float in [-1, 1]:
		_parts.box(Vector3(side * 1.80, 1.76, 3.76), Vector3(0.67, 3.58, 0.70), &"basalt")
		_parts.box(Vector3(side * 1.57, 2.72, 4.41), Vector3(0.18, 0.44, 0.12), &"brass")
	for step in 3:
		_parts.box(Vector3(0, -0.14 - step * 0.14, 4.19 + step * 0.30), Vector3(3.05, 0.25, 0.59), &"stone")
	for row in range(-4, 5):
		for column in range(-4, 5):
			var x := column * 0.91 + (row % 2) * 0.17
			var z := row * 0.91
			if Vector2(x, z).length() < 3.97:
				_parts.box(Vector3(x, 0.0, z), Vector3(0.86, 0.13, 0.87), &"stone", Vector3(0, sin(row + column) * 0.018, 0))
	_parts.mount(self)


func _machine() -> void:
	const BASE := Vector3(-1.63, 0.0, -0.91)
	_parts.cone(BASE, 0.87, 0.82, 0.26, &"stone", 12)
	_parts.cone(BASE + Vector3.UP * 0.26, 0.70, 0.60, 0.63, &"iron", 12)
	_parts.cone(BASE + Vector3.UP * 0.83, 0.73, 0.73, 0.17, &"brass", 14)
	_parts.cone(BASE + Vector3.UP * 1.0, 0.49, 0.42, 0.21, &"iron", 12)
	for index in 5:
		var angle := TAU * index / 5.0
		var axis := Vector3(cos(angle), 0, sin(angle))
		_parts.rod(BASE + axis * 0.50 + Vector3.UP * 0.93, BASE + axis * 0.32 + Vector3.UP * 2.59, 0.041, &"iron")
	_parts.cone(BASE + Vector3.UP * 2.58, 0.40, 0.32, 0.15, &"brass")
	_parts.rod(BASE + Vector3.UP * 2.72, BASE + Vector3.UP * 4.65, 0.069, &"iron")
	_parts.mount(_extra)
	lens.position = BASE + Vector3.UP * 1.18
	_parts.cone(Vector3.ZERO, 0.65, 0.65, 0.13, &"brass", 18)
	_parts.cone(Vector3.UP * 1.26, 0.52, 0.42, 0.12, &"brass", 16)
	for index in 12:
		var angle := TAU * index / 12.0
		var axis := Vector3(sin(angle), 0, cos(angle))
		_parts.rod(axis * 0.60 + Vector3.UP * 0.13, axis * 0.48 + Vector3.UP * 1.32, 0.025, &"brass")
		if index % 3 == 1:
			_parts.box(axis * 0.51 + Vector3.UP * 0.71, Vector3(0.28, 0.69, 0.062), &"gold_glass", Vector3(0, angle, 0))
		_parts.box(axis * 0.69 + Vector3.UP * 0.041, Vector3(0.15, 0.11, 0.143), &"brass", Vector3(0, angle, 0))
	_parts.mount(lens)
	_pinion = Node3D.new()
	_pinion.name = "DrivePinion"
	_pinion.position = BASE + Vector3(0.65, 0.54, 0.54)
	add_child(_pinion)
	for index in 12:
		var angle := TAU * index / 12.0
		var axis := Vector3(sin(angle), cos(angle), 0)
		_parts.rod(axis * 0.13, axis * 0.37, 0.044, &"iron")
		_parts.box(axis * 0.40, Vector3(0.075, 0.092, 0.15), &"brass", Vector3(0, 0, -angle))
	_parts.rod(Vector3(0, 0, -0.17), Vector3(0, 0, 0.22), 0.093, &"brass")
	_parts.mount(_pinion)
	var wick_shape := SphereMesh.new()
	wick_shape.radius = 0.10
	wick_shape.height = 0.40
	var fire := MeshInstance3D.new()
	fire.name = "LanternWick"
	fire.mesh = wick_shape
	fire.position = BASE + Vector3.UP * 1.85
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wick = ShaderMaterial.new()
	_wick.shader = CORE
	_wick.set_shader_parameter("power", 0.58)
	fire.material_override = _wick
	add_child(fire)
	_light = light_at(self, BASE + Vector3(0.15, 1.83, 0.20), Color("ffd091"), 1.62, 7.0)


func _workbench() -> void:
	var seat := Vector3(0.57, 0.0, -1.28)
	for side: float in [-1, 1]:
		_parts.box(seat + Vector3(side * 0.58, 0.22, -0.17), Vector3(0.35, 0.44, 0.56), &"basalt")
	_parts.box(seat + Vector3(0, 0.48, -0.17), Vector3(1.50, 0.15, 0.55), &"trim")
	var fuel := Vector3(-0.45, 0.0, -0.96)
	_parts.box(fuel + Vector3.UP * 0.38, Vector3(0.56, 0.76, 0.53), &"oak")
	_parts.box(fuel + Vector3.UP * 0.78, Vector3(0.67, 0.17, 0.59), &"iron")
	for side: float in [-1.0, 1.0]:
		_parts.box(fuel + Vector3(side * 0.31, 0.89, 0), Vector3(0.061, 0.076, 0.60), &"brass")
		_parts.box(fuel + Vector3(0, 0.89, side * 0.27), Vector3(0.58, 0.076, 0.060), &"brass")
	for index in 2:
		_parts.wedge(fuel + Vector3(-0.18 + index * 0.15, 0.92, sin(index * 2) * 0.13),
			Vector3(0.14, 0.10, 0.15), &"coal", Vector3(0.41, index * 1.11, -0.18))
	for i in 4:
		var x := -2.35 + i * 0.70
		_parts.box(Vector3(x, 0.39, -2.56), Vector3(0.57, 0.76, 0.52), &"oak")
		_parts.box(Vector3(x, 0.77, -2.56), Vector3(0.59, 0.095, 0.58), &"iron")
	_parts.mount(self)
	_checked_fuel = Node3D.new()
	_checked_fuel.name = "RemainingFuel"
	_checked_fuel.position = FUEL_REST
	add_child(_checked_fuel)
	_parts.wedge(Vector3.ZERO, Vector3(0.16, 0.12, 0.17), &"coal", Vector3(0.24, 0.78, -0.31))
	_parts.mount(_checked_fuel)


func present(time: float, offer: float, speaking: float) -> Vector3:
	lens.rotation.y = time * 0.36
	_pinion.rotation.z = -time * 1.20
	_wick.set_shader_parameter("shot_time", time)
	_light.light_energy = 1.59 + sin(time * 6.7) * 0.085
	_keeper.rotation.y = lerpf(-0.37, 1.16, offer)
	var hand: Vector3 = _keeper.tend_lamp(time, offer, speaking)
	var inspection := smoothstep(4.83, 5.64, time) * (1.0 - smoothstep(6.45, 7.36, time))
	_checked_fuel.position = FUEL_REST.lerp(to_local(hand) + Vector3(0.03, 0.015, -0.043), inspection)
	_checked_fuel.rotation = Vector3(0.12, inspection * 0.67, inspection * 0.19)
	return hand


static func light_at(parent: Node3D, at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.15
	parent.add_child(light)
	return light
