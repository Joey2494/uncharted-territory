extends RefCounted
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

func setup(owner: Node) -> void:
	story = owner
	world = story.world
	if story.host.level_id == 3:
		_build_workshop()
	else:
		_build_observatory()

func _build_workshop() -> void:
	story.add_page("shore_shift","stone","泄压前后的两道刻痕","水线低了三格，缺角的岸石却向井里靠了一格。泊星针把别处的海岸搬到自己脚下。半尺画在山上的宝箱，该换成一支指向穹顶的箭。")
	var experiment := Node3D.new()
	experiment.name = "ShoreExperiment"
	world.add_child(experiment)
	story.add_record("tide_ruler", experiment, Vector3(-2.3,0,-1.1), "stone", "测水尺边的刀痕",
		"细刻痕横过一块地砖。半尺在旁边刻下赌注：「若真是海水倒灌，降潮后，这块缺角的岸石该露得更多。」\n\n石沿正好对着白线。先记住它，再到维修井泄压。")
	# B 是初次观察点，I 有与主管相连的检视槽；玩家在泄压杆旁就能同时看清两个读数。
	_make_gauge(experiment, Vector3(-2.4,0,-3.0))
	_make_gauge(experiment, Vector3(-26.6,0,-25.4))
	_letter = story.add_record("half_list", experiment, Vector3(-22.9,0,-25), "paper", "半尺没寄出的战利品单",
		"海岸离我又近了一尺。\n\n「离我」两个字被刮穿，背面透出新墨：从他们那里少了一尺。\n\n我到过穹顶。归路那一段，是我编的。这块石头原来也是谁的岸。")
	_letter.set_available(false)
	var garden: Node3D = story.add_record("salt_tree", experiment, Vector3(48,0,-25.4), "wood", "花园里的盐果枝",
		"叶背结着盐，枝梢却挂着新果。一根细绳还替最沉的那枝分担重量。树被搬来时，照料它的人没来得及把绳解开。")
	_branch(garden, Vector3(0.65,0,0))
	world.tide_changed.connect(_tide_changed)
	world.pressure_released.connect(_pressure_released)

func begin() -> void:
	if story.host.level_id == 3 and story.has_evidence("castle_cliff"):
		story.update_record("tide_ruler","把城堡的拓片叠上去，三角形的缺口刚好重合。半尺在尺上打了个赌：「若真是海水倒灌，降潮后，这块岸石该露得更多。」\n\n石沿正贴着白线。先记下它的位置。")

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
	story.update_record("tide_ruler", "白线还在原处。水痕退了三格，缺角岸石却越过刻痕，往井口挪了一格。井中每退一层潮，海那边就少一截岸。")
	story.discover("shore_shift")

func _build_observatory() -> void:
	var layout = world.layout
	story.add_page("coast_projection","glass","三条星迹指向穹顶","剔去玻璃上那一道总也不动的划痕，三段真实星迹才合拢，指向主穹顶。同一瞬间，岸线在地面上缩短。针的另一端连在那里。")
	story.add_page("fourth_portrait","glass","第四枚工牌的主人","三位同伴站在亮处。把铜镜里的倒影一并洗出，才看见镜师绫砂握着快门线，另一只手攥着沾沙的镜头盖。")
	story.add_page("needle_folded","metal","折回镜座的泊星针","升降台先咬住归途的轨道，针尖才折回镜座。天光里缺的一块岸归了位。这次穿过边界，靠的是自己走过的路。")
	var fork: Node3D = story.add_record("wing_sign", world, layout.room_center("C")+Vector3(0.9,0,-2.7), "wood", "分度厅的双面路标",
		"东牌嵌了一截有齿孔的底片：去曝光室，独灯也能读片，先校准能照亮西翼增援门。\n\n西牌绕着灯丝：去折光栈道，先清场能给东翼接上第二盏对照片灯。横桥两头相通。")
	_box(fork,Vector3(0.49,1.20,0.11),Vector3(0.94,0.21,0.085),Color("#4b6871"))
	for i in 4: _box(fork,Vector3(0.26+i*0.17,1.25,0.16),Vector3(0.055,0.042,0.013),Color("#ead291"))
	_box(fork,Vector3(-0.50,0.93,0.12),Vector3(0.93,0.21,0.085),Color("#725742"))
	for i in 4:
		var coil := _box(fork,Vector3(-0.28-i*0.15,0.94,0.17),Vector3(0.035,0.15,0.018),Color("#e4b573"))
		coil.rotation.z = 0.4 if i%2 == 0 else -0.4
	story.add_record("mirror_log", world, layout.room_center("A")+Vector3(2.4,0,-1.9), "paper", "夹在救难图里的信",
		"我是绫砂。大雾里，三条船都看不见港灯。我用泊星针把港口带到他们眼前，那一夜没有船沉。\n\n第二天，孩子拉着我去看他家的石阶。最后三级连着码头，一起消失在海里。停机的刻度，我留在升降台上。")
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
	var signpost: Node3D = story.add_record("habitat", world, layout.room_center("I")+Vector3(-4.8,0,6.0), "stone", "门框里长出的三处海岸",
		"拱脚粘着洞窟里的白丝，海藤穿过丝网，藤梢托住一颗工坊花园的盐果。三种东西连在同一条断口上。半尺的小刀在石缝里留下最后一行字：「穹顶是真的。从这儿回家的线，我没走过。」")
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
	if world.puzzles.film_claimed: story.discover("fourth_portrait")

func _record_needle() -> void:
	story.discover("needle_folded")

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
