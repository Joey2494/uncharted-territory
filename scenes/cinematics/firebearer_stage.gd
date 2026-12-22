extends Node3D
## The lantern-room conversation and the first steps up the mountain.

const MESHES := preload("res://scenes/cinematics/royal_kingdom_meshes.gd")
const TOWER := preload("res://scenes/cinematics/firebearer_tower.gd")
const EMBER_TOWN := preload("res://scenes/cinematics/ember_town_stage.gd")
const JOURNEY := preload("res://scenes/cinematics/first_journey.gd")
const DIALOGUE_START := 4.73
const TIMELINE_END := 20.0
const DURATION := TIMELINE_END - DIALOGUE_START
const HANDOFF_CUT := 8.10
const DEPARTURE_CUT := 15.25
const DEPARTURE_START_Z := -26.35
const DEPARTURE_END_Z := -37.20
const GATE_Z := -29.0

@onready var _town: Node3D = $EmberTown
@onready var _valley: Node3D = $EmberTown/Valley
@onready var _tower: Node3D = $LanternTower
@onready var _map: Node3D = $LanternTower/PatchedRouteMap
@onready var _hero: Node3D = $Firebearer
@onready var _camera: Camera3D = $Camera3D
var _journey: JOURNEY
var _started := 0


func _enter_tree() -> void:
	$EmberTown/Valley.wide_tracking_shot=true

func _ready() -> void:
	_build_north_gate()
	var bounce:=TOWER.light_at(_tower,Vector3(1.68,2.65,-1.93),Color("a3c8ec"),.84,4.7)
	bounce.light_specular=.18
	_journey = JOURNEY.new()
	_journey.name = "FirstJourney"
	add_child(_journey)
	_journey.build(_valley)
	_camera.make_current()
	present_firebearer(0.0)
	_started = Time.get_ticks_msec()
	set_process(get_parent() == get_tree().root)


func _process(_delta: float) -> void:
	var time := (Time.get_ticks_msec() - _started) * 0.001
	if time < DURATION:
		present_firebearer(time)
	else:
		present_journey(minf(time - DURATION, JOURNEY.DURATION))
	if time >= DURATION + JOURNEY.DURATION:
		set_process(false)


func present_firebearer(elapsed: float, speaking := 0.0) -> void:
	var time := DIALOGUE_START + elapsed
	_town.present_embers(EMBER_TOWN.DURATION + elapsed * 0.72)
	var offer := smoothstep(8.95, 10.30, time)
	var hand: Vector3 = _tower.present(time, offer, speaking if time < DEPARTURE_CUT else 0.0)
	_hero.visible = time >= HANDOFF_CUT
	_map.visible = time >= 8.90 and time < DEPARTURE_CUT
	if time < DEPARTURE_CUT:
		_inside_tower(time, hand)
	else:
		_leave_town(time)


func present_journey(time: float) -> void:
	_town.present_embers(EMBER_TOWN.DURATION + (DURATION + time) * 0.72)
	_hero.visible = true
	_map.visible = false
	_town._environment.ambient_light_energy=.46
	_town.get_node("ColdNight").light_energy=.67
	_journey.present(_hero, _camera, time, DEPARTURE_END_Z, DEPARTURE_START_Z - DEPARTURE_END_Z, TIMELINE_END)


func _inside_tower(time: float, keeper_hand: Vector3) -> void:
	_town._environment.ambient_light_energy=.34
	_town.get_node("ColdNight").light_energy=.43
	_hero.position = _tower.to_global(Vector3(1.30, 0.07, 0.13))
	_hero.rotation.y = -1.94-.16*smoothstep(8.1,10.2,time)
	var reach := smoothstep(9.11, 10.22, time) * (1.0 - smoothstep(12.88, 14.60, time))
	var hero_hand: Vector3 = _hero.present(time, -1.0, keeper_hand + Vector3(0.13, -0.095, 0.0), reach)
	var transfer := smoothstep(10.23, 10.84, time)
	_map.global_position = keeper_hand.lerp(hero_hand + Vector3(-.10, .046, -.078), transfer)
	_map.rotation = Vector3(0.19 + transfer * 0.10, -0.18 + transfer * 0.28, 0.07 - transfer * 0.17)
	_map.scale=Vector3.ONE*(.76+.035*transfer)
	if time < HANDOFF_CUT:
		var easing := smoothstep(DIALOGUE_START, HANDOFF_CUT, time)
		var eye := Vector3(1.10, 1.85, 3.28).lerp(Vector3(0.78, 1.88, 3.32), easing)
		_tower_view(eye, Vector3(-0.18, 1.34, -1.01), 49.0)
	else:
		var settle := smoothstep(HANDOFF_CUT, 13.45, time)
		var eye := Vector3(-1.62, 1.87, 2.96).lerp(Vector3(-1.28, 1.83, 2.77), settle)
		_tower_view(eye, Vector3(1.22, 1.13, -0.48), 46.5)


func _tower_view(eye: Vector3, target: Vector3, fov: float) -> void:
	_camera.position = _tower.to_global(eye)
	_camera.look_at(_tower.to_global(target))
	_camera.fov = fov


func _leave_town(time: float) -> void:
	var step := clampf((time - DEPARTURE_CUT) / (TIMELINE_END - DEPARTURE_CUT), 0.0, 1.0)
	var z := lerpf(DEPARTURE_START_Z, DEPARTURE_END_Z, step)
	var x := _trail_x(z)
	var at := _ground(x, z, 0.06)
	_hero.position = at
	var next := Vector2(_trail_x(z - 0.24) - x, -0.24)
	_hero.rotation.y = atan2(next.x, next.y)
	_hero.present(time, DEPARTURE_START_Z - z)
	var camera_z := z - lerpf(5.78, 5.25, smoothstep(0.,1.,step))
	_camera.position = _ground(_trail_x(camera_z) - lerpf(0.68, 0.49, step), camera_z, 1.88)
	_camera.look_at(at + Vector3.UP * 1.04 - Vector3.RIGHT*.29*(1.-smoothstep(.68,1.,step)))
	_camera.fov = 46.0
	_town._environment.ambient_light_energy=.45
	_town.get_node("ColdNight").light_energy=.63


func _trail_x(z: float) -> float:
	return _valley.north_path_x(z)


func _ground(x: float, z: float, height := 0.0) -> Vector3:
	return Vector3(x, _valley.height_at(x, z) + height, z)


func _build_north_gate() -> void:
	var stone := MESHES.new()
	stone.weathered(&"basalt", Color("373938"), 0.48, 0.90)
	stone.weathered(&"trim", Color("5d5447"), 0.0, 0.64)
	stone.weathered(&"paved", Color("484138"), 0.0, 0.83)
	stone.weathered(&"brass", Color("786344"), 0.0, 0.75, 0.62)
	stone.stone(&"oak", Color("48372b"), 0.89)
	stone.solid(&"wick",Color("ffcc79"),0.,1.25)
	var gate := _ground(_trail_x(GATE_Z), GATE_Z, -0.08)
	stone.arch(gate, 1.87, 2.44, 1.45, 0.47, 1.77, &"basalt", true)
	stone.arch(gate + Vector3.FORWARD * 0.98, 1.88, 2.47, 1.46, 0.17, 0.26, &"trim", true)
	for side: float in [-1.0, 1.0]:
		var pier := gate + Vector3(side * 2.77, 0.0, 0.0)
		stone.box(pier + Vector3.UP * 1.65, Vector3(1.21, 4.10, 2.03), &"basalt")
		stone.box(pier + Vector3.UP * 3.70, Vector3(1.23, 0.23, 2.15), &"trim")
		stone.box(pier + Vector3(0, 4.0, -0.68), Vector3(0.54, 0.60, 0.57), &"basalt")
		stone.box(gate + Vector3(side * 1.62, 1.44, 0.62),
			Vector3(0.17, 2.79, 1.26), &"oak", Vector3(0, side * 0.08, 0))
		for section in 4:
			var x := gate.x + side * (4.18 + section * 2.18)
			var at := _ground(x, GATE_Z + section * 0.54, 0.8)
			stone.box(at, Vector3(2.32, 2.90, 1.41), &"basalt", Vector3(0, side * 0.24, 0))
		var bracket:=pier+Vector3(0,2.13,-1.27)
		stone.rod(bracket+Vector3.BACK*.4,bracket,.053,&"brass")
		stone.cone(bracket,.16,.14,.065,&"brass")
		stone.cone(bracket+Vector3.UP*.064,.089,.064,.32,&"wick")
		stone.cone(bracket+Vector3.UP*.39,.18,.043,.14,&"brass")
		TOWER.light_at($NorthGate,bracket+Vector3(0,.22,-.14),Color("ffc57d"),1.45,4.6)
	for row in 31:
		var z := -22.4 - row * 0.68
		for i in 4:
			var x := _trail_x(z) + (i - 1.5) * 0.68 + (row % 2) * 0.26
			if row > 15 and (row * 13 + i * 7) % 11 < 3:
				continue
			stone.box(_ground(x, z, 0.065), Vector3(0.64, 0.19, 0.65), &"paved", Vector3(0, sin(z + x) * 0.06, 0))
		if row > 10 and row % 3 == 1:
			for side: float in [-1, 1]:
				var x := _trail_x(z) + side * (2.23 + sin(row) * 0.38)
				stone.wedge(_ground(x, z, 0.24), Vector3(0.79, 0.86, 0.83), &"basalt", Vector3(side * 0.23, row * 0.43, 0.14))
	stone.mount($NorthGate)
