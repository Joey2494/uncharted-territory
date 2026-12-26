extends RefCounted
const LAMP_HANDOVER := preload("res://scripts/integration/lamp_handover_site.gd")
const FITTINGS := preload("res://scenes/dungeon/early/fittings.gd")
## 剧情跟随水位、开砖和曝光信号。

var story
var world
var _tide_marks: Array[Node3D] = []
var _gauge_moves: Array[Tween] = []
var _letter: Node3D
var _projection: Node3D
var _lamp_machine: Node3D
var _echo_played := false
var _handover_playing := false
var _lamp_prop: Node3D

func setup(owner: Node) -> void:
	story = owner
	world = story.world
	if story.host.level_id == 3:
		_build_workshop()
	else:
		_build_observatory()

func _build_workshop() -> void:
	story.add_page("shore_shift","stone")
	world.devices.story = story
	for item in [["A",-4.7,-2.9],["B",-7.2,-7.0],["F",6.85,-6.8],["G",6.85,6.4]]:
		var number := "ABFG".find(item[0])+1
		FITTINGS.way_lamp(world.get_node("Rooms/"+item[0]),Vector3(item[1],0,item[2]),number)
	story.add_record("workshop_log", world, Vector3(-4.0,0,26.5), "stone")
	story.add_record("workshop_shutdown", world, Vector3(3.0,0,2.0), "stone")
	story.add_record("workshop_mural", world, Vector3(-31.0,0,-4.9), "stone")
	story.add_record("salt_tree", world, Vector3(43.5,0,-26.3), "paper")
	_lamp_machine = story.add_record("lamp_machine", world, Vector3(-3.5,0,-24.0), "metal", LAMP_HANDOVER)
	_lamp_machine.chapter = self
	_lamp_machine.set_available(false)
	var experiment := Node3D.new()
	experiment.name = "ShoreExperiment"
	world.add_child(experiment)
	story.add_record("tide_ruler", experiment, Vector3(-2.3,0,-1.1), "stone")
	# B 是初次观察点，I 有与主管相连的检视槽；玩家在泄压杆旁就能同时看清两个读数。
	_make_gauge(experiment, Vector3(-2.4,0,-3.0))
	_make_gauge(experiment, Vector3(-26.6,0,-25.4))
	_letter = story.add_record("half_list", experiment, Vector3(-22.9,0,-25), "paper")
	_letter.set_available(false)
	_tide_changed(false)
	world.tide_changed.connect(_tide_changed)
	world.pressure_released.connect(_pressure_released)

func _make_gauge(parent: Node3D, at: Vector3) -> void:
	var gauge := Node3D.new()
	parent.add_child(gauge)
	gauge.position = at
	_box(gauge, Vector3(0,0.04,0), Vector3(1.85,0.065,0.76), Color("#474d4e"))
	for level in 17:
		var long_tick: bool = level in [2,8,12]
		var x := -0.80 + level * 0.1
		_box(gauge, Vector3(x,0.085,0.22), Vector3(0.024,0.018,0.30 if long_tick else 0.14), Color("#f4dc9c"))
		if long_tick:
			var digit: Label3D = world._layout.label(gauge, str(level), Vector3(x,0.095,-0.22), Color("#f4dc9c"),true)
			digit.pixel_size = 0.007
	var line := _box(gauge, Vector3(0,0.12,0.08), Vector3(0.08,0.08,0.52), Color("#78e2df"))
	_tide_marks.append(line)
	world.devices.add_pulse_dial(gauge)

func _tide_changed(_high: bool) -> void:
	for tween in _gauge_moves: tween.kill()
	_gauge_moves.clear()
	var line: int = world.devices.waterline()
	for mark in _tide_marks:
		var tween := mark.create_tween()
		_gauge_moves.append(tween)
		tween.tween_property(mark,"position:x",-0.80 + line * 0.10,0.6).set_trans(Tween.TRANS_SINE)
	var released := line == 12
	_letter.set_available(released)
	if released: story.update_record("tide_ruler", "released")
	elif story.records.has("tide_ruler"): story.update_record("tide_ruler", "")

func _pressure_released() -> void:
	_tide_changed(false)
	story.discover("shore_shift")

func reveal_lamp() -> void:
	_lamp_prop = _lamp_machine.prop
	_lamp_machine.reveal_at(Vector3(-5.35,0.03,-24.25))

func play_lamp_handover() -> bool:
	if _handover_playing or _echo_played: return false
	_handover_playing = _lamp_machine.begin_pickup()
	return _handover_playing

func on_lamp_machine_taken() -> void:
	if _echo_played: return
	_echo_played = true
	if not story.host.practice_run:
		story.host.get_node("MenuNavigation").progress.acquire("lamp_machine")
	world.devices.machine_taken = true
	story.read_before_release("workshop_alarm", _alarm_read)

func _alarm_read() -> void:
	world.devices.alarm_read = true
	if world.devices.battle_read: world.feedback.emit("交接完毕。北侧远航出口已开启。")

func _build_observatory() -> void:
	var layout = world.layout
	for item in [["A",3.05,2.85],["C",-6.15,4.95],["H",-8.85,7.2],["I",-8.15,9.4]]:
		var number := "ACHI".find(item[0])+1
		FITTINGS.way_lamp(layout.get_node(item[0]),Vector3(item[1],0,item[2]),number)
	world.puzzles.story = story
	story.add_page("coast_projection","glass")
	story.add_page("fourth_portrait","glass")
	story.add_page("needle_folded","metal")
	story.add_page("lamp_lit", "metal")
	var fork: Node3D = story.add_record("wing_sign", world, layout.room_center("C")+Vector3(0.9,0,-2.7), "wood")
	_box(fork,Vector3(0.49,1.20,0.11),Vector3(0.94,0.21,0.085),Color("#4b6871"))
	for i in 4: _box(fork,Vector3(0.26+i*0.17,1.25,0.16),Vector3(0.055,0.042,0.013),Color("#ead291"))
	_box(fork,Vector3(-0.50,0.93,0.12),Vector3(0.93,0.21,0.085),Color("#725742"))
	for i in 4:
		var coil := _box(fork,Vector3(-0.28-i*0.15,0.94,0.17),Vector3(0.035,0.15,0.018),Color("#e4b573"))
		coil.rotation.z = 0.4 if i%2 == 0 else -0.4
	story.add_record("mirror_log", world, layout.room_center("A")+Vector3(2.4,0,-1.9), "paper")
	_projection = Node3D.new()
	_projection.name = "HandoverProjection"
	world.add_child(_projection)
	_projection.position = layout.room_center("E")+Vector3(2.7,0.11,-3.4)
	var last := Vector3.ZERO
	for i in 9:
		var p := Vector3((i%3-1)*0.78,0.02,(floori(i/3.0)-1)*0.78)
		var glow: bool = i+1 in world.puzzles.TRAIL
		_box(_projection,p,Vector3.ONE * (0.19 if glow else 0.07),Color("#94e2dc") if glow else Color("#876b54")).rotation.y = PI/4
	for n in world.puzzles.TRAIL:
		var p := Vector3(((n-1)%3-1)*0.78,0.02,(floori((n-1)/3.0)-1)*0.78)
		if last != Vector3.ZERO: _stroke(_projection,last,p,Color("#e8ba6d"),0.04)
		last = p
	_projection.hide()
	var signpost: Node3D = story.add_record("habitat", world, layout.room_center("I")+Vector3(-4.8,0,6.0), "stone")
	for i in 3:
		_stroke(signpost,Vector3(-0.9+i*0.19,0.18,0),Vector3(-0.26,1.03-i*0.18,0),Color("#d5ded3"),0.022)
	world.puzzles.progress_changed.connect(_observe_optics)
	world.needle_folded.connect(_record_needle)

func _observe_optics() -> void:
	if world.puzzles.calibrated and not _projection.visible:
		_projection.show()
		_projection.scale = Vector3(1.6,1,1.45)
		_projection.create_tween().tween_property(_projection,"scale",Vector3.ONE,1.0).set_trans(Tween.TRANS_SINE)
		story.discover("coast_projection")
		story.react("coast_projection")
	if world.puzzles.film_claimed: story.discover("fourth_portrait")

func _record_needle() -> void:
	story.discover("needle_folded")
	story.discover("lamp_lit")

func _stroke(parent: Node3D, a: Vector3, b: Vector3, tint: Color, width: float) -> void:
	var segment := _box(parent,(a+b)*0.5,Vector3(width,(a-b).length(),width),tint)
	segment.quaternion = Quaternion(Vector3.UP,(b-a).normalized())

func _box(parent: Node3D, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(parent,at,mesh,tint)

func _mesh(parent: Node3D, at: Vector3, mesh: Mesh, tint: Color) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = _material(tint)
	parent.add_child(view)
	view.position = at
	return view

func _material(tint: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	return material
