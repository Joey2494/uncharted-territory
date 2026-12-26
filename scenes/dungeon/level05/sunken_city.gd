extends Node3D
const Keys = preload("res://scripts/integration/game_controls.gd")
## 沉没王城的留影机关、战斗和冠后对话共同决定通路。

signal room_changed(room_name: String, visited_count: int)
signal progression_feedback(message: String)
signal dialogue(speaker: String, line: String)
signal exit_reached
signal exit_unlocked
signal exit_opening_started

const Layout = preload("res://scenes/dungeon/level05/sunken_city_layout.gd")
const Decor = preload("res://scenes/dungeon/level05/palace_decor.gd")
const Siphon = preload("res://scenes/dungeon/level05/light_siphon.gd")
const Rehearsal = preload("res://scenes/dungeon/level05/palace_rehearsal.gd")
const RehearsalView = preload("res://scenes/dungeon/level05/palace_rehearsal_view.gd")
const Station = preload("res://scenes/dungeon/level05/palace_station.gd")
const PalaceLamp = preload("res://addons/ziyuan_level05/palace_lamp.gd")
const Gate = preload("res://scenes/dungeon/components/ProgressionGate.tscn")
const Items = preload("res://data/item_catalog.gd")
const ProgressView = preload("res://scenes/dungeon/level05/palace_progress_view.gd")
const STATIONS := {
	&"lamp": [Vector2(2.2, 15.4), "点亮前庭宫灯", &"lamp"],
	&"cache": [Vector2(28.0, 1.9), "取用救援龛补给", &"chest"],
	&"collection": [Vector2(-30.3, -10.2), "打开藏品箱", &"chest"],
	&"west_latch": [Vector2(-21.5, -6.65), "从背面打开宴厅北门", &"lever"],
	&"watch_lamp": [Vector2(-3.6, -47.2), "补亮祭灯所宫灯", &"lamp"],
	&"store": [Vector2(-20, -51.4), "开启储烬箱", &"chest"],
	&"king_left": [Vector2(-4.05, -88.4), "补亮西侧宫灯", &"lamp"],
	&"king_right": [Vector2(4.1, -88.4), "补亮东侧宫灯", &"lamp"],
	&"verdict": [Vector2(4.75, -95.7), "调查碎裂的日蚀冠", &"crown"],
}
const CACHES := {
	&"cache": {Items.HEALTH_POTION: 1},
	&"collection": {Items.HEALTH_POTION: 1, Items.GUARD_RUNE: 1, Items.ENERGY_POTION: 1},
	&"store": {Items.ATTACK_RUNE: 1, Items.ENERGY_POTION: 2},
}

@onready var player: CharacterBody3D = $Player
@onready var combat = $Combat
@onready var architecture: Node3D = $Architecture
var player_inventory: Node
var gates := {}
var stations := {}
var lamps := {}
var claimed := {}
var visited := {}
var lesson := Rehearsal.new(Rehearsal.LESSON)
var trial := Rehearsal.new(Rehearsal.PALACE)
var gallery := Siphon.new()
var inspect_verdict: Callable
var active := false
var lamp_lit := false
var revelation_confirmed := false
var west_link_opened := false
var finished := false
var death_is_recoverable := true
var _current_room: StringName
var _board_by_station := {}
var _imprint_index := {}
var _rehearsal_views := {}
var _store_light: MeshInstance3D
var side_lamps := {}
var lit_side := -1
var ritual := preload("res://scenes/dungeon/level05/royal_ritual.gd").new()
var throne := preload("res://scenes/dungeon/level05/throne_lighting.gd").new()
var story: Node

func _ready() -> void:
	player_inventory = player.get_node("ItemInventory")
	Layout.build(architecture)
	Decor.build(architecture)
	for id: StringName in Layout.ROOMS:
		var marker := Marker3D.new()
		marker.name = id
		var center := Rect2(Layout.ROOMS[id]).get_center()
		marker.position = Vector3(center.x, 0, center.y)
		$Rooms.add_child(marker)
	for id: StringName in Layout.GATES: _add_gate(id)
	for id: StringName in STATIONS:
		if id != &"verdict": _add_station(id, STATIONS[id])
	_build_rehearsal(lesson)
	_build_rehearsal(trial)
	for side in [2,4]:
		var lamp := PalaceLamp.new()
		lamp.charge = 0.0
		lamp.position = Vector3(-3.5,0,-52.0) if side == 2 else Vector3(3.72,0,-54.25)
		lamp.name = "WestVotive" if side == 2 else "EastVotive"
		architecture.add_child(lamp)
		side_lamps[side] = lamp
	for p in [Vector3(-19.75,0,-9.2),Vector3(26.6,0,5.6),Vector3(-5.55,0,-16.3)]:
		RehearsalView.build_hint(architecture,p)
	gallery.build(architecture, Rect2(12.17, -13.5, 10.66, 24.6))
	_store_light = Layout.block(architecture, Vector3(-10.5, 0.045, -50.0), Vector3(12.2, 0.045, 0.18), Color("#8fc6a6"), true)
	_store_light.hide()
	_sign("← 宴厅 · 可选", Vector3(-4.25, 0.5, 13.5))
	_sign("主线 · 取灯谱 →", Vector3(4.4, 0.5, 13.5))
	_sign("侍从日记 →", Vector3(22, 0.65, 3.7))
	add_child(ritual)
	ritual.build(self)
	combat.setup(self)
	add_child(throne)
	throne.world = self
	combat.boss.phase_changed.connect(ritual.split_crown)
	var atmosphere := preload("res://scenes/dungeon/level05/palace_atmosphere.gd").new()
	atmosphere.name = "PalaceAtmosphere"
	add_child(atmosphere)
	combat.cleared.connect(_on_clear)
	combat.dialogue.connect(func(speaker: String, text: String) -> void: dialogue.emit(speaker, text))
	gates[&"GH"].opening_started.connect(func(_id: StringName) -> void: exit_opening_started.emit())
	gates[&"GH"].opened.connect(func(_id: StringName) -> void: exit_unlocked.emit())

func _add_gate(id: StringName) -> void:
	var setup: Array = Layout.GATES[id]
	var gate := Gate.instantiate()
	gate.name = id
	gate.gate_id = id
	gate.position = Vector3(setup[0].x, 0, setup[0].y)
	if setup[2]: gate.rotation.y = PI / 2
	gate.initially_open = setup[3]
	gate.locked_message = setup[4]
	gate.show_lock_label = false
	gate.opening_duration = 0.6
	var collider := gate.get_node("CollisionShape3D") as CollisionShape3D
	var shape := collider.shape.duplicate() as BoxShape3D
	shape.size.x = setup[1] + 0.09
	collider.shape = shape
	gate.get_node("Visuals").scale.x = setup[1] / 5.0
	$Gates.add_child(gate)
	gates[id] = gate

func _add_station(id: StringName, setup: Array) -> void:
	var station := Station.new()
	station.name = id
	station.world = self
	station.station_id = id
	station.title = setup[1]
	station.kind = setup[2]
	station.position = Vector3(setup[0].x, 0, setup[0].y)
	$Stations.add_child(station)
	stations[id] = station
	if station.kind == &"lamp":
		var lamp := PalaceLamp.new()
		lamp.charge = 0.0 if id in [&"lamp",&"watch_lamp"] else 1.0
		station.add_child(lamp)
		lamps[id] = lamp

func _build_rehearsal(board: RefCounted) -> void:
	for i in board.plan.points.size():
		var id: StringName = board.station_id(i)
		_board_by_station[id] = board
		_imprint_index[id] = i
		_add_station(id, [board.plan.points[i], "刻印 · " + board.plan.names[i], &"imprint"])
	var bell: StringName = board.reset_id()
	_board_by_station[bell] = board
	_add_station(bell, [board.plan.reset, "鸣铃 · 重排本轮", &"bell"])
	var view := RehearsalView.new()
	architecture.add_child(view)
	view.build(board, stations)
	_rehearsal_views[board.plan.room] = view

func _physics_process(delta: float) -> void:
	if not is_run_active() or player.is_dead(): return
	_record_location()
	_refresh_gates()
	combat.update(_current_room, _player_point())
	if combat.active_room == &"G" and not player.has_meta("arrival_protection"): throne.advance(delta)
	gallery.active = lamp_lit and _current_room in [&"E", &"F"]
	if not player.has_meta("arrival_protection"): gallery.tick(delta,player)
	if is_exit_open() and is_player_in_exit_area():
		finished = true
		exit_reached.emit()

func _refresh_gates() -> void:
	if lamp_lit and combat.is_clear(&"B"):
		gates[&"BC"].open_gate()
		gates[&"BE"].open_gate()
	if combat.is_clear(&"C") or west_link_opened: gates[&"CI"].open_gate()
	if lesson.opened and ritual.score: gates[&"DM"].open_gate()
	if trial.opened:
		gates[&"MK"].open_gate()
		if lit_side == -1:
			lit_side = trial.first_side
			side_lamps[lit_side].rekindle()
			if story: story.note("rite_fire","礼火","到祭灯所入口西侧补灯，可以直接驱散冠影。")
			var source: Node3D = side_lamps[lit_side]
			var art := preload("res://addons/ziyuan_level05/art.gd")
			art.ring(source,Vector3.UP*0.068,1.12,0.045,art.material(Color("#88e3df"),false,true))
			_sign(trial.lit_side()+"侧 · 传来的火",source.position+Vector3.UP*2.46)
	if trial.cache_opened: _store_light.show()
	if combat.is_clear(&"K"):
		gates[&"KN"].open_gate()
		gates[&"KO"].open_gate()
		if ritual.done(): gates[&"NG"].open_gate()
		if trial.cache_opened: gates[&"KL"].open_gate()
	if revelation_confirmed: gates[&"GH"].open_gate()

func _on_clear(room: StringName) -> void:
	if room == &"C" and story: story.note("edict_numbers","凿井令牌","倒悬的书，从天顶往下。三、七、九、十二。")
	if room == &"O": player_inventory.grant_reward("l5:crown_nest",{Items.ATTACK_RUNE:1, Items.HEALTH_POTION:1},15)
	match room:
		&"B": progression_feedback.emit("点亮宫灯。东路取灯谱，西路有王族旧物。")
		&"C": progression_feedback.emit("宴厅已清场。北面是王令廊，西侧可探藏品室。")
		&"K": progression_feedback.emit("寝殿已开。照侍从的灯谱，和两拍前的自己一同点灯。")
		&"G": _add_station(&"verdict", STATIONS[&"verdict"])

func is_control_available(id: StringName, actor: CharacterBody3D) -> bool:
	return actor == player and is_run_active() and can_process() and not actor.is_dead() and has_station_action(id)

## 地图在暂停时也能显示已经走到的机关和剩余操作。
func has_station_action(id: StringName) -> bool:
	if in_combat() and (not stations.has(id) or not stations[id].is_in_group("combat_story_interaction")): return false
	if ritual.handles(id): return ritual.available(id)
	if id == &"verdict": return is_completion_ready() and not revelation_confirmed and inspect_verdict.is_valid()
	if id == &"lamp": return not lamp_lit
	if _board_by_station.has(id):
		var board: RefCounted = _board_by_station[id]
		if board == lesson and lesson.opened: return false
		if id == board.reset_id(): return not board.history.is_empty() and not board.cache_opened
		return not board.attempt_complete() and board.remaining() != 0
	if id == &"west_latch": return not west_link_opened and not combat.is_clear(&"C")
	if id == &"watch_lamp": return trial.opened and combat.active_room == &"K" and not lamps[id].is_lit()
	if lamps.has(id): return combat.active_room == &"G" and lamps[id].charge < .94
	if CACHES.has(id): return not claimed.has(id)
	return false

func perform_control(id: StringName) -> bool:
	if not has_station_action(id): return false
	if ritual.handles(id): return ritual.activate(id)
	if _board_by_station.has(id): return _play_rehearsal(id)
	match id:
		&"lamp":
			lamp_lit = lamps[id].rekindle()
			if lamp_lit: progression_feedback.emit("宫灯已亮。东侧救援龛取寝殿灯谱。西路可选。")
			return lamp_lit
		&"verdict": return inspect_verdict.call()
		&"west_latch":
			west_link_opened = true
			progression_feedback.emit("宴厅北门开启。守卫仍在，可以从这里返回前庭。")
			return true
	if lamps.has(id):
		var lit: bool = lamps[id].rekindle()
		if lit and id == &"watch_lamp":
			for unit in combat.get_encounter_enemies():
				if unit.enemy_id=="crown_shadow":
					unit.take_damage(unit.max_hp)
					progression_feedback.emit("礼火烧穿了冠影。清除剩余的宫卫与侍女。")
					break
		if lit and combat.active_room == &"G" and throne_lamps_lit():
			throne.protect()
			progression_feedback.emit("双灯同亮，王冠承受双倍伤害，八秒内停止吸光。")
		return lit
	if CACHES.has(id):
		if player_inventory.grant_reward("l5:" + String(id), CACHES[id], 0):
			claimed[id] = true
			progression_feedback.emit("补给已收入背包。")
		else:
			progression_feedback.emit("背包空间不足，物资留在箱中。")
		return true
	return false

func _play_rehearsal(id: StringName) -> bool:
	var board: RefCounted = _board_by_station[id]
	var message: String
	if id == board.reset_id():
		board.reset_attempt()
		message = "重新起拍。走到第一印再刻下脚步。"
	else:
		var stage_before: int = board.stage
		match board.imprint(_imprint_index[id]):
			Rehearsal.Result.START_AT_DOOR:
				message = "从「%s」起拍。最先亮起的铜印在那里。" % board.plan.names[0]
			Rehearsal.Result.NO_LINK:
				message = "这一印和上一印没有铜纹相连。请沿亮着的相邻印继续。"
			Rehearsal.Result.FULL:
				message = board.status_text()
			Rehearsal.Result.ACCEPTED:
				message = _rehearsal_feedback(board, stage_before)
	_rehearsal_views[board.plan.room].refresh()
	progression_feedback.emit(message)
	return true

func _rehearsal_feedback(board: RefCounted, before: int) -> String:
	if board.attempt_complete():
		if board == lesson: return "三拍传烛完成。已取得灯谱可进礼厅，缺谱请沿东廊去救援龛。"
		if board.cache_opened: return "%s侧副灯已亮。清除祭灯所守卫后可进入储烬间。" % board.lit_side()
		return "%s侧副灯已亮，北门开启。可回入口鸣铃，重试首次送火奖励。" % board.lit_side()
	if board.stage > before:
		return "「%s」已重演。%s" % [board.plan.scenes[before], board.status_text()]
	return board.status_text()

func begin_run() -> bool:
	if active or finished or get_tree().paused or player.is_dead(): return false
	active = true
	player_inventory.grant_reward("l5:descent_kit", {Items.HEALTH_POTION: 1, Items.ENERGY_POTION: 1, Items.REVIVAL_CARD: 1}, 0)
	_record_location()
	return true

func stop_run() -> void:
	active = false
	throne.finish()
	combat.stop()
	for gate in gates.values(): gate.freeze_gate()

func is_run_active() -> bool: return active and not finished
func in_combat() -> bool: return combat.active_room != &""
func retry_checkpoint(point: Vector3) -> Vector3:
	combat.withdraw()
	gallery.active=false
	gallery.tick(0.,player)
	match Layout.room_at(Vector2(point.x,point.z)):
		&"N": return Vector3(0,.06,-65.)
		&"D": return Vector3(0,.06,-14.5)
		&"B":
			if lamp_lit: return Vector3(0,.06,14.)
	return Vector3(0,.06,25.25)
func get_campaign_boss() -> CharacterBody3D: return combat.boss
func is_completion_ready() -> bool: return combat.is_clear(&"G")
func unlock_exit() -> bool: return is_completion_ready() and revelation_confirmed
func is_exit_open() -> bool: return gates[&"GH"].is_open()
func is_exit_opening() -> bool: return is_completion_ready() and not is_exit_open()
func is_player_in_exit_area() -> bool:
	return finished or Rect2(Layout.ROOMS[&"H"]).grow(-1.2).has_point(_player_point())

func confirm_revelation() -> void:
	if is_completion_ready():
		revelation_confirmed = true
		if story: story.grant_token("crown_piece")

func throne_lamps_lit() -> bool:
	return lamps[&"king_left"].is_lit() and lamps[&"king_right"].is_lit()

func get_room_count() -> int: return Layout.ROOMS.size()
func get_visited_count() -> int: return visited.size()
func get_current_room_id() -> StringName: return _current_room
func get_region_at(point: Vector3) -> Node3D:
	var id := Layout.room_at(Vector2(point.x, point.z))
	return $Rooms.get_node_or_null(NodePath(id)) if id != &"" else null

func is_camera_target_relevant(actor: Node3D, _target: Node3D) -> bool:
	return actor.is_visible_in_tree() and combat.get_encounter_enemies().has(actor)

func get_completion_snapshot() -> Dictionary:
	return {"puzzle_name": "王城留影礼", "puzzle_solved": trial.opened,
		"reward_name": "储烬间补给", "reward_claimed": claimed.has(&"store")}

func get_campaign_objectives() -> Dictionary: return ProgressView.objectives(self)
func get_hud_objective() -> Dictionary: return ProgressView.context(self)
func get_map_snapshot(status: Dictionary) -> Dictionary: return ProgressView.map_snapshot(self, status)

func get_route_reference() -> Dictionary:
	return {"title": "沉没王城 · 路线", "body": "前庭点灯后走东路，沿帷影去救援龛读侍从日记。西路寻找凿井令牌与御印拓片。\n\n站上地印按 " + Keys.key("interact") + " 刻下一拍，只能接铜纹连着的相邻印。残影落在两拍之前。让残影留在宴案，自己登上王阶。把一岸的火送到对岸，送达时王阶上不能空。鸣铃可以重试首次送火奖励。\n\n寝殿按谱接力点灯，再压下四个暗栓。王冠开裂后修复被篡改的灯位。王座两灯齐亮时，王冠受到双倍伤害。调查碎冠后前往地缝。"}

func _player_point() -> Vector2:
	return Vector2(player.global_position.x, player.global_position.z)

func _record_location() -> void:
	var room := Layout.room_at(_player_point())
	if _current_room == room: return
	_current_room = room
	if room == &"": return
	visited[room] = true
	room_changed.emit(String(room) + " · " + Layout.NAMES[room], visited.size())

func _sign(caption: String, at: Vector3) -> void:
	var sign := Label3D.new()
	sign.text = caption
	sign.position = at
	sign.font = preload("res://scenes/ui/dungeon_font.tres")
	sign.font_size = 38
	sign.pixel_size = 0.008
	sign.modulate = Color("#e5c381")
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	architecture.add_child(sign)
