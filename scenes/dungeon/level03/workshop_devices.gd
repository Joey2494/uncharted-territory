extends Node3D
## 探索装置及战斗引水。所有计时跟随游戏暂停，进度只属于本局。
const Station = preload("res://scenes/dungeon/level03/tide_station.gd")
const FACE := Vector3(-6.75, 0, -31)
const STEP := 0.75
const TIDE_Z := -25.0
const GOLD := Color("e4ba69")
const INK := Color("223137")
const JADE := Color("65efdf")
const COPPER := Color("ab6f49")
const BRICK := Color("92735c")
var world: Node3D
var story: Node
var pressure := 0
var settling := 0.0
var night := -1.0
var sundial_open := false
var brick_open := false
var misses := 0
var machine_taken := false
var alarm_read := false
var battle_read := false
var clock := 0.0
var _pressure_marks: Array[MeshInstance3D] = []
var _needle: Node3D
var _lantern: Node3D
var _shade: Node3D
var _wall: Node3D
var _focus: Node3D
var _water: Node3D
var _tide_mark: Label3D
var _well: Node3D
var _badge: Node3D
var _jet: Node3D
var _shutter: Node3D
var _danger: Label3D
var _bricks: Array[Node3D] = []
var _wash_pulse := -1
var _materials := {}
var _sample_high := false
var _sample: Node3D

func setup(host: Node3D) -> void:
	world = host
	_sample = _pivot(world.get_node("Stations/model"),Vector3(0,1,0))
	_sample_paths()
	_gauge()
	_sundial()
	_well_wall()
	_river()
	_badge = _station("badge", Vector3.ZERO, "出示坊主工牌")
	_badge.hide()
	set_line()

func _station(id: String, at: Vector3, caption: String) -> Node3D:
	var s = Station.new()
	s.name = id
	s.action = id
	s.level = world
	s.caption = caption
	s.position = at
	world.get_node("Stations").add_child(s)
	return s

func _material(color: Color) -> StandardMaterial3D:
	if _materials.has(color): return _materials[color]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.66
	if color == COPPER or color == GOLD: mat.metallic = 0.52
	if color == JADE or color == GOLD:
		mat.emission_enabled = true
		mat.emission = color * 0.53
	if color.a < 1: mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_materials[color] = mat
	return mat

func _part(parent: Node3D, at: Vector3, size: Vector3, color: Color, round_top := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	if round_top:
		var mesh := CylinderMesh.new()
		mesh.height = size.y
		mesh.bottom_radius = size.x / 2
		mesh.top_radius = size.x / 2
		mesh.radial_segments = 24
		node.mesh = mesh
	else:
		var mesh := BoxMesh.new()
		mesh.size = size
		node.mesh = mesh
	node.material_override = _material(color)
	node.position = at
	parent.add_child(node)
	return node

func _pivot(parent: Node3D, at: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = at
	parent.add_child(pivot)
	return pivot

func _label(parent: Node3D, at: Vector3, message: String) -> Label3D:
	var label: Label3D = world._layout.label(parent, message, at, GOLD)
	label.pixel_size = 0.009
	label.modulate = Color("ffdf9b")
	label.outline_size = 11
	return label

func _puff(at: Vector3, color: Color) -> void:
	for i in 10:
		var a := TAU * i / 10
		var piece := _part(self, at, Vector3.ONE * 0.14, color)
		var cloud := piece.create_tween().set_parallel()
		cloud.tween_property(piece, "position", at + Vector3(cos(a),0.8 + i * 0.09,sin(a)) * 0.68, 0.56)
		cloud.tween_property(piece, "scale", Vector3.ONE * 0.01, 0.55)
		cloud.chain().tween_callback(piece.queue_free)

func _sample_paths() -> void:
	for side in [-1,1]:
		var arm := _pivot(_sample, Vector3(side * 0.55,0,0))
		for i in 3:
			var pos := Vector3(side * 0.40 * i,0,-0.14 * i)
			_part(arm,pos,Vector3(0.32,0.12,0.22),GOLD if side == -1 else JADE)
		arm.scale.y = 1.0 if side < 0 else 0.03

func preview() -> String:
	_sample_high = not _sample_high
	for i in 2:
		var arm := _sample.get_child(i)
		arm.create_tween().tween_property(arm,"scale:y",1.0 if (i == 1) == _sample_high else 0.03,0.30)
	var message := "高潮 · 东栈 E 浮起，可去 F 蓄能，H 取回信。西沟淹没。" if _sample_high else "低潮 · 西沟 C 取铜，D 设方向，I 泄压。东栈沉下。"
	world.get_node("Stations/model").caption = "预览低潮" if _sample_high else "预览高潮"
	return message + "  再按 E 切换预览。"

func _gauge() -> void:
	var pivot := _pivot(world.get_node("Stations/charge"), Vector3(0,0.87,0))
	pivot.rotation.x = 0.33
	_part(pivot, Vector3.ZERO, Vector3(1.40,0.13,1), COPPER, true)
	_part(pivot, Vector3.UP * 0.07, Vector3(1.27,0.045,1), INK, true)
	for i in 4:
		var a := -1.23 + i * 0.82
		var p := Vector3(sin(a) * 0.52,0.11,-cos(a) * 0.52)
		var tick := _part(pivot, p, Vector3(0.10,0.065,0.19), COPPER)
		tick.rotation.y = -a
		_pressure_marks.append(tick)
	_needle = _pivot(pivot,Vector3(0,0.16,0))
	_needle.rotation.y = 1.95
	_part(_needle,Vector3(0,0,-0.22),Vector3(0.053,0.035,0.54),GOLD)
	_part(_needle,Vector3.UP * 0.02,Vector3(0.13,0.10,1),JADE,true)

func pump() -> String:
	if story != null and pressure == 0:
		story.note("forge_pressure", "锻造记录", "潮力调炉压，三涨一停。既停，针自落入末格。")
	if pressure == 3:
		pressure = 0
		settling = 0
		_face(true)
		_puff(Vector3(25,1,-23), Color("d5f3ffb0"))
		return "过压，泄气阀复位。第三次加压后需停一拍。"
	pressure += 1
	if pressure == 3: settling = 1.35
	_face(false)
	return "锻造记录 · 三涨一停　指针 %d / 4" % pressure

func reset_puzzle() -> void:
	pressure = 0
	settling = 0.0
	misses = 0
	_face(false)

func _face(red: bool) -> void:
	for i in 4:
		_pressure_marks[i].material_override = _material(Color("e44426") if red else (JADE if i < pressure else COPPER))
	_needle.rotation.y = 1.95 if pressure == 0 else 1.23 - (pressure - 1) * 0.82
	world.get_node("Stations/charge").caption = "蓄能完成" if pressure == 4 else "蓄能器 · 三涨一停　%d / 4" % pressure

func _sundial() -> void:
	var dial := _pivot(world.get_node("Stations/reward"), Vector3.UP * 0.91)
	_part(dial,Vector3.ZERO,Vector3(1.52,0.15,1),COPPER,true)
	_part(dial,Vector3.UP * 0.10,Vector3(1.36,0.08,1),BRICK,true)
	for i in 12:
		var tick := _pivot(dial, Vector3.UP * 0.15)
		tick.rotation.y = i * TAU/12
		_part(tick,Vector3(0,0,-0.59),Vector3(0.03,0.01,0.12),GOLD)
	_part(dial, Vector3.UP * 0.32, Vector3(0.09,0.41,1),COPPER,true)
	_shade = _part(dial, Vector3(-0.28,0.155,0), Vector3(0.55,0.024,0.085), INK)
	_lantern = _pivot(dial, Vector3.UP * 0.15)
	_part(_lantern,Vector3(0.72,0.18,0),Vector3(0.22,0.30,1),GOLD,true)
	for h in [0.02,0.35]: _part(_lantern,Vector3(0.72,h,0),Vector3(0.28,0.05,1),COPPER,true)

func turn_dial() -> String:
	if night < 0:
		night = 0
		create_tween().tween_property(_lantern,"rotation:y",PI,0.5)
		return "日入于夜，息而复明。等日影完全消失，再移灯。"
	create_tween().tween_property(_lantern,"rotation:y",0.0,0.5)
	if night < 3.0:
		night = -1
		_shade.scale.x = 1
		_shade.position.x = -0.28
		world.get_node("Stations/reward").caption = "日影锁 · 移灯入夜"
		return "影子还在，日晷已复位。让它在夜里歇足三秒。"
	sundial_open = true
	world.get_node("Stations/reward").caption = "坊主的回信匣"
	if story != null:
		story.grant_token("old_plan")
		story.note("old_plan", "坊主的回信 · 旧图残页", "旧镜室南墙缺了半行字。守镜人，带上这一页试试。\n\n暮入于夜，息而复明。")
	return "回信匣已开，取得旧图残页。"

func _well_wall() -> void:
	# 西壁斜井的层号沿坡面展开，玩家在井沿走动选择层位。
	_wall = _pivot(self,FACE)
	_part(_wall,Vector3(-0.53,0.09,6),Vector3(1.66,0.16,12.85),INK)
	for i in 17:
		var z := i * STEP
		var p := Vector3(-0.56,0.24,z)
		var brick := _pivot(_wall, p)
		_bricks.append(brick)
		_part(brick,Vector3.ZERO,Vector3(1.20,0.14,0.69),BRICK if i%2 else Color("826650"))
		_part(brick,Vector3(-0.49,0.083,0),Vector3(0.095,0.023,0.54),COPPER)
		if i > 0 and i <= 6:
			for side in [-1,1]:
				_part(brick, Vector3(-0.23,0.085,0), Vector3(0.45,0.02,0.055), INK).rotation.y = 0.56*side
		var mark := _label(brick,Vector3(0.25,0.115,0),str(i))
		mark.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		mark.rotation.x = -PI/2
		mark.pixel_size = 0.0105
		mark.modulate = Color.WHITE
	_water = _part(_wall,Vector3.ZERO,Vector3(1.34,0.062,1),Color("206589cf"))
	_tide_mark = _label(_wall,Vector3.ZERO,"")
	_tide_mark.modulate = JADE
	_well = _station("well", FACE, "沿斜井移动")
	_focus = _pivot(_well, Vector3.ZERO)
	for side in [-1,1]:
		_part(_focus, Vector3(-0.56,0.43,side * 0.355),Vector3(1.30,0.04,0.04),GOLD)
	_part(_focus, Vector3(0.054,0.43,0), Vector3(0.06,0.04,0.70),GOLD)
	_label(_wall, Vector3(-0.39,0.85,-0.32), "井口 · 0")
	_label(_wall, Vector3(-0.39,0.85,12.26), "井底 · 16")

func set_line() -> void:
	var line := waterline()
	var z := STEP * line
	_water.scale.z = 12.32 - z
	_water.position = Vector3(-0.56,0.385,z + _water.scale.z * 0.5)
	_tide_mark.position = Vector3(-0.57,0.88,z)
	_tide_mark.text = "水线 %d" % line

func waterline() -> int:
	return 12 if world._storage == world.Storage.RELEASED else (2 if world._high else 8)

func selected_layer() -> int:
	return clampi(roundi((world._player.position.z - FACE.z) / STEP), 0, 16)

func pry() -> String:
	if brick_open or world._storage != world.Storage.RELEASED: return "等检修井泄压。"
	var n := selected_layer()
	if n == 0: return "从水线往上数，井口是第 0 刻。"
	if n >= waterline(): return "这层仍在水中，撬不开。"
	if n <= 6: return "这里早已被王族撬空。"
	var brick := _bricks[n]
	_puff(brick.global_position,BRICK)
	if n != 9:
		misses += 1
		if battle_read: return "只有沙尘。坊主说，从水线往上数第三块。"
		return "沙缚王被惊醒了！战后可回来补撬。" if misses >= 3 else "沙尘松动，井下传来低吼。警戒 %d / 3" % misses
	brick_open = true
	_focus.hide()
	_well.hide()
	brick.create_tween().tween_property(brick,"position:x",-1.78,0.53)
	if story != null:
		story.note("master_badge","坊主工牌","刻度九的暗格里压着一枚工牌。沙缚王发问时，将它递还给他。")
		story.chapter.reveal_lamp()
	else:
		# 独立预览没有主场景的手记系统和灯机演出。
		machine_taken = true
		alarm_read = true
	return "第九层暗格打开！得到坊主工牌，靠近灯机按 E 接过。"

func wake_king() -> bool:
	return world._storage == world.Storage.RELEASED and (alarm_read or misses >= 3)

func ready_to_leave() -> bool:
	return brick_open and machine_taken and alarm_read and battle_read and world._storage == world.Storage.RELEASED and world._progress.is_complete(&"G")

func hand_badge() -> String:
	var king = world.get_campaign_boss()
	if not _badge.visible or king == null: return ""
	king.reminded = true
	_badge.hide()
	if story != null: story.note("recognized","工牌背面","坊主抚平了工牌上的砂砾。「这是我的名字。你看，还有人记得。那就……让我再看看。」")
	return "坊主：「这是我的名字。你看，还有人记得。」他的攻势缓了下来。"

func _river() -> void:
	_jet = _pivot(self,Vector3(0,0.102,TIDE_Z))
	_danger = _label(_jet,Vector3(0,0.45,-1.58),"")
	_shutter = _part(_jet,Vector3(7.60,0.5,0),Vector3(0.21,1.0,3.76),COPPER)
	for side in [-1,1]:
		_part(_jet,Vector3(7.58,0.66,side*1.91),Vector3(0.36,1.32,0.32),BRICK)
		_part(_jet,Vector3(0,0,side*1.76), Vector3(15.15,0.018,0.035), JADE)
	for i in 10:
		_part(_jet,Vector3(0,0.015,-1.65+i*0.36), Vector3(14.65,0.016,0.255), Color("2d9ca3a9"))
	_jet.hide()

func advance(delta: float) -> void:
	if world._player.is_dead(): return
	if settling > 0:
		settling = maxf(0,settling - delta)
		if settling <= 0:
			pressure = 4
			world._storage = world.Storage.STORED
			_face(false)
			world._refresh_world()
			world.feedback.emit("压力稳定在第四格。可拉西侧手柄，再降潮。")
	if not sundial_open and night >= 0:
		night = minf(3.0, night + delta)
		_shade.scale.x = maxf(0.001,1.0 - night/3)
		_shade.position.x = -0.28 * _shade.scale.x
		world.get_node("Stations/reward").caption = "影已消 · 移灯复明" if night == 3 else "入夜 · 让日影消失"
	if not brick_open:
		var n := selected_layer()
		_well.position.z = FACE.z + n * STEP
		_well.caption = "撬开井壁 · 第 %d 层" % n
		_focus.visible = world._player.position.distance_to(_well.position) < 2.3
	var king = world.get_campaign_boss()
	if world._active_room != &"G" or king == null or king.is_dead():
		_jet.hide()
		_badge.hide()
		return
	_badge.visible = king._phase_two and brick_open and not king.reminded
	_badge.position = world._player.position
	clock += delta
	_jet.show()
	var rhythm := fmod(clock, 7.5)
	var flowing := rhythm >= 4.5
	_shutter.position.y = 0.5 + smoothstep(4.05,4.8,rhythm)
	for i in range(6,16):
		var stream := _jet.get_child(i) as Node3D
		stream.visible = flowing
		stream.position.x = fmod(2.25 - rhythm * 2.8 + i * 0.14,0.74)
	if flowing and absf(king.position.z-TIDE_Z) <= 1.82 and _wash_pulse != floori(clock/7.5):
		_wash_pulse = floori(clock/7.5)
		king.washed = 8.0
		world.feedback.emit("涨潮冲掉了沙甲。八秒内伤害翻倍！")
	_danger.text = ("沙甲剥落  %.1f" % king.washed) if king.washed > 0 else ("潮水冲刷" if flowing else "引他入槽 · 涨潮 %.1f" % (4.5-rhythm))
