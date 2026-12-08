extends RefCounted
const LAMP_HANDOVER := preload("res://scripts/integration/lamp_handover_site.gd")
## 剧情观察真实机关信号。刻痕、岸石和投影都是装饰，不能改变可走区域。

var story
var world
var _rocks: Array[Node3D] = []
var _tide_marks: Array[Node3D] = []
var _rock_moves: Array[Tween] = []
var _letter: Node3D
var _projection: Node3D
var _observed_tide := false
var _released := false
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
	story.add_page("workshop_alarm", "metal")
	story.add_record("workshop_log", world, Vector3(-4.0,0,26.5), "stone")
	story.add_record("workshop_shutdown", world, Vector3(3.0,0,2.0), "stone")
	story.add_record("workshop_mural", world, Vector3(-14.0,0,-0.6), "stone")
	_lamp_machine = story.add_record("lamp_machine", world, Vector3(-3.5,0,-24.0), "metal", LAMP_HANDOVER)
	_lamp_machine.chapter = self
	_lamp_machine.set_available(false)
	var boss: CharacterBody3D = world.get_campaign_boss()
	if boss != null: boss.died.connect(_workshop_boss_defeated)
	var experiment := Node3D.new()
	experiment.name = "ShoreExperiment"
	world.add_child(experiment)
	story.add_record("tide_ruler", experiment, Vector3(-2.3,0,-1.1), "stone")
	# B 是初次观察点，I 有与主管相连的检视槽；玩家在泄压杆旁就能同时看清两个读数。
	_make_gauge(experiment, Vector3(-2.4,0,-3.0))
	_make_gauge(experiment, Vector3(-26.6,0,-25.4))
	_letter = story.add_record("half_list", experiment, Vector3(-22.9,0,-25), "paper")
	_letter.set_available(false)
	var garden: Node3D = story.add_record("salt_tree", experiment, Vector3(48,0,-25.4), "wood")
	_branch(garden, Vector3(0.65,0,0))
	world.tide_changed.connect(_tide_changed)
	world.pressure_released.connect(_pressure_released)

func _make_gauge(parent: Node3D, at: Vector3) -> void:
	var gauge := Node3D.new()
	parent.add_child(gauge)
	gauge.position = at
	_box(gauge, Vector3(0,0.04,0), Vector3(1.85,0.065,0.76), Color("#474d4e"))
	for x in [-0.55,0.0,0.55]:
		_box(gauge, Vector3(x,0.085,0.28), Vector3(0.038,0.012,0.19), Color("#f4dc9c"))
	_box(gauge, Vector3(-0.83,0.36,-0.27), Vector3(0.12,0.65,0.12), Color("#a99471"))
	var waterline := _box(gauge, Vector3(-0.82,0.56,-0.2), Vector3(0.2,0.055,0.08), Color("#78e2df"))
	_tide_marks.append(waterline)
	# 缺口直接切进顶面轮廓，玩家可以对着底座刻痕辨认同一块岩石。
	var outline := PackedVector2Array([Vector2(-0.28,-0.19),Vector2(0.34,-0.20),Vector2(0.38,0.1),
		Vector2(0.12,0.22),Vector2(0.0,0.04),Vector2(-0.14,0.24),Vector2(-0.34,0.13)])
	var rock := CSGPolygon3D.new()
	rock.polygon = outline
	rock.depth = 0.17
	rock.rotation.x = -PI / 2.0
	rock.material = _material(Color("#ebd6ac"))
	gauge.add_child(rock)
	rock.position = Vector3(0.52,0.28,0)
	_rocks.append(rock)

func _tide_changed(_high: bool) -> void:
	if _released or _observed_tide: return
	_observed_tide = true
	for rock in _rocks:
		var tween := rock.create_tween()
		_rock_moves.append(tween)
		tween.tween_property(rock,"rotation:z",0.13,0.18)
		tween.tween_property(rock,"rotation:z",0.0,0.32)

func _pressure_released() -> void:
	if _released: return
	_released = true
	for tween in _rock_moves: tween.kill()
	for rock in _rocks:
		rock.rotation.z = 0.0
		rock.create_tween().tween_property(rock,"position:x",-0.03,0.85).set_trans(Tween.TRANS_SINE)
	for mark in _tide_marks: mark.create_tween().tween_property(mark,"position:y",0.20,0.85)
	_letter.set_available(true)
	story.update_record("tide_ruler", "released")
	story.discover("shore_shift")

func _workshop_boss_defeated() -> void:
	var boss: Node3D = world.get_campaign_boss()
	var at := boss.global_position + Vector3(0, 0.02, 0.65)
	# The original fall and its hold finish before the actor leaves the tree.
	await boss.tree_exited
	if not is_instance_valid(_lamp_machine) or not is_instance_valid(world) or not world.is_inside_tree(): return
	_lamp_prop = _lamp_machine.prop
	_lamp_machine.reveal_at(at)

func play_lamp_handover() -> bool:
	if _handover_playing or _echo_played: return false
	_handover_playing = _lamp_machine.begin_pickup()
	return _handover_playing

func on_lamp_machine_taken() -> void:
	if _echo_played: return
	_echo_played = true
	if not story.host.practice_run:
		story.host.get_node("MenuNavigation").progress.acquire("lamp_machine")
	story.discover("workshop_alarm")
	var hud = story.host._hud
	hud.show_item_message("")
	hud.show_item_message("百年前的记忆残响：「钻井凿穿了夜层，黑潮正涌向王城。」", -1, "记忆残响")
	hud.show_item_message("白鸦：他们把灯拆了，是为了不让黑潮看见王城。伤的是夜，不是灯。黎抢回了火种，追着去了山顶。她也许还在那儿。", -1, "白鸦")

func _build_observatory() -> void:
	var layout = world.layout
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
	_projection.name = "CoastProjection"
	world.add_child(_projection)
	_projection.position = layout.room_center("E")+Vector3(2.7,0.11,-3.4)
	for i in 3:
		var start := Vector3(float(i-1)*1.45,0.02,0.58*absf(i-1))
		var mid := start.lerp(Vector3(0,0,-1.65),0.46)+Vector3(0.16,0,0)
		var tint: Color = [Color("#eabf76"), Color("#cbe4df"), Color("#93cdd9")][i]
		_stroke(_projection,start,mid,tint,0.055)
		_stroke(_projection,mid,Vector3(0,0.035,-1.65),tint,0.055)
		var star := _box(_projection,mid+Vector3.UP*0.03,Vector3(0.14,0.05,0.14),tint)
		star.rotation.y = PI/4.0
	var coast := PackedVector2Array([Vector2(-1.8,0.4),Vector2(-1.36,0.78),Vector2(-0.96,0.60),
		Vector2(-0.55,1.02),Vector2(-0.12,0.85),Vector2(0.24,1.1),Vector2(0.65,0.65),Vector2(1.24,0.84),Vector2(1.7,0.52)])
	for i in range(1,coast.size()):
		var a := coast[i-1]
		var b := coast[i]
		_stroke(_projection,Vector3(a.x,0.01,a.y),Vector3(b.x,0.01,b.y),Color("#82dcd4"),0.06)
	_projection.hide()
	var signpost: Node3D = story.add_record("habitat", world, layout.room_center("I")+Vector3(-4.8,0,6.0), "stone")
	_branch(signpost, Vector3(-0.65,0,0))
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

func _branch(parent: Node3D, at: Vector3) -> void:
	var tip := at+Vector3(-0.10,1.14,0)
	_stroke(parent,at,tip,Color("#82573d"),0.095)
	for i in 3:
		var end := tip+Vector3(-0.35+i*0.35,0.13+0.08*absf(i-1),0.12*(i-1))
		_stroke(parent,at.lerp(tip,0.64),end,Color("#6e865d"),0.058)
		var fruit := SphereMesh.new()
		fruit.radius = 0.10
		fruit.height = 0.23
		_mesh(parent,end-Vector3.UP*0.1,fruit,Color("#df9657"))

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
