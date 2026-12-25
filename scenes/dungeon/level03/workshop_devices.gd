extends Node3D
## 探索装置及战斗引水。所有计时跟随游戏暂停，进度只属于本局。
const Keys = preload("res://scripts/integration/game_controls.gd")
const Station = preload("res://scenes/dungeon/level03/tide_station.gd")
const FACE := Vector3(-6.75, 0, -31)
const STEP := 0.75
const TIDE_Z := -25.0
const TIDE_PERIOD := 7.5
const FLOW_START := 4.5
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
var _drawer: Node3D
var _notches: Array[MeshInstance3D] = []
var _warning := AudioStreamPlayer.new()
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
var sandbox: CanvasLayer
var _pulse_dials: Array[Node3D] = []
var _pulse_labels: Array[Label3D] = []
var _pulse_lights: Array[MeshInstance3D] = []
var _arms: Array[Node3D] = []

func setup(host: Node3D) -> void:
	world = host
	_sample = _pivot(world.get_node("Stations/model"),Vector3(0,1,0))
	_sample_paths()
	_gauge()
	_sundial()
	_well_wall()
	_warning_voice()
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
	_part(_sample,Vector3.ZERO,Vector3(2.18,0.11,1.19),INK)
	for z in [-0.41,-0.15,0.12,0.39]:
		_part(_sample,Vector3(0,0.12,z),Vector3(0.19,0.12,0.19),COPPER)
	for side in [-1,1]:
		var arm := _pivot(_sample, Vector3(side * 0.42,0.065,0))
		_arms.append(arm)
		for tile in [Vector2(0,0.12),Vector2(0,-0.15),Vector2(side*0.42,0.12 if side<0 else -0.15)]:
			var pos := Vector3(tile.x,0.08,tile.y)
			_part(arm,pos,Vector3(0.26,0.14,0.22),GOLD if side == -1 else JADE)
		arm.scale.y = 1.0 if side < 0 else 0.03

func preview() -> String:
	turn_model()
	if story != null:
		if sandbox == null:
			sandbox = preload("res://scenes/dungeon/level03/workshop_model.gd").new()
			add_child(sandbox)
		sandbox.present(self)
		return "检修沙盘 · 仅预览通路，不改变潮位。"
	return "高潮 · 东栈 E 浮起，可去 F 蓄能，H 取回信。西沟淹没。" if _sample_high else "低潮 · 西沟 C 取铜，D 设方向，I 泄压。东栈沉下。"

func turn_model() -> void:
	_sample_high = not _sample_high
	for i in 2:
		var arm := _arms[i]
		arm.create_tween().tween_property(arm,"scale:y",1.0 if (i == 1) == _sample_high else 0.03,0.30)
	world.get_node("Stations/model").caption = "预览低潮" if _sample_high else "预览高潮"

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
	var box := world.get_node("Stations/reward")
	for side in [-1,1]:
		_part(box,Vector3(side*0.57,0.42,0),Vector3(0.13,0.68,1.04),COPPER)
	_part(box,Vector3(0,0.46,0.47),Vector3(1.18,0.45,0.05),INK)
	_drawer = _pivot(box,Vector3(0,0.44,0.48))
	_part(_drawer,Vector3(0,0,0.035),Vector3(1.04,0.36,0.055),BRICK)
	_part(_drawer,Vector3(0,0,0.1),Vector3(0.39,0.07,0.10),GOLD)
	_part(_drawer,Vector3(0,-0.085,-0.27),Vector3(1.00,0.12,0.58),COPPER)
	_part(_drawer,Vector3(0,0.042,-0.27),Vector3(0.84,0.025,0.47),Color("f0d5a2"))
	for i in 4:
		_part(_drawer,Vector3(0,0.06,-0.42+0.08*i),Vector3(0.52,0.015,0.015),INK)
	var dial := _pivot(box, Vector3.UP * 0.91)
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
	for i in 3:
		_notches.append(_part(dial,Vector3(-0.18+0.18*i,0.119,0.69),Vector3(0.10,0.10,0.095),INK))
	_label(dial,Vector3(-1.17,0.12,0.01),"入夜").pixel_size = 0.006
	_label(dial,Vector3(1.17,0.12,0.01),"复明").pixel_size = 0.006

func turn_dial() -> String:
	if night < 0:
		night = 0
		_shade.hide()
		create_tween().tween_property(_lantern,"rotation:y",PI,0.5)
		return "影子消失了。灯座上有三道短线。"
	create_tween().tween_property(_lantern,"rotation:y",0.0,0.5)
	if night < 3.0:
		night = -1
		_shade.show()
		for notch in _notches: notch.material_override = _material(INK)
		world.get_node("Stations/reward").caption = "日影锁 · 移灯入夜"
		return "影子还在，日晷已复位。让它在夜里歇足三秒。"
	sundial_open = true
	_shade.show()
	_drawer.create_tween().tween_property(_drawer,"position:z",1.05,0.62).set_trans(Tween.TRANS_SINE)
	world.get_node("Stations/reward/Caption").text = "回信匣 · 旧图残页"
	world.get_node("Stations/reward").caption = "坊主的回信匣"
	if story != null:
		story.grant_token("old_plan")
		story.note("old_plan", "坊主的回信 · 旧图残页", "旧镜室南墙缺了半行字。守镜人，带上这一页试试。\n\n暮入于夜，息而复明。")
	return "回信匣已开，取得旧图残页。"

## 用降调喉音和低通砂噪作井底回响。静音时可看松动的沙尘与刻度提示。
func _warning_voice() -> void:
	var growl := AudioStreamWAV.new()
	growl.format = AudioStreamWAV.FORMAT_16_BITS
	growl.mix_rate = 16000
	var samples := PackedByteArray()
	samples.resize(2*growl.mix_rate)
	var phase := 0.0
	var hiss := 0.0
	var noise := RandomNumberGenerator.new()
	noise.seed = 39
	for i in growl.mix_rate:
		var t := float(i)/growl.mix_rate
		var envelope := smoothstep(0,0.09,t)*(1.0-smoothstep(0.35,1.0,t))
		phase += TAU*(96.0-40*t+4.2*sin(39*t))/growl.mix_rate
		hiss = lerpf(hiss,noise.randf_range(-1,1),0.17)
		var voice := (sin(phase)+0.48*sin(phase*2.04)+0.36*sin(phase*3.91))*(0.8+0.2*sin(85*t))
		samples.encode_s16(i*2,int(10500*envelope*(voice+0.8*hiss)))
	growl.data = samples
	_warning.stream = growl
	if AudioServer.get_bus_index("SFX") >= 0: _warning.bus = "SFX"
	add_child(_warning)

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
	var hint := line == 12 and misses >= 3 and not brick_open
	_tide_mark.text = "水线 12 · 往上数三层" if hint else "水线 %d" % line
	_bricks[9].get_child(0).material_override = _material(JADE if hint else BRICK)

func waterline() -> int:
	# 泄压后仍允许临时升潮回访花园。回流阀留在开启位，下次退潮自动降到检修线。
	if world._high: return 2
	return 12 if world._storage == world.Storage.RELEASED else 8

func selected_layer() -> int:
	return clampi(roundi((world._player.position.z - FACE.z) / STEP), 0, 16)

func pry() -> String:
	if brick_open or world._storage != world.Storage.RELEASED: return "等检修井泄压。"
	if world._high: return "高潮淹没了井壁。回中央潮井退潮，再按遗书找暗格。"
	var n := selected_layer()
	if n == 0: return "从水线往上数，井口是第 0 刻。"
	if n >= waterline(): return "这层仍在水中，撬不开。"
	if n <= 6: return "这里早已被王族撬空。"
	var brick := _bricks[n]
	_puff(brick.global_position,BRICK)
	if n != 9:
		misses = mini(3,misses+1)
		_warning.pitch_scale = 0.89+misses*0.065
		_warning.play()
		if misses == 3:
			set_line()
			return "沙尘落下，水线以上第三块砖露出暗纹。"
		return "只有一层浮沙。看看检修水线，沿井壁往上找。"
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
	return Keys.text("第九层暗格打开！得到坊主工牌，靠近灯机按 E 接过。")

func wake_king() -> bool:
	return world._storage == world.Storage.RELEASED and alarm_read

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

## 潮尺的长针表示实际水位，旁边短针与 G 的小潮门共用从入关起运行的时钟。
func add_pulse_dial(gauge: Node3D) -> void:
	var base := _pivot(gauge, Vector3(0,0.095,-0.55))
	_part(base, Vector3.ZERO, Vector3(1.86,0.065,0.23), INK)
	_part(base, Vector3(0.48,0.042,0), Vector3(0.64,0.022,0.15), JADE)
	_pulse_dials.append(_part(base, Vector3(-0.8,0.08,0), Vector3(0.07,0.07,0.26),GOLD))
	_pulse_lights.append(_part(base,Vector3(1.06,0.12,0),Vector3(0.24,0.22,0.24),INK,true))
	var legend := _label(base, Vector3(0,0.53,0),"")
	legend.pixel_size = 0.007
	_pulse_labels.append(legend)

func _advance_tide(delta: float) -> void:
	clock += delta
	var rhythm := fmod(clock, TIDE_PERIOD)
	var flowing := rhythm >= FLOW_START
	for i in _pulse_dials.size():
		_pulse_dials[i].position.x = -0.80 + 1.60 * rhythm / TIDE_PERIOD
		var countdown := (TIDE_PERIOD if flowing else FLOW_START) - rhythm
		_pulse_labels[i].text = ("小潮门 · 冲刷 %.1f" if flowing else "小潮门 · 涨潮前 %.1f") % countdown
		_pulse_labels[i].modulate = JADE if flowing else GOLD
		_pulse_lights[i].material_override = _material(JADE if flowing else INK)
	var king = world.get_campaign_boss()
	var in_battle: bool = world._active_room == &"G" and king != null and not king.is_dead()
	_jet.visible = world._storage == world.Storage.RELEASED and not world._high
	_badge.visible = in_battle and king._phase_two and brick_open and not king.reminded
	if _badge.visible: _badge.position = world._player.position
	if not _jet.visible: return
	_shutter.position.y = 0.5 + smoothstep(FLOW_START-0.45,FLOW_START+0.3,rhythm) * (1.0-smoothstep(TIDE_PERIOD-0.25,TIDE_PERIOD,rhythm))
	for i in range(6,16):
		var stream := _jet.get_child(i) as Node3D
		stream.visible = flowing
		stream.position.x = fmod(2.25 - rhythm * 2.8 + i * 0.14,0.74)
	_danger.text = "潮水冲刷" if flowing else "小潮门 · 涨潮前 %.1f" % (FLOW_START-rhythm)
	if not in_battle: return
	var pulse := floori(clock/TIDE_PERIOD)
	if flowing and absf(king.position.z-TIDE_Z) <= 1.82 and _wash_pulse != pulse:
		_wash_pulse = pulse
		king.washed = 8.0
		world.feedback.emit("涨潮冲掉了沙甲。八秒内伤害翻倍！")
	if king.washed > 0:
		_danger.text = "沙甲剥落  %.1f" % king.washed
	elif not flowing:
		_danger.text = "引他入槽 · 涨潮 %.1f" % (FLOW_START-rhythm)

func advance(delta: float) -> void:
	if world._player.is_dead(): return
	_advance_tide(delta)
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
		for i in 3:
			_notches[i].material_override = _material(JADE if night >= i+1 else INK)
		world.get_node("Stations/reward").caption = "三息已过 · 移灯复明" if night == 3 else "日影消失 · %d 道短线亮起" % floori(night)
	if not brick_open:
		var n := selected_layer()
		_well.position.z = FACE.z + n * STEP
		_well.caption = "高潮 · 回中央潮井退潮" if world._high else "撬开井壁 · 第 %d 层" % n
		_focus.visible = world._player.position.distance_to(_well.position) < 2.3
