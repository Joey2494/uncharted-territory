extends Node3D
## 日晷观测站共享地图。门、支线和终点共用同一局的物理与进度状态。
const Keys = preload("res://scripts/integration/game_controls.gd")
const CHARACTERS := preload("res://scenes/player/character_catalog.gd")
const STATION := preload("res://scenes/dungeon/level03/tide_station.gd")
const CATALOG := preload("res://data/item_catalog.gd")
const Rewards := preload("res://data/reward_balance.gd")
const PLAN := preload("res://scenes/dungeon/level04/observatory_plan.gd")
const MAIN := ["A","B","C","E","F","H","I","J"]
const EDGES := PLAN.LINKS
const NAMES := PLAN.NAMES
# 休整间设在现有桥面上，不改变十二个任务房间的编号和关卡完成度。
const REST_LANDINGS := {
	"DF":[Vector2(-44,-65), "检修间", "配重井的掩体会落到栈道上。靠掩体挡光，等傀儡收手再靠近。"],
	"FH":[Vector2(-25,-96), "观测间", "百叶先横扫，再锁定。看地面影子越过栏线再走，鸦群散开时留在空隙。"],
	"HI":[Vector2(-6,-129), "穹顶前室", "先避开飞刺，别急着贴近。等地刺冒出再走向黎，收招后有一段空当。"]
}
var _rested := {}

signal feedback(message: String)
signal completed
signal failed
signal needle_folded

@onready var player := $Player
@onready var layout := $Layout
@onready var inventory := $Player/ItemInventory
@onready var combat := $Combat
@onready var puzzles := $Puzzles
@onready var mail := $Mail
var current_room := ""
var visited := {}
var finished := false
var death_is_recoverable := false
var won := false
var elapsed := 0.0
var _gate_state := {}
var _labels := {}
var _wing_lights := -1
var _relight_briefed := false
var _trial_greeted := false
var _mirror_handle: Node3D
var _light_handle: Node3D
@onready var trial := preload("res://scenes/dungeon/level04/star_trial.gd").new()
@onready var needle := preload("res://scenes/dungeon/level04/observatory_needle.gd").new()

func _ready() -> void:
	player.floor_contact_recovery_enabled = true
	$Camera3D.set_safe_frame(Rect2(0.04,0.18,0.91,0.74))
	layout.build()
	_build_landings()
	puzzles.setup(self)
	combat.setup(self)
	mail.setup(self)
	for data in [["left","D",-4.0,2.0,"左链轮"],["right","D",-4.0,-2.0,"右链轮"],
			["supply","H",3.0,5.5,"急救药箱"],["shutter","I",6.0,0.0,"百叶换向杆"]]:
		var at: Vector3 = layout.room_center(data[1]) + Vector3(data[2],0,data[3])
		var station := add_station(data[0], at, data[4])
		var handle = layout.block(station, Vector3(0,0.85,0),Vector3(0.22,0.56,0.22),Color("#e1aa63"))
		handle.rotation.z = -0.42
	var console := add_station(&"needle",layout.room_center("J")+Vector3(1.22,0,-1.95),"供光通道 · 与黎交谈")
	var mirror := add_station(&"unseal",layout.room_center("J")+Vector3(-1.54,0,-2.35),"解除镜阵")
	_mirror_handle = _lever(mirror,Color("86d4dc"))
	_light_handle = _lever(console,Color("ffcc78"))
	trial.name = "HandoverStars"
	add_child(trial)
	trial.setup(self)
	needle.name = "BeaconLift"
	add_child(needle)
	needle.build(layout,console)
	needle.folded.connect(_depart)

	combat.feedback.connect(note)
	combat.battle_started.connect(_battle_started)
	combat.battle_cleared.connect(_battle_cleared)
	combat.cage_landed.connect(_cage_landed)
	puzzles.progress_changed.connect(_puzzle_changed)
	player.run_failed.connect(_die)
	_refresh_gates()

func _lever(station: Node3D, tint: Color) -> Node3D:
	var hinge := Node3D.new()
	station.add_child(hinge)
	hinge.position = Vector3.UP * 0.65
	hinge.rotation.x = -0.55
	for side in [-1,1]:
		layout.block(station,Vector3(side*0.20,0.66,0),Vector3(0.12,0.31,0.32),Color("977a58"))
	layout.block(hinge,Vector3(0,0.35,0),Vector3(0.09,0.70,0.09),Color("bea579"))
	layout.block(hinge,Vector3(0,0.74,0),Vector3(0.50,0.13,0.13),tint,true)
	return hinge

func _battle_started(id: String) -> void:
	layout.seal_room(id,true)
	note("%s封场 · 清除守卫" % NAMES[id])

var after_battle: Callable

func _battle_cleared(id: String) -> void:
	if after_battle.is_valid():
		after_battle.call(id, _release_room.bind(id))
	else:
		_release_room(id)

func _release_room(id: String) -> void:
	layout.seal_room(id,false)
	if id == "F":
		puzzles.restore_comparison_lamp()
	_refresh_gates()
	Rewards.spawn_task(self, "observatory_encounter_" + id, "l4_" + id, layout.room_center(id) + Vector3(0, 0.05, 3))
	var message := "%s清场 · 通路已开放" % NAMES[id]
	if id == "F":
		message += "。横桥通往 E，读片台已恢复供电。" if not puzzles.calibrated else "。北侧试车门已开。"
	elif id == "H":
		message += "。试车台已安全，可取东南药箱、查看手记，再过北桥迎接黎的试炼。"
	note(message)

## 面板操作会暂停世界，校准和显影直接通知门锁，离台后即可通行。
func _puzzle_changed() -> void:
	if puzzles.calibrated and not combat.is_clear("F"):
		combat.light_reinforcement_window()
	_refresh_gates()

func _cage_landed(first_placement: bool) -> void:
	if first_placement:
		_refresh_gates()
	note("吊笼已降在%s廊。" % ("左" if combat.cage_side < 0 else "右"))
	_claim_rigging()

func _claim_rigging() -> void:
	if combat.is_clear("F") and not inventory.has_claimed("observatory_rigging"):
		claim("observatory_rigging",{},"检修完成 · 获得金币 ×12",12)

## 地图和实体门共用开放条件。战斗封场独立于永久解锁，优先显示当前的封场原因。
func passage_lock_reason(edge: String) -> String:
	if edge.length() != 2: return "无通路"
	if edge not in EDGES: edge = edge[1] + edge[0]
	if edge not in EDGES: return "无通路"
	if combat.active_room != "" and edge.contains(combat.active_room):
		return "%s封场 · 清除守卫" % NAMES[combat.active_room]
	return _progress_lock_reason(edge)

## 同一条桥可以同时有桥中的进度闸和门槛处的战斗封条。
func map_locks(edge: String) -> Array[Dictionary]:
	var locks: Array[Dictionary] = layout.passage_locks(edge[0],edge[1])
	for lock in locks:
		var room: String = lock.room
		var reason := _progress_lock_reason(edge) if room == "" else ""
		if room != "" and combat.active_room == room:
			reason = "%s封场 · 清除守卫" % NAMES[room]
		lock.reason = reason if reason != "" else "闸门升起中"
		lock.id = edge
		lock.open = false
	return locks

func _progress_lock_reason(edge: String) -> String:
	match edge:
		"BC":
			if not combat.is_clear("B"): return "待清除 B 装卸场守卫"
		"EF":
			if not puzzles.calibrated and not combat.is_clear("F"): return "校准 E 或清除 F 后开放横桥"
		"EK":
			if not puzzles.calibrated: return "待校准 E 曝光柜"
			if not puzzles.ledger_open: return "待解开 E 东侧白鸦账本"
		"DF":
			if not combat.is_clear("D"): return "先清除 D 守卫，再落下吊笼"
			if not combat.cage_placed: return "待 D 吊笼落位"
		"FG","GE":
			if not combat.is_clear("F"): return "待清除 F 栈道守卫"
		"FH","EH":
			if not puzzles.calibrated and not combat.is_clear("F"): return "待校准 E 曝光柜、清除 F 栈道守卫"
			if not puzzles.calibrated: return "待校准 E 曝光柜"
			if not combat.is_clear("F"): return "待清除 F 栈道守卫"
		"HI","HL","LI":
			if not combat.is_clear("H"): return "待清除 H 试车场守卫"
			if edge == "LI" and not puzzles.film_developed: return "待 L 灯台显影"
		"IJ":
			if not combat.is_clear("I"): return "待通过黎的试炼，击败尖蓟近卫"
	return ""

func _refresh_gates() -> void:
	# 显影完成时灯台面板仍暂停世界。实体闸恢复处理后再记录其授权，避免漏掉开门动画。
	if not can_process(): return
	var powered: bool = combat.is_clear("F")
	var wing_lights := int(puzzles.calibrated) + 2 * int(powered)
	if wing_lights != _wing_lights:
		_wing_lights = wing_lights
		layout.set_wing_lights(puzzles.calibrated,powered)
	for edge: String in EDGES:
		var opened := _progress_lock_reason(edge).is_empty()
		if _gate_state.get(edge) != opened:
			_gate_state[edge] = opened
			layout.set_passage(edge[0],edge[1],opened)

func add_station(id: StringName, point: Vector3, hint: String) -> Node3D:
	var station := STATION.new()
	station.name = id
	station.action = id
	station.level = self
	station.caption = hint
	station.position = point
	$Stations.add_child(station)
	layout.solid(station,Vector3(0,0.27,0),Vector3(0.86,0.54,0.86),Color("#364c59")).name = "Body"
	var label: Label3D = layout.caption(station,hint,Vector3(0,1.65,0))
	label.pixel_size = 0.006
	label.visible = false
	_labels[station] = label
	return station

func retry_checkpoint(point: Vector3) -> Vector3:
	trial._reset()
	combat.suspend_battle()
	return point

func is_combat_active() -> bool:
	return combat.active_room != ""

func station_available(id: StringName) -> bool:
	if finished or not is_node_ready() or not can_process() or player.is_dead(): return false
	if is_combat_active() and id != &"shutter": return false
	if id == &"needle": return combat.is_clear("I") and layout.passage_open("I","J") and is_player_in_exit_area()
	if needle.is_folding: return false
	if id == &"unseal": return combat.is_clear("I") and layout.passage_open("I","J")
	if String(id).begins_with("p_"): return puzzles.available(id)
	if String(id).begins_with("mail_"): return mail.available(id)
	match id:
		&"left",&"right": return combat.is_clear("D") and combat.active_room == ""
		&"supply": return not inventory.has_claimed("observatory_aid")
		&"shutter": return combat.shutter_available()
	return false

func use_station(id: StringName) -> bool:
	if not station_available(id): return false
	if String(id).begins_with("p_"):
		var used: bool = puzzles.interact(id)
		_refresh_gates()
		return used
	if String(id).begins_with("mail_"): return mail.interact(id)
	match id:
		&"unseal":
			var rejection := "黎拦住拉杆。「现在还不行。镜阵守着灯芯，先开另一侧的供光通道。」"
			var recoil := _mirror_handle.create_tween().set_trans(Tween.TRANS_SINE)
			recoil.tween_property(_mirror_handle,"rotation:x",0.13,0.21)
			recoil.tween_property(_mirror_handle,"rotation:x",-0.55,0.38)
			note(rejection)
			if puzzles.story != null: puzzles.story.note("mirror_refusal","解除镜阵",rejection)
			return true
		&"needle":
			if not _relight_briefed:
				var body := preload("res://scripts/integration/expedition_text.gd").LIGHT_DISCLOSURE
				if puzzles.story != null:
					if puzzles.story.has_token("bone_sample"):
						body = "黎拿起骨纹切片。「你在矿里就摸到了。」\n\n" + body
					puzzles.story.note("star_coal","最后一车库存",body)
					return puzzles.story.choose("黎 · 供光通道",body,["只烧库存，拉下供光杆","先看看另一根拉杆"],_confirm_light)
				_relight_briefed = true
				$Stations/needle.caption = "确认使用库存点亮圣灯"
				note(body)
				return true
			_start_lighting()
			return true
		&"left",&"right":
			var side := -1 if id == &"left" else 1
			var already_placed: bool = combat.cage_side == side
			if not combat.set_cage(side):
				note("吊笼暂不能移位，请先让出停靠区。")
				return false
			if combat.requested_cage_side != combat.cage_side:
				note("已挂好链轮，吊笼将在停靠区腾空后落下。")
			elif already_placed:
				note("吊笼停在%s廊。" % ("左" if side < 0 else "右"))
				_claim_rigging()
			return true
		&"supply": return claim("observatory_aid",{CATALOG.HEALTH_POTION:1},"已收起生命药剂 · " + Keys.caps("R 使用"))
		&"shutter": return combat.operate_shutter()
	return false

func _confirm_light(answer: int) -> void:
	if answer != 0 or finished or not station_available(&"needle"): return
	_relight_briefed = true
	_start_lighting()

func _start_lighting() -> void:
	if not needle.is_folding:
		player.velocity = Vector3.ZERO
		player.set_physics_process(false)
		$Stations/needle.caption = "跳过点灯演出"
		_light_handle.create_tween().tween_property(_light_handle,"rotation:x",0.86,0.42)
		note(Keys.text("星煤入炉，灯机调压。黎开启镜阵供光，圣灯缓缓亮起。再按 E 可跳过。"))
	needle.fold()

func claim(key: String, items: Dictionary, success: String, coins := 0) -> bool:
	if inventory.grant_reward(key,items,coins):
		note(success)
		return true
	note("背包已满，物资仍留在原处。")
	return false

func note(message: String) -> void:
	feedback.emit(message)

func optional_done(id: String) -> bool:
	match id:
		"D": return combat.cage_placed
		"G": return mail.chosen()
		"K": return puzzles.mirror_read
		"L": return puzzles.film_claimed
	return false

func optional_count() -> int:
	var count := 0
	for id in ["D","G","K","L"]:
		if optional_done(id): count += 1
	return count

func side_hint() -> String:
	match current_room:
		"D": return "支线 · 检修左右链轮，选择 F 的掩体位置"
		"G": return "支线 · 左侧取等值补给包，或右侧寄到穹顶领复活卡"
		"K": return "支线 · 在南壁读镜文，星图架可重看"
		"L": return "支线 · 用三张试片找出按下快门的人"
	return ""

func objective() -> String:
	if combat.active_room != "":
		return "%s · 清场   场内守卫 %d" % [NAMES[combat.active_room],combat.enemy_count()]
	if not combat.is_clear("B"): return "北行去 B 装卸场，清除守卫"
	if not puzzles.calibrated and not combat.is_clear("F"): return "东 · 校准 E 曝光柜　　西 · 清除 F 栈道守卫"
	if not puzzles.calibrated:
		if current_room == "E": return "在读片台对照曝光片，再校准本室记录柜"
		return ("过横桥去东翼 E" if current_room == "F" else "前往东翼 E") + " · 校准曝光记录柜"
	if not combat.is_clear("F"):
		if current_room == "F": return "在观察窗查看增援侧，跨入栈道内场清除守卫"
		return ("过横桥去西翼 F" if current_room == "E" else "前往西翼 F") + " · 清除栈道守卫"
	if not combat.is_clear("H"): return "两侧试车门已开 · 前往 H 观察扫光，跨内线迎战"
	if not combat.is_clear("I"): return "去 I 主穹顶，接受黎的试炼"
	return "穿过北门，在 J 右侧供光通道点灯"

func _build_landings() -> void:
	for link: String in REST_LANDINGS:
		var room := Node3D.new()
		room.name = "Rest"+link
		layout.get_node(link).add_child(room)
		var centre: Vector2 = REST_LANDINGS[link][0]
		room.position = Vector3(centre.x,0,centre.y)
		var gold := Color("d59f5a")
		var teal := Color("6fe3d2")
		for side in [-1,1]:
			layout.solid(room,Vector3(side*2.1,0.45,0),Vector3(.18,.88,3.85),Color("2a4351"))
			layout.block(room,Vector3(side*2.1,.94,0),Vector3(.19,.055,3.9),gold)
			for end in [-1,1]:
				layout.block(room,Vector3(side*2.1,1.19,end*1.9),Vector3(.22,.44,.22),teal,true)
			layout.block(room,Vector3(0,.025,side*1.95),Vector3(4.2,.025,.07),gold)
		layout.ground_label(room,REST_LANDINGS[link][1],Vector2.ZERO,teal)

func _visit_landing() -> void:
	if current_room != "" or is_combat_active(): return
	for link: String in REST_LANDINGS:
		if _rested.has(link): continue
		var here := Vector2(player.position.x,player.position.z)
		var at: Vector2 = REST_LANDINGS[link][0]
		if absf(here.x-at.x)>2.5 or absf(here.y-at.y)>2.2: continue
		_rested[link] = true
		var title: String = REST_LANDINGS[link][1]
		var tip: String = REST_LANDINGS[link][2]
		if puzzles.story != null: puzzles.story.note("observatory_stop_"+link,title,tip)
		note("%s · 安全休整，按 %s 回看手记。%s" % [title,Keys.key("open_journal"),tip])

func _record_location() -> void:
	current_room = layout.room_at(player.position)
	if current_room != "":
		if not visited.has(current_room) and current_room in ["A", "C", "E", "G", "K", "L"]:
			var offset: Vector3 = {"G":Vector3(0, 0.05, -5.4), "K":Vector3(0, 0.05, 5), "L":Vector3(0, 0.05, -4)}.get(current_room, Vector3(2, 0.05, 2.5))
			Rewards.scatter(self, "observatory_random:" + current_room, 4, layout.room_center(current_room) + offset)
		visited[current_room] = true

func _physics_process(delta: float) -> void:
	if finished or player.is_dead(): return
	elapsed += delta
	_record_location()
	_visit_landing()
	if current_room == "K" and not player.has_meta("arrival_protection"): puzzles.read_mirror()
	if puzzles.modal_open(): return
	var encounter_room := current_room
	match current_room:
		"D": if not combat.is_clear("B"): encounter_room = ""
		"F": if not combat.is_clear("B"): encounter_room = ""
		"H": if not combat.is_clear("F") or not puzzles.calibrated: encounter_room = ""
		"I": if not combat.is_clear("H"): encounter_room = ""
	if current_room == "I" and puzzles.ledger_open and not _trial_greeted:
		_trial_greeted = true
		var line := "黎：「你翻过白鸦的账本了。下潜队等了八十七年，别再让他们多等一夜。」"
		note(line)
		if puzzles.story != null: puzzles.story.note("ledger_before_trial","试炼之前",line)
	combat.update_room(encounter_room,delta)
	if not player.has_meta("arrival_protection"): trial.advance(delta)
	if finished: return
	mail.advance(delta)
	_refresh_gates()
	for station: Node3D in _labels:
		_labels[station].visible = player.position.distance_squared_to(station.position) < 18.0 and (not is_combat_active() or station.is_in_group("combat_story_interaction"))

func _depart() -> void:
	if finished or player.is_dead(): return
	finished = true
	won = true
	combat.stop()
	needle_folded.emit()
	completed.emit()

func return_postcard() -> String:
	return preload("res://scripts/integration/expedition_text.gd").SUMMARIES[3]

## 到达升降台中央的同一组几何边界也供战役结算独立复核。
func is_player_in_exit_area() -> bool:
	var point: Vector3 = player.position - layout.room_center("J")
	return layout.room_at(player.position) == "J" and absf(point.x) < 1.9 and absf(point.z + 1.8) < 1.3 and absf(point.y) < 1.2

func _die() -> void:
	if death_is_recoverable: return
	if finished: return
	finished = true
	combat.stop()
	failed.emit()
