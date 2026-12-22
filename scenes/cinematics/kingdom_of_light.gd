extends Node3D
## Real-time reconstruction of the reference: lantern, hillside keep, river city and foreground ruins.

const ARCHITECTURE := preload("res://scenes/cinematics/royal_kingdom_architecture.gd")
const LANDSCAPE := preload("res://scenes/cinematics/royal_kingdom_landscape.gd")
const SKY := preload("res://scenes/cinematics/royal_kingdom_sky.gdshader")
const MIST := preload("res://scenes/cinematics/night_mist.gdshader")
const LIGHT := preload("res://scenes/cinematics/night_lantern_light.gdshader")
const SHOT_DURATION := 11.0
const SECOND_LINE_START := 5.60
const CAMERA_TIMELINE_DURATION := 14.0
const OBSERVATORY_SCALE := Vector3(1.54, 1.45, 1.43)
const LANTERN := LANDSCAPE.SUMMIT + Vector3.UP * (11.0 * OBSERVATORY_SCALE.y)
const CAMERA_START := Vector3(-8, 56, 164)
const CAMERA_END := Vector3(10, 54, 134)

@onready var _land: Node3D = $Landscape
@onready var _camera: Camera3D = $Camera3D
var _craft := ARCHITECTURE.new()
var _sky: ShaderMaterial
var _fire: ShaderMaterial
var _haze: Array[ShaderMaterial] = []
var _rays: Array[ShaderMaterial] = []
var _halo: MeshInstance3D
var _started := 0


func _ready() -> void:
	$SummitObservatory.position = LANDSCAPE.SUMMIT
	$SummitObservatory.scale = OBSERVATORY_SCALE
	_fire = _craft.summit($SummitObservatory, Vector3.ZERO)
	_craft.palace($HillsideCastle, LANDSCAPE.CASTLE)
	_build_city()
	_build_infrastructure()
	_build_foreground()
	_build_atmosphere()
	_build_light()
	present_kingdom(0.0)
	_started = Time.get_ticks_msec()
	set_process(get_parent() == get_tree().root)


func _process(_delta: float) -> void:
	var elapsed := minf((Time.get_ticks_msec() - _started) * 0.001, SHOT_DURATION)
	present_kingdom(elapsed)
	if elapsed >= SHOT_DURATION:
		set_process(false)


func present_kingdom(time: float) -> void:
	var compression := smoothstep(SECOND_LINE_START, SHOT_DURATION, time)
	var camera_time := time + (CAMERA_TIMELINE_DURATION - SHOT_DURATION) * compression
	var dolly := smoothstep(0.0, CAMERA_TIMELINE_DURATION, camera_time)
	_camera.position = CAMERA_START.lerp(CAMERA_END, dolly)
	_camera.look_at(Vector3(1.5, 21.5, -1.5).lerp(Vector3(-5.8, 32., -13.5), dolly))
	_camera.fov = lerpf(41.5, 38., dolly)
	_sky.set_shader_parameter("shot_time", time)
	_fire.set_shader_parameter("shot_time", time)
	_land.animate(time)
	_halo.look_at(_camera.position)
	for fog in _haze:
		fog.set_shader_parameter("shot_time", time)
	for index in _rays.size():
		_rays[index].set_shader_parameter("shot_time", time)
		_rays[index].set_shader_parameter("strength", 1.07 + sin(time * 0.54 + index) * 0.09)


func _build_city() -> void:
	var plots: Array = _land.house_plots()
	for index in plots.size():
		var plot: LANDSCAPE.HousePlot = plots[index]
		_craft.house(plot.position, plot.width, plot.depth, plot.height, index)
	for at in [Vector2(-53, 4), Vector2(-41, 17), Vector2(-10, 12), Vector2(7, 25), Vector2(39, 19)]:
		var ground := Vector3(at.x, _land.height_at(at.x, at.y), at.y)
		_craft.gate_tower(ground, 6.4)
	$ValleyCity.set_meta("house_count", plots.size())
	_craft.mount($ValleyCity)


func _build_infrastructure() -> void:
	for section in 8:
		var x := -21.0 + section * 4.6
		var z := -14.0 + section * 2.65
		var y: float = _land.height_at(x, z)
		_craft.curtain(Vector3(x, y - 1.45, z), 5.45, 2.65, -atan2(2.65, 4.6))
		if section % 3 == 0:
			_craft.gate_tower(Vector3(x - 2.05, y - 1.32, z + 0.20), 2.85)
	for section in 20:
		var x := -44.5 + section * 5.06
		if absf(x - _land.river_x(37.6)) < 4.5:
			continue
		var y: float = _land.height_at(x, 43.5)
		_craft.curtain(Vector3(x, y - 0.43, 43.5), 5.12, 4.10)
		if section % 3 == 0:
			_craft.gate_tower(Vector3(x - 2.6, y - 0.33, 43.9), 5.05)
	for z: float in [7.7, 23.7, 36.1]:
		_craft.bridge(Vector3(_land.river_x(z), -2.9, z), 3, 4.1, 3.46, 1.93, 3.15)
	_craft.bridge(Vector3(57.0, -10.0, 38.7), 6, 5.10, 11.75, 3.48, 3.7)
	for x: float in [41.7, 72.3]:
		_craft.gate_tower(Vector3(x, 5.00, 38.7), 5.0)
	_craft.bridge(Vector3(60.4, 8.9, -2.1), 6, 4.85, 4.0, 2.26, 2.8)
	_craft.gate_tower(Vector3(75.1, 11.5, -2.1), 5.3)
	_craft.mount($BridgesAndRamparts)


func _build_foreground() -> void:
	var rune := Vector3(-33, 24, 79)
	_craft.foreground_ruins(rune)
	var rng := RandomNumberGenerator.new()
	rng.seed = 761
	for i in 122:
		var cluster: Vector2 = [Vector2(-63, 67), Vector2(55, 66), Vector2(-44, -14), Vector2(42, 3), Vector2(-30, 71)][i % 5]
		var x := cluster.x + rng.randf_range(-12.0, 12.0)
		var z := cluster.y + rng.randf_range(-11.0, 11.0)
		_craft.pine(Vector3(x, _land.height_at(x, z) - 0.30, z), rng.randf_range(2.65, 7.2), i)
	_craft.mount($Foreground)


func _build_atmosphere() -> void:
	_sky = ShaderMaterial.new()
	_sky.shader = SKY
	var sky := Sky.new()
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.sky_material = _sky
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("96a6b8")
	environment.ambient_light_energy = 0.40
	environment.ambient_light_sky_contribution = 0.0
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color("626373")
	environment.fog_density = 0.0024
	environment.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	for index in 4:
		var sheet := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(162 + index * 15, 116)
		sheet.name = "ValleyCloudBank"
		sheet.mesh = plane
		sheet.position = Vector3(12.0 + 13.4 * index, 7.0 + index * 8.8, -5.0 - index * 16.0)
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mist := ShaderMaterial.new()
		mist.shader = MIST
		mist.set_shader_parameter("sheet_weight", 0.81 - 0.08 * index)
		mist.set_shader_parameter("wind", Vector2(0.30 + index * 0.10, 0.07))
		sheet.material_override = mist
		add_child(sheet)
		_haze.append(mist)


func _build_light() -> void:
	var sky_fill := DirectionalLight3D.new()
	sky_fill.name = "CloudBreak"
	sky_fill.rotation_degrees = Vector3(-39, -27, 0)
	sky_fill.light_color = Color("e7ca9e")
	sky_fill.light_energy = 0.71
	sky_fill.shadow_enabled = true
	sky_fill.directional_shadow_max_distance = 185
	sky_fill.shadow_bias = 0.12
	sky_fill.shadow_normal_bias = 1.25
	add_child(sky_fill)

	var beacon := OmniLight3D.new()
	beacon.name = "SacredLanternLight"
	beacon.position = LANTERN
	beacon.light_color = Color("ffc075")
	beacon.light_energy = 14.2
	beacon.omni_range = 60.0
	beacon.omni_attenuation = 0.86
	add_child(beacon)
	_spot(LANDSCAPE.CASTLE + Vector3(0, 6, 7), 35.0, 43.0)
	_spot(Vector3(-4, 5, 24), 29.0, 33.0)
	var disc := QuadMesh.new()
	disc.size = Vector2(25.0, 25.0)
	_halo = MeshInstance3D.new()
	_halo.name = "LanternScattering"
	_halo.mesh = disc
	_halo.position = LANTERN + Vector3.BACK * 2.0
	add_child(_halo)
	_light_ink(_halo, true)
	for target in [
		[Vector3(31, 25, 4), 21.0], [Vector3(14, 5, 24), 19.0],
		[Vector3(-11, 5, 43), 18.0], [Vector3(-54, 0, 20), 12.0],
		[Vector3(55, 8, -18), 11.0]
	]:
		_ray(target[0], target[1])


func _spot(target: Vector3, angle: float, energy: float) -> void:
	var light := SpotLight3D.new()
	light.position = LANTERN
	light.light_color = Color("ffc27d")
	light.light_energy = energy
	light.spot_angle = angle
	light.spot_range = 142.0
	light.spot_attenuation = 0.74
	add_child(light)
	light.look_at(target)


func _ray(target: Vector3, span: float) -> void:
	var across := (target - LANTERN).cross(Vector3(0.05, 0.20, 1.0)).normalized()
	var vertices := [LANTERN - across * 0.32, LANTERN + across * 0.32,
		target - across * span * 0.5, target + across * span * 0.5]
	var uv := [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in [0, 2, 1, 1, 2, 3]:
		surface.set_uv(uv[i])
		surface.add_vertex(vertices[i])
	surface.generate_normals()
	var beam := MeshInstance3D.new()
	beam.name = "GoldenLightShaft"
	beam.mesh = surface.commit()
	add_child(beam)
	_light_ink(beam, false)


func _light_ink(view: MeshInstance3D, halo: bool) -> void:
	var ink := ShaderMaterial.new()
	ink.shader = LIGHT
	ink.set_shader_parameter("halo", halo)
	view.material_override = ink
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rays.append(ink)
