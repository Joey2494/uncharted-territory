extends Node3D
## The approach through the mountain pass ends on the keeper and the last lamp.

const VALLEY := preload("res://scenes/cinematics/ember_valley.gd")
const TOWN := preload("res://scenes/cinematics/ember_town_set.gd")
const MESHES := preload("res://scenes/cinematics/royal_kingdom_meshes.gd")
const SKY := preload("res://scenes/cinematics/night_sky.gdshader")
const MIST := preload("res://scenes/cinematics/night_mist.gdshader")
const CORE := preload("res://scenes/cinematics/night_lantern_core.gdshader")

const DURATION := 19.0
const SQUARE_EYE := Vector3(-1.52, 5.83, 8.05)
const SQUARE_TARGET := Vector3(0.08, 4.38, 0.11)
const SQUARE_FOV := 41.0
const MARKS: Array[float] = [0.0, 4.8, 8.9, 12.1, 15.2, 17.65]
const EYES: Array[Vector3] = [
	Vector3(-13.2, 24.8, 108.0), Vector3(-2.3, 19.6, 72.0), Vector3(-1.2, 11.4, 39.1),
	Vector3(0.75, 7.13, 20.3), Vector3(-0.55, 5.95, 10.10), SQUARE_EYE
]
const TARGETS: Array[Vector3] = [
	Vector3(-2.1, 9.7, 23.0), Vector3(.65, 7.7, 10.0), Vector3(0.55, 5.80, 8.0),
	Vector3(0.46, 5.30, -1.5), Vector3(0.18, 4.56, 0.12), SQUARE_TARGET
]

@export var firebearer_route := false

@onready var _land: VALLEY = $Valley
@onready var _camera: Camera3D = $Camera3D
@onready var _keeper: Node3D = $TownSquare/EmberKeeper
@onready var _lamp: Node3D = $TownSquare/LastLamp
var _sky: ShaderMaterial
var _environment: Environment
var _mist: Array[ShaderMaterial] = []
var _light: OmniLight3D
var _fire: ShaderMaterial
var _flame: MeshInstance3D
var _sparks: Array[MeshInstance3D] = []
var _started := 0


func _enter_tree() -> void:
	$Valley.firebearer_route = firebearer_route


func _ready() -> void:
	TOWN.new().build(_land, $HillsideHouses, $WalledApproach, $TownSquare)
	_build_lamp()
	_build_air()
	if not firebearer_route:
		var lighting:=preload("res://scenes/dungeon/level07/balance_lighting.gd")
		for source in $HillsideHouses.get_children():
			if source is OmniLight3D:
				var aureole:=lighting.glow(source,3.35,Color("ffa65e"),.4)
				aureole.material_override.set_shader_parameter("strength",.49)
				source.light_energy=1.1
		var glow:=lighting.glow(_lamp,1.72,Color("ffb35a"),.32)
		glow.position=_light.position
		glow.material_override.set_shader_parameter("strength",.47)
	present_embers(0.0)
	_started = Time.get_ticks_msec()
	set_process(get_parent() == get_tree().root)


func _process(_delta: float) -> void:
	var time := minf((Time.get_ticks_msec() - _started) * 0.001, DURATION)
	present_embers(time)
	if time >= DURATION:
		set_process(false)


func present_embers(time: float, speaking := 0.0) -> void:
	_camera.position = _route(EYES, time)
	_camera.look_at(_route(TARGETS, time))
	_camera.fov = lerpf(46.0, SQUARE_FOV, smoothstep(7.5, MARKS[-1], time))
	_environment.fog_density = lerpf(0.0079, 0.0063, smoothstep(5.0, 16.0, time))
	_sky.set_shader_parameter("shot_time", time * 0.67)
	for material in _mist:
		material.set_shader_parameter("shot_time", time)
	var flicker := sin(time * 6.2) * 0.08 + sin(time * 13.7) * 0.037
	_fire.set_shader_parameter("power", 0.55 + flicker * 0.62)
	_fire.set_shader_parameter("shot_time", time)
	_light.light_energy = (1.22 if firebearer_route else 1.57) + flicker
	_flame.scale = Vector3(1.0 - flicker * 0.64, 1.0 + flicker * 1.7, 1.0 - flicker * 0.64)
	for index in _sparks.size():
		var drift := fposmod(time * (0.33 + index * 0.021) + index * 0.31, 1.0)
		var angle := time * (1.64 + index * 0.11) + index * 2.26
		var mote := _sparks[index]
		mote.position = Vector3(cos(angle) * drift * 0.24, 0.37 + drift * 0.55, sin(angle) * drift * 0.18)
		mote.scale = Vector3.ONE * (sin(drift * PI) * 0.74 + 0.06)
	_keeper.present(time, speaking)
	if not firebearer_route:
		_environment.ambient_light_energy=lerpf(.57,.39,smoothstep(4.,15.,time))
		get_node("ColdNight").light_energy=lerpf(.66,.48,smoothstep(4.,14.,time))
		for bank in _mist: bank.set_shader_parameter("sheet_weight",.21-.09*smoothstep(4.,13.,time))


func _route(points: Array[Vector3], time: float) -> Vector3:
	var section := 0
	while section < MARKS.size() - 2 and time >= MARKS[section + 1]:
		section += 1
	var before := maxi(0, section - 1)
	var after := mini(section + 2, MARKS.size() - 1)
	var span := MARKS[section + 1] - MARKS[section]
	var weight := clampf((time - MARKS[section]) / span, 0.0, 1.0)
	return points[section].cubic_interpolate_in_time(points[section + 1], points[before], points[after], weight,
		span, MARKS[before] - MARKS[section], MARKS[after] - MARKS[section])


func _build_lamp() -> void:
	var brass := MESHES.new()
	brass.weathered(&"dark_bronze", Color("7f633b"), 0.0, 0.78, 0.65)
	brass.weathered(&"edge", Color("a57b46"), 0.0, 0.48, 0.56)
	brass.solid(&"wick", Color("382415"))
	brass.cone(Vector3.ZERO, 0.294, 0.27, 0.083, &"dark_bronze")
	brass.cone(Vector3.UP * 0.079, 0.275, 0.192, 0.10, &"edge")
	brass.cone(Vector3.UP * 0.176, 0.161, 0.183, 0.049, &"dark_bronze")
	brass.rod(Vector3.UP * 0.225, Vector3.UP * 0.323, 0.033, &"wick", 5)
	for i in 8:
		var angle := TAU * i / 8.0 + PI / 8.0
		var step := Vector3(cos(angle), 0, sin(angle))
		for j in 4:
			var a := j / 4.0
			var b := (j + 1) / 4.0
			var p := step * (0.195 + sin(a * PI) * 0.073 - a * 0.081) + Vector3.UP * lerpf(0.18, 0.76, a)
			var q := step * (0.195 + sin(b * PI) * 0.073 - b * 0.081) + Vector3.UP * lerpf(0.18, 0.76, b)
			brass.rod(p, q, 0.018, &"edge")
	brass.cone(Vector3.UP * 0.731, 0.163, 0.095, 0.069, &"dark_bronze")
	for i in 16:
		var a := TAU * i / 16.0
		var b := TAU * (i + 1) / 16.0
		brass.rod(Vector3(cos(a) * 0.096, 0.873 + sin(a) * 0.096, 0),
			Vector3(cos(b) * 0.096, 0.873 + sin(b) * 0.096, 0), 0.013, &"edge")
	brass.mount(_lamp)
	var shape := SphereMesh.new()
	shape.radius = 0.085
	shape.height = 0.275
	shape.radial_segments = 12
	shape.rings = 8
	_flame = MeshInstance3D.new()
	_flame.name = "LastEmberFlame"
	_flame.mesh = shape
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fire = ShaderMaterial.new()
	_fire.shader = CORE
	_flame.material_override = _fire
	_lamp.add_child(_flame)
	_flame.position = Vector3.UP * 0.388
	_light = OmniLight3D.new()
	_light.name = "LastEmberLight"
	_light.light_color = Color("ffc27e")
	_light.omni_range = 5.3
	_light.omni_attenuation = 1.31
	_lamp.add_child(_light)
	_light.position = Vector3(0.02, 0.38, 0.15)
	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.010
	spark_mesh.height = 0.019
	spark_mesh.radial_segments = 6
	spark_mesh.rings = 3
	var spark_ink := StandardMaterial3D.new()
	spark_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_ink.albedo_color = Color("d99850")
	for i in 5:
		var mote := MeshInstance3D.new()
		mote.mesh = spark_mesh
		mote.material_override = spark_ink
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lamp.add_child(mote)
		_sparks.append(mote)


func _build_air() -> void:
	_sky = ShaderMaterial.new()
	_sky.shader = SKY
	_sky.set_shader_parameter("darkness", 0.49)
	_sky.set_shader_parameter("lantern", 0.0)
	var overcast := Sky.new()
	overcast.sky_material = _sky
	overcast.process_mode = Sky.PROCESS_MODE_REALTIME
	overcast.radiance_size = Sky.RADIANCE_SIZE_64
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = overcast
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color("97a7bb")
	_environment.ambient_light_sky_contribution = 0.0
	_environment.ambient_light_energy = 0.34
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_environment.fog_enabled = true
	_environment.fog_light_color = Color("27313d")
	_environment.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = _environment
	add_child(world)
	var moon := DirectionalLight3D.new()
	moon.name = "ColdNight"
	moon.light_color = Color("a2b4c8")
	moon.light_energy = 0.43
	moon.rotation_degrees = Vector3(-39, -47, 0)
	moon.shadow_enabled = true
	moon.shadow_normal_bias = 0.78
	moon.directional_shadow_max_distance = 94.0
	add_child(moon)
	_fog_bank(Vector3(-1, 11.0, 38), Vector2(78, 66), 0.44)
	_fog_bank(Vector3(4, 6.9, 24), Vector2(63, 63), 0.49)
	_fog_bank(Vector3(-12, 4.25, 62), Vector2(58, 61), 0.54)


func _fog_bank(at: Vector3, size: Vector2, opacity: float) -> void:
	var bank := MeshInstance3D.new()
	bank.name = "ValleyMist"
	var surface := PlaneMesh.new()
	surface.size = size
	bank.mesh = surface
	bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink := ShaderMaterial.new()
	ink.shader = MIST
	ink.set_shader_parameter("sheet_weight", opacity)
	ink.set_shader_parameter("darkness", 0.58)
	ink.set_shader_parameter("lantern", 0.0)
	ink.set_shader_parameter("wind", Vector2(0.25 + _mist.size() * 0.10, -0.09))
	bank.material_override = ink
	add_child(bank, true)
	bank.position = at
	_mist.append(ink)
