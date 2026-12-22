extends Node3D
## A continuous descent from the extinguished observatory into the old market.

const LANDSCAPE := preload("res://scenes/cinematics/royal_kingdom_landscape.gd")
const ORIGINAL := preload("res://scenes/cinematics/kingdom_of_light.gd")
const ARCHITECTURE := preload("res://scenes/cinematics/royal_kingdom_architecture.gd")
const DETAILS := preload("res://scenes/cinematics/ruined_kingdom_details.gd")
const SKY := preload("res://scenes/cinematics/night_sky.gdshader")
const MIST := preload("res://scenes/cinematics/night_mist.gdshader")
const DURATION := 15.0
const KEYS: Array[float] = [0.0, 0.28, 0.56, 0.775, 1.0]
const EYES: Array[Vector3] = [
	Vector3(6.5, 52.0, 149.0), Vector3(13.5, 43.5, 119.0),
	Vector3(28.6, 26.5, 70.5), Vector3(31.5, 12.9, 46.4), Vector3(26.9, 6.5, 31.7)
]
const TARGETS: Array[Vector3] = [
	Vector3(1.5, 20.2, -4.2), Vector3(8.5, 18.0, 1.0),
	Vector3(22.0, 11.3, 11.0), Vector3(25.8, 6.9, 18.5), Vector3(24.9, 6.25, 15.8)
]

@onready var _land: Node3D = $Landscape
@onready var _camera: Camera3D = $Camera3D
var _craft := ARCHITECTURE.new()
var _ruins := DETAILS.new()
var _sky: ShaderMaterial
var _environment: Environment
var _mist: Array[ShaderMaterial] = []
var _embers: Array[OmniLight3D] = []
var _started := 0


func _ready() -> void:
	_craft.age_stonework()
	$SummitObservatory.position = LANDSCAPE.SUMMIT
	$SummitObservatory.scale = ORIGINAL.OBSERVATORY_SCALE
	_craft.summit($SummitObservatory, Vector3.ZERO, false)
	_craft.palace($HillsideCastle, LANDSCAPE.CASTLE, true)
	_build_wards()
	_build_crossings()
	_build_market()
	_build_atmosphere()
	present_ruins(0.0)
	_started = Time.get_ticks_msec()
	set_process(get_parent() == get_tree().root)


func _process(_delta: float) -> void:
	var elapsed := minf((Time.get_ticks_msec() - _started) * 0.001, DURATION)
	present_ruins(elapsed)
	if elapsed >= DURATION:
		set_process(false)


func present_ruins(time: float, camera_stop_time := INF) -> void:
	var progress := clampf(time / DURATION, 0.0, 1.0)
	var stop:=minf(camera_stop_time,DURATION)
	var position_time:=minf(time,stop)
	# Decelerate into the last city gate without stopping abruptly on the penultimate key.
	var camera_progress:=position_time/DURATION
	if position_time>stop-2.5:
		var u:=1.-(stop-position_time)/2.5
		camera_progress=(stop-2.5+2.5*(u+u*u-u*u*u))/DURATION
	_camera.position = _sample_route(EYES, camera_progress)
	_camera.look_at(_sample_route(TARGETS, camera_progress))
	_camera.fov = lerpf(41.0, 47.0, smoothstep(0.35, 1.0, camera_progress))
	_sky.set_shader_parameter("shot_time", time * 0.52)
	_land.animate(time * 0.55)
	_environment.fog_density = lerpf(0.0034, 0.0090, smoothstep(0.245, 0.835, progress))
	for material in _mist:
		material.set_shader_parameter("shot_time", time)
	for i in _embers.size():
		_embers[i].light_energy = 1.09 + sin(time * 3.1 + i * 2.5) * 0.15 + sin(time * 9.2) * 0.065


func _sample_route(points: Array[Vector3], progress: float) -> Vector3:
	var section := 0
	while section < KEYS.size() - 2 and progress > KEYS[section + 1]:
		section += 1
	var before := maxi(0, section - 1)
	var after := mini(section + 2, KEYS.size() - 1)
	var length := KEYS[section + 1] - KEYS[section]
	var weight := (progress - KEYS[section]) / length
	return points[section].cubic_interpolate_in_time(points[section + 1], points[before], points[after],
		weight, length, KEYS[before] - KEYS[section], KEYS[after] - KEYS[section])


func _build_wards() -> void:
	var plots: Array = _land.house_plots()
	for index in plots.size():
		var plot: LANDSCAPE.HousePlot = plots[index]
		var at := plot.position
		if at.x > 20.2 and at.x < 32.8 and at.z > 9.5 and at.z < 41.5:
			continue
		_footing(plot)
		var close_to_market := absf(at.x - 26.5) < 16.0 and at.z > 12.0
		var condition := (index * 7 + 4) % 17
		if condition < (2 if close_to_market else 1):
			_ruins.broken_house(at, plot.width, plot.depth, plot.height, index)
		else:
			var damage := 0
			if condition < 6:
				damage = 2
			elif condition < 11:
				damage = 1
			_craft.house(at, plot.width, plot.depth, plot.height, index, damage)
			if close_to_market and condition < 9:
				_ruins.fissure(at + Vector3(-plot.width * 0.34, plot.height * 0.78, plot.depth * 0.5 + 0.018),
					plot.height * 0.40, -1.0 if index % 2 == 0 else 1.0)
	for point: Vector2 in [Vector2(-53, 4), Vector2(-41, 17), Vector2(-10, 12), Vector2(7, 25), Vector2(39, 19)]:
		_craft.gate_tower(_ground(point.x, point.y), 6.4)
	_craft.foreground_ruins(Vector3(-33, 24, 79))
	var rng := RandomNumberGenerator.new()
	rng.seed = 761
	for index in 72:
		var bank: Vector2 = [Vector2(-61, 67), Vector2(55, 66), Vector2(-44, -14), Vector2(-30, 71)][index % 4]
		var x := bank.x + rng.randf_range(-12.0, 12.0)
		var z := bank.y + rng.randf_range(-11.0, 11.0)
		_craft.pine(_ground(x, z, -0.30), rng.randf_range(2.3, 6.4), index)
	_craft.mount($RuinedWards)
	_ruins.mount($RuinedWards)
	$RuinedWards.set_meta("city_plots", plots.size())


func _footing(plot: LANDSCAPE.HousePlot) -> void:
	var at := plot.position
	var lowest := at.y
	for x: float in [-plot.width * 0.50, plot.width * 0.50]:
		for z: float in [-plot.depth * 0.50, plot.depth * 0.50]:
			lowest = minf(lowest, _land.height_at(at.x + x, at.z + z))
	if at.y - lowest > 0.62:
		_ruins.retaining_base(at, plot.width, plot.depth, at.y - lowest + 0.69)


func _build_crossings() -> void:
	for index in 20:
		var x := -44.5 + index * 5.06
		var at := _ground(x, 43.5, -0.43)
		if absf(x - _land.river_x(37.6)) < 4.5:
			continue
		if index in [4, 11, 14, 15, 18]:
			_craft.curtain(at + Vector3.RIGHT * 0.98, 2.91, 1.35)
			_ruins.scatter(at + Vector3.BACK * 0.77, 1.82, 10, 0.84)
		else:
			_craft.curtain(at, 5.12, 4.10)
			if index % 3 == 0:
				_craft.gate_tower(at + Vector3(-2.6, 0.1, 0.4), 5.05)
	for z: float in [7.7, 23.7]:
		_craft.bridge(Vector3(_land.river_x(z), -2.9, z), 3, 4.1, 3.46, 1.93, 3.15)
	for side: float in [-1.0, 1.0]:
		var gap_edge := Vector3(57.0 + side * 5.1, 0, 38.7)
		_craft.bridge(gap_edge + Vector3(side * 5.1, -10.0, 0), 2, 5.10, 11.75, 3.48, 3.7)
		_ruins.scatter(gap_edge + Vector3(-side * 0.25, 5.86, 0), 0.87, 16, 0.95)
		_craft.gate_tower(Vector3(57.0 + side * 15.30, 5.0, 38.7), 5.0)
		var river_bank := Vector3(_land.river_x(36.1) + side * 4.1, -2.9, 36.1)
		_craft.bridge(river_bank, 1, 4.1, 3.46, 1.93, 3.15)
	_craft.bridge(Vector3(60.4, 8.9, -2.1), 6, 4.85, 4.0, 2.26, 2.8)
	_craft.mount($BrokenBridges)
	_ruins.mount($BrokenBridges)


func _build_market() -> void:
	var lot := $AbandonedMarket
	var chapel_foot := Vector3(24.7, _land.height_at(24.7, 16.5), 13.1)
	_ruins.chapel($GothicChapel, chapel_foot)
	for row in 35:
		var z := 16.3 + row * 0.70
		for column in 14:
			var x := 20.5 + column * 0.89 + (row % 2) * 0.18
			if (row * 11 + column * 23) % 49 < 2:
				continue
			var cracked := (row * 7 + column * 13) % 28 < 2 or absf(x - 25.5 - sin(z * 1.1) * 0.8) < 0.31
			_ruins.paving(_ground(x, z, 0.09), Vector2(0.89, 0.70), cracked)
			if cracked and (row + column * 3) % 6 == 0:
				_ruins.weed_tuft(_ground(x + 0.12, z + 0.06, 0.09), 0.19 + (row % 3) * 0.074)
	for section in 4:
		var z := 20.0 + section * 5.4
		var west := _ground(18.1, z)
		var east := _ground(34.1, z + 0.35)
		if section == 2:
			_ruins.broken_house(west, 3.7, 4.4, 5.33, section + 1)
		else:
			_craft.house(west, 3.7, 4.4, 5.33, section + 1, 1 + section % 2)
			_ruins.fissure(west + Vector3(0.54, 3.5, 2.21), 1.96, 1.0)
			_ruins.ivy(west + Vector3(1.51, 0.2, 2.24), 1.29 + section * 0.31, section)
		if section == 0:
			_ruins.broken_house(east, 3.5, 4.35, 4.45, section + 3)
		else:
			_craft.house(east, 3.5, 4.35, 4.45, section + 3, (section + 1) % 3)
		if section % 2 == 1:
			_ruins.ivy(east + Vector3(-1.43, 0.12, 2.21), 1.14 + section * 0.27, section + 6)
		_ruins.weed_tuft(_ground(20.5, z + 1.94, 0.19), 0.47)
		_ruins.weed_tuft(_ground(32.9, z + 2.16, 0.18), 0.41)
	for index in 9:
		var z := 17.8 + index * 2.68
		var x := 31.5 if index % 2 == 0 else 21.0
		var at := _ground(x, z, 0.07)
		_ruins.scatter(at, 1.20, 9, 0.48)
		_ruins.clutter(lot, at, index)
		_ruins.weed_tuft(at, 0.25 + index * 0.016)
		for tuft in 3:
			var offset := sin(index * 1.76 + tuft * 2.45) * 0.68
			_ruins.weed_tuft(_ground(x + offset, z + tuft * 0.31 - 0.36, 0.14), 0.27 + tuft * 0.081)
	_craft.mount(lot)
	_ruins.mount(lot)
	_ruins.fallen_monument(lot, _ground(23.0, 22.1, 0.13))
	_ruins.stall(lot, _ground(21.0, 26.9, 0.18), 0.25, false)
	_ruins.stall(lot, _ground(31.8, 21.5, 0.18), -0.79, true)
	_ruins.stall(lot, _ground(22.0, 33.6, 0.18), 0.35, true)
	_ruins.carriage(lot, _ground(29.8, 26.2, 0.16))
	_embers.append(_ruins.embers(lot, _ground(22.7, 24.8, 0.16)))
	_embers.append(_ruins.embers(lot, _ground(30.5, 20.8, 0.18)))


func _ground(x: float, z: float, offset := 0.0) -> Vector3:
	return Vector3(x, _land.height_at(x, z) + offset, z)


func _build_atmosphere() -> void:
	_sky = ShaderMaterial.new()
	_sky.shader = SKY
	_sky.set_shader_parameter("lantern", 0.0)
	_sky.set_shader_parameter("darkness", 0.33)
	var overcast := Sky.new()
	overcast.sky_material = _sky
	overcast.process_mode = Sky.PROCESS_MODE_REALTIME
	overcast.radiance_size = Sky.RADIANCE_SIZE_64
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = overcast
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color("a1acb7")
	_environment.ambient_light_energy = 0.34
	_environment.ambient_light_sky_contribution = 0.0
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_environment.fog_enabled = true
	_environment.fog_light_color = Color("3d4c60")
	_environment.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = _environment
	add_child(world)
	var light := DirectionalLight3D.new()
	light.name = "ColdOvercast"
	light.rotation_degrees = Vector3(-38, -36, 0)
	light.light_color = Color("b6c9e2")
	light.light_energy = 0.63
	light.shadow_enabled = true
	light.shadow_normal_bias = 0.95
	light.directional_shadow_max_distance = 156.0
	add_child(light)
	_fog_bank(Vector3(-33, 19.2, -6), Vector2(154, 86), 0.67)
	_fog_bank(Vector3(30, 13.7, 11), Vector2(141, 75), 0.49)
	_fog_bank(Vector3(0, 6.8, 38), Vector2(124, 62), 0.43)
	_fog_bank(Vector3(27, 4.42, 23), Vector2(22, 43), 0.33)
	_fog_bank(Vector3(28, 5.15, 19), Vector2(19, 20), 0.21)


func _fog_bank(at: Vector3, size: Vector2, opacity: float) -> void:
	var fog := MeshInstance3D.new()
	fog.name = "DriftingMist"
	var volume_slice := PlaneMesh.new()
	volume_slice.size = size
	fog.mesh = volume_slice
	fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink := ShaderMaterial.new()
	ink.shader = MIST
	ink.set_shader_parameter("sheet_weight", opacity)
	ink.set_shader_parameter("darkness", 0.52)
	ink.set_shader_parameter("lantern", 0.0)
	ink.set_shader_parameter("wind", Vector2(0.29 + _mist.size() * 0.06, -0.18))
	fog.material_override = ink
	add_child(fog, true)
	fog.position = at
	_mist.append(ink)
