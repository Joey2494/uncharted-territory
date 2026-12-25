extends "res://scenes/dungeon/level04/observatory_castle_art_base.gd"
## The campaign observatory's shell and instrument during the blackout.

const DOME := preload("res://scenes/dungeon/level04/observatory_dome_art.gd")
const VALLEY := preload("res://scenes/cinematics/night_valley.gd")
const FIT := preload("res://scenes/dungeon/castle_stone_finish.gd")
const SKY := preload("res://scenes/cinematics/night_sky.gdshader")
const MIST := preload("res://scenes/cinematics/night_mist.gdshader")
const LIGHT := preload("res://scenes/cinematics/night_lantern_light.gdshader")
const CORE := preload("res://scenes/cinematics/night_lantern_core.gdshader")
const AMBER := Color("ffbc69")
const EMBER_OUT := 8.35
const NIGHT_CAMERA_START := Vector3(8.6, 10.9, 25.8)
const NIGHT_CAMERA_END := Vector3(17.0, 21.8, 47.5)
const NIGHT_TARGET_START := Vector3(7.5, 0.92, -1.2)

var lantern_power := 1.0
var _environment: Environment
var _sky: ShaderMaterial
var _cool_fill: DirectionalLight3D
var _lantern_light: OmniLight3D
var _valley_light: SpotLight3D
var _valley: Node3D
var _camera: Camera3D
var _core: MeshInstance3D
var _core_material: ShaderMaterial
var _origin: Vector3
var _halo: MeshInstance3D
var _beam_views: Array[MeshInstance3D] = []
var _mist_views: Array[MeshInstance3D] = []


func _ready() -> void:
	_setup_environment()
	_valley = VALLEY.new()
	_valley.name = "LowerKingdom"
	add_child(_valley)
	_build_observatory()
	_build_air()
	_camera = Camera3D.new()
	_camera.name = "PullbackCamera"
	_camera.fov = 45.0
	_camera.far = 255.0
	add_child(_camera)
	_camera.make_current()
	present_night(0.0, 0.0)


func present_night(time: float, atmosphere_time: float) -> void:
	lantern_power = _decay(time)
	var pullback := smoothstep(0.15, 12.90, time)
	_camera.position = NIGHT_CAMERA_START.lerp(NIGHT_CAMERA_END, pullback)+Vector3(-2.3,.82,0)*sin(PI*pullback)*preload("res://scenes/cinematics/camera_motion.gd").strength(_camera)
	_camera.look_at(NIGHT_TARGET_START.lerp(Vector3(10.0, -3.2, -2.7), pullback))
	_camera.fov = lerpf(41.5,46.,pullback)
	_present_lighting(atmosphere_time, time)


func _present_lighting(atmosphere_time: float, night_time: float) -> void:
	var darkness := smoothstep(2.6, 11.55, night_time)
	_environment.ambient_light_energy = lerpf(0.44, 0.235, darkness)
	_environment.fog_density = lerpf(0.007, 0.013, darkness)
	_environment.fog_light_color = Color("39434f").lerp(Color("243247"), darkness)
	_cool_fill.light_energy = lerpf(0.51, 0.30, darkness)
	_set_air(_sky, atmosphere_time, darkness)
	for mist in _mist_views:
		_set_air(mist.material_override, atmosphere_time, darkness)

	_lantern_light.light_energy = 16.6 * lantern_power
	_valley_light.light_energy = 6.5 * lantern_power
	_core_material.set_shader_parameter("power", lantern_power)
	_core_material.set_shader_parameter("shot_time", atmosphere_time)
	_core.visible = lantern_power > 0.001
	_core.scale = Vector3.ONE * lerpf(0.48, 1.19, clampf(lantern_power, 0.0, 1.0))
	_halo.look_at(_camera.position)
	_halo.scale = Vector3.ONE * lerpf(0.53, 1.0, clampf(lantern_power, 0.0, 1.0))
	_update_light(_halo, atmosphere_time, 1.0)
	var reach := lerpf(0.21, 1.0, 1.0 - smoothstep(3.1, EMBER_OUT, night_time))
	for beam in _beam_views:
		_update_light(beam, atmosphere_time, reach)
	_valley.dim(lantern_power, night_time)


func _decay(time: float) -> float:
	if time >= EMBER_OUT:
		return 0.0
	var charge := 1.0 - smoothstep(2.85, EMBER_OUT, time)
	var instability := 1.0
	for pulse: Vector3 in [
		Vector3(2.62, 0.17, -0.80), Vector3(3.10, 0.21, 0.60),
		Vector3(3.67, 0.21, -0.63), Vector3(4.39, 0.25, 0.37),
		Vector3(5.07, 0.28, -0.56), Vector3(5.84, 0.23, 0.45),
		Vector3(7.29, 0.24, 0.36)
	]:
		var distance := (time - pulse.x) / pulse.y
		instability += exp(-distance * distance) * pulse.z
	return charge * instability


func _set_air(material: ShaderMaterial, time: float, darkness: float) -> void:
	material.set_shader_parameter("shot_time", time)
	material.set_shader_parameter("darkness", darkness)
	material.set_shader_parameter("lantern", lantern_power * 0.80 + (1.0 - darkness) * 0.20)


func _update_light(view: MeshInstance3D, time: float, reach: float) -> void:
	view.visible = lantern_power > 0.001
	var ink: ShaderMaterial = view.material_override
	var local_weight: float = view.get_meta("light_weight", 1.0)
	ink.set_shader_parameter("strength", lantern_power * local_weight)
	ink.set_shader_parameter("reach", reach)
	ink.set_shader_parameter("shot_time", time)


func _setup_environment() -> void:
	_sky = ShaderMaterial.new()
	_sky.shader = SKY
	var overcast := Sky.new()
	overcast.process_mode = Sky.PROCESS_MODE_REALTIME
	overcast.radiance_size = Sky.RADIANCE_SIZE_64
	overcast.sky_material = _sky
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = overcast
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color("a4b2c4")
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_environment.fog_enabled = true
	_environment.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = _environment
	add_child(world)
	_cool_fill = DirectionalLight3D.new()
	_cool_fill.name = "SlateFill"
	_cool_fill.light_color = Color("a4b2c4")
	_cool_fill.rotation_degrees = Vector3(-42, 144, 0)
	_cool_fill.shadow_enabled = true
	_cool_fill.directional_shadow_max_distance = 82.0
	add_child(_cool_fill)


func _build_observatory() -> void:
	var dome := DOME.new()
	dome.name = "CampaignObservatoryShell"
	add_child(dome)
	dome._shell()
	dome._floor()
	dome._batch(dome)
	for panel: MeshInstance3D in dome.find_children("*", "MeshInstance3D", true, false):
		if panel.has_meta("observatory_background_surface"):
			panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED

	var instrument := Node3D.new()
	instrument.name = "SacredLantern"
	instrument.position.y = 0.15
	instrument.scale = Vector3.ONE * 1.50
	dome.add_child(instrument)
	dome._instrument(instrument)
	for view in instrument.get_children():
		if view is MeshInstance3D and view.mesh is SphereMesh:
			_core = view
			break
	_core.name = "AmberCore"
	_core_material = ShaderMaterial.new()
	_core_material.shader = CORE
	_core.material_override = _core_material
	_origin = _core.global_position
	dome._batch(instrument)

	var kit := FIT.new()
	var entrance := _scope(self, "SummitArcade")
	for side in [-1.0, 1.0]:
		for foot in [Vector3(side * 8.7, 2.23, 4.1), Vector3(side * 10.0, 2.23, 0)]:
			kit.fit(entrance, FIT.PILLAR, "StonePier", foot, Vector3(1.28, 4.46, 1.28))
		_rib(entrance, Vector3(side * 8.7, 4.38, 4.1), Vector3(side * 10.0, 4.38, 0), 1.52, 0.23, STONE)
	_rib(entrance, Vector3(-8.7, 4.38, 4.1), Vector3(8.7, 4.38, 4.1), 3.72, 0.27, STONE)
	_rib(entrance, Vector3(-8.7, 4.24, 4.24), Vector3(8.7, 4.24, 4.24), 3.59, 0.052, GOLD, true)
	_lantern_light = OmniLight3D.new()
	_lantern_light.name = "LanternLight"
	_lantern_light.position = _origin
	_lantern_light.light_color = AMBER
	_lantern_light.omni_range = 29.0
	_lantern_light.omni_attenuation = 1.16
	add_child(_lantern_light)
	_valley_light = SpotLight3D.new()
	_valley_light.name = "LanternValleyLight"
	_valley_light.position = _origin + Vector3.UP * 0.6
	_valley_light.light_color = AMBER
	_valley_light.spot_range = 58.0
	_valley_light.spot_attenuation = 0.90
	_valley_light.spot_angle = 32.0
	_valley_light.spot_angle_attenuation = 1.25
	add_child(_valley_light)
	_valley_light.look_at(Vector3(27.5, -12.5, -10.0))


func _build_air() -> void:
	for index in 3:
		var plane := PlaneMesh.new()
		plane.size = Vector2(120.0 + index * 18, 112.0)
		var fog := MeshInstance3D.new()
		fog.name = "CloudBank%d" % index
		fog.mesh = plane
		fog.position = Vector3(23.0 + index * 6.5, -12.8 + index * 4.2, -16.0 - index * 6.0)
		fog.material_override = ShaderMaterial.new()
		fog.material_override.shader = MIST
		fog.material_override.set_shader_parameter("wind", Vector2(0.31 + index * 0.14, 0.11 - index * 0.12))
		fog.material_override.set_shader_parameter("sheet_weight", 0.77 - index * 0.115)
		add_child(fog)
		_mist_views.append(fog)

	var quad := QuadMesh.new()
	quad.size = Vector2(7.5, 7.5)
	_halo = MeshInstance3D.new()
	_halo.name = "LanternHalo"
	_halo.mesh = quad
	_halo.material_override = ShaderMaterial.new()
	_halo.material_override.shader = LIGHT
	_halo.material_override.set_shader_parameter("halo", true)
	add_child(_halo)
	_halo.position = _origin + Vector3(0, 0, 0.76)

	for ray in [
		[Vector3(31.0, -10.8, -1.1), 7.8, 0.74],
		[Vector3(33.0, -8.8, -24.4), 8.9, 0.65],
		[Vector3(23.0, -12.0, 4.1), 5.4, 0.84],
		[Vector3(-22.0, -12.0, 11.5), 6.5, 0.53]
	]:
		_add_beam(ray[0], ray[1], ray[2])


func _add_beam(tip: Vector3, width: float, weight: float) -> void:
	var sideways := (tip - _origin).cross(Vector3(0.16, 0.20, 1.0)).normalized()
	var corners := [_origin - sideways * 0.20, _origin + sideways * 0.20,
		tip - sideways * width * 0.5, tip + sideways * width * 0.5]
	var mapping := [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in [0, 2, 1, 1, 2, 3]:
		surface.set_uv(mapping[index])
		surface.add_vertex(corners[index])
	surface.generate_normals()
	var view := MeshInstance3D.new()
	view.name = "LaneOfLight"
	view.mesh = surface.commit()
	var ink := ShaderMaterial.new()
	ink.shader = LIGHT
	view.material_override = ink
	view.set_meta("light_weight", weight)
	add_child(view)
	_beam_views.append(view)
