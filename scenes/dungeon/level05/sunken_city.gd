extends Node3D
## 沉没王城接入共用战役宿主。机关定线、完整战斗名单和冠后对话共同决定通路。

signal room_changed(room_name: String, visited_count: int)
signal progression_feedback(message: String)
signal dialogue(speaker: String, line: String)
signal exit_reached
signal exit_unlocked
signal exit_opening_started

const Layout = preload("res://scenes/dungeon/level05/sunken_city_layout.gd")
const Siphon = preload("res://scenes/dungeon/level05/light_siphon.gd")
const Sluice = preload("res://scenes/dungeon/level05/palace_sluice.gd")
const Circuit = preload("res://scenes/dungeon/level05/palace_circuit.gd")
const CircuitPanel = preload("res://scenes/dungeon/level05/palace_circuit_panel.gd")
const Station = preload("res://scenes/dungeon/level05/palace_station.gd")
const PalaceLamp = preload("res://addons/ziyuan_level05/palace_lamp.gd")
const Gate = preload("res://scenes/dungeon/components/ProgressionGate.tscn")
const Items = preload("res://data/item_catalog.gd")
const ProgressView = preload("res://scenes/dungeon/level05/palace_progress_view.gd")
const STATIONS := {
	&"lamp": [Vector2(2.2, 15.4), "点亮前庭宫灯", &"lamp"],
	&"east_south": [Vector2(14.5, 12.2), "移开挡光闸", &"lever"],
	&"east_north": [Vector2(15, -16.65), "移开挡光闸", &"lever"],
	&"east_recess": [Vector2(25.8, 5.4), "从救援龛换轨", &"lever"],
	&"cache": [Vector2(28.0, 1.9), "取用救援龛补给", &"chest"],
	&"collection": [Vector2(-30.3, -10.2), "打开藏品箱", &"chest"],
	&"west_latch": [Vector2(-21.5, -6.65), "从背面打开宴厅北门", &"lever"],
	&"circuit": [Vector2(-1, -19.85), "检查配灯盘", &"desk"],
	&"west_gear": [Vector2(-7.65, -35.9), "拨动两组闸门", &"lever"],
	&"south_gear": [Vector2(1.85, -28.3), "拨动两组闸门", &"lever"],
	&"north_gear": [Vector2(1.4, -41.5), "拨动两组闸门", &"lever"],
	&"drain_gear": [Vector2(7.65, -34.15), "打开回水阀", &"lever"],
	&"watch_lamp": [Vector2(-3.6, -49.05), "补亮祭灯所宫灯", &"lamp"],
	&"store": [Vector2(15.5, -51.4), "开启储烬箱", &"chest"],
	&"king_left": [Vector2(-4.05, -68.4), "补亮西侧宫灯", &"lamp"],
	&"king_right": [Vector2(4.1, -68.4), "补亮东侧宫灯", &"lamp"],
	&"verdict": [Vector2(4.75, -75.7), "调查碎裂的日蚀冠", &"crown"],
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
var circuit := Circuit.new()
var panel := CircuitPanel.new()
var gallery := Siphon.new()
var sluice := Sluice.new()
var inspect_verdict: Callable
var active := false
var lamp_lit := false
var revelation_confirmed := false
var west_link_opened := false
var finished := false
var death_is_recoverable := true
var _current_room: StringName
var _service_conduit: MeshInstance3D
var _store_conduit: MeshInstance3D

func _ready() -> void:
	player_inventory = player.get_node("ItemInventory")
	Layout.build(architecture)
	Layout.furnish(architecture)
	for id: StringName in Layout.ROOMS:
		var marker := Marker3D.new()
		marker.name = id
		var center := Rect2(Layout.ROOMS[id]).get_center()
		marker.position = Vector3(center.x, 0, center.y)
		$Rooms.add_child(marker)
	for id: StringName in Layout.GATES: _add_gate(id)
	sluice.build(architecture, gates)
	for id: StringName in STATIONS:
		if id != &"verdict": _add_station(id)
	panel.circuit = circuit
	add_child(panel)
	gallery.build(architecture, Rect2(12.17, -13.5, 10.66, 24.6), Vector2(15, 20))
	_service_conduit = Layout.block(architecture, Vector3(0.9, 0.045, -25.4), Vector3(0.18, 0.045, 7.7), Color("#e8bd76"), true)
	_store_conduit = Layout.block(architecture, Vector3(8.95, 0.045, -50.0), Vector3(12.2, 0.045, 0.18), Color("#8fc6a6"), true)
	_service_conduit.hide()
	_store_conduit.hide()
	_sign("← 翻覆宴厅 · 宫卫", Vector3(-4.25, 0.5, 13.5))
	_sign("东侍从廊 · 借闸影 →", Vector3(4.4, 0.5, 13.5))
	_sign("救援龛 · 换轨 →", Vector3(22, 0.65, 3.7))
	_sign("↑ 回水闸室", Vector3(2.2, 0.6, -22.5))
	_sign("西台", Vector3(-7.7, 0.6, -32.6))
	_sign("北台 · 祭灯所", Vector3(-1.45, 0.6, -41.0))
	_sign("东台 · 回水阀", Vector3(8.55, 0.6, -32.7))
	combat.setup(self)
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

func _add_station(id: StringName) -> void:
	var setup: Array = STATIONS[id]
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
		lamp.charge = 0.0 if id == &"lamp" else 1.0
		station.add_child(lamp)
		lamps[id] = lamp

func _physics_process(delta: float) -> void:
	if not is_run_active() or player.is_dead(): return
	_record_location()
	_refresh_gates()
	combat.update(_current_room, _player_point())
	gallery.active = lamp_lit and not circuit.solved and _current_room in [&"E", &"F"]
	gallery.tick(delta, player)
	if is_exit_open() and is_player_in_exit_area():
		finished = true
		exit_reached.emit()

func _refresh_gates() -> void:
	if lamp_lit and combat.is_clear(&"B"):
		gates[&"BC"].open_gate()
		gates[&"BE"].open_gate()
	if combat.is_clear(&"C") or west_link_opened: gates[&"CI"].open_gate()
	if circuit.solved:
		if not _service_conduit.visible:
			_service_conduit.show()
			progression_feedback.emit("检修灯已亮。循亮管到回水闸室，排掉积水后才能进祭灯所。")
		gates[&"DM"].open_gate()
	if circuit.store_lit: _store_conduit.show()
	if combat.is_clear(&"K"):
		gates[&"KG"].open_gate()
		if circuit.store_lit: gates[&"KL"].open_gate()
	if revelation_confirmed: gates[&"GH"].open_gate()

func _on_clear(room: StringName) -> void:
	match room:
		&"B": progression_feedback.emit("前庭已清场。点亮宫灯后，东西两路都通向配灯司。")
		&"C": progression_feedback.emit("宴厅已清场。北面是王令廊，西侧可探藏品室。")
		&"K": progression_feedback.emit("祭灯所已清场。王座厅两侧的灯同时亮着时，王冠更容易打裂。")
		&"G": _add_station(&"verdict")

func is_control_available(id: StringName, actor: CharacterBody3D) -> bool:
	return actor == player and is_run_active() and can_process() and not actor.is_dead() and not panel.is_open() and has_station_action(id)

## 地图在暂停时也能显示已经走到的机关和剩余操作。
func has_station_action(id: StringName) -> bool:
	if id == &"verdict": return is_completion_ready() and not revelation_confirmed and inspect_verdict.is_valid()
	if id == &"circuit": return combat.active_room == &""
	if id == &"lamp": return not lamp_lit
	if id in [&"west_gear", &"south_gear", &"north_gear", &"drain_gear"]: return circuit.solved and not sluice.drained
	if id == &"west_latch": return not west_link_opened and not combat.is_clear(&"C")
	if lamps.has(id): return lamps[id].charge < 0.99
	if CACHES.has(id): return not claimed.has(id)
	return id in [&"east_south", &"east_north", &"east_recess"] and lamp_lit and not circuit.solved

func perform_control(id: StringName) -> bool:
	match id:
		&"lamp":
			lamp_lit = lamps[id].rekindle()
			if lamp_lit: progression_feedback.emit("宫灯已亮。西路经宴厅，东路可借闸影穿过抽光。")
			return lamp_lit
		&"circuit": return panel.open()
		&"west_gear", &"south_gear", &"north_gear":
			if not sluice.swap_tracks(): return false
			var opened := "南岸到东台、西台到北台" if sluice.reversed else "南岸到西台、北台到东台"
			progression_feedback.emit("亮轨接通：%s。" % opened)
			return true
		&"drain_gear":
			if sluice.drain():
				progression_feedback.emit("积水已排走。北门和各台之间的通路全部开启。")
			else:
				progression_feedback.emit("阀口无压。回水管经过北台，先让北台和东台之间的闸通水。")
			return true
		&"verdict": return inspect_verdict.call()
		&"west_latch":
			west_link_opened = true
			progression_feedback.emit("宴厅北门开启。守卫仍在，可以从这里返回前庭。")
			return true
		&"east_south", &"east_north", &"east_recess":
			gallery.switch_lane()
			progression_feedback.emit("看脚下的闸影。落石挡住北侧外轨，可到救援龛换轨。")
			return true
	if lamps.has(id):
		var lit: bool = lamps[id].rekindle()
		if lit and combat.active_room == &"G" and throne_lamps_lit():
			progression_feedback.emit("双灯同亮。现在攻击王冠可造成双倍伤害。")
		return lit
	if CACHES.has(id):
		if player_inventory.grant_reward("l5:" + String(id), CACHES[id], 0):
			claimed[id] = true
			progression_feedback.emit("补给已收入背包。")
		else:
			progression_feedback.emit("背包空间不足，物资留在箱中。")
		return true
	return false

func begin_run() -> bool:
	if active or finished or get_tree().paused or player.is_dead(): return false
	active = true
	player_inventory.grant_reward("l5:descent_kit", {Items.HEALTH_POTION: 1, Items.ENERGY_POTION: 1, Items.REVIVAL_CARD: 1}, 0)
	_record_location()
	return true

func stop_run() -> void:
	active = false
	combat.stop()
	for gate in gates.values(): gate.freeze_gate()

func is_run_active() -> bool: return active and not finished
func is_modal_open() -> bool: return panel.is_open()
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

func throne_lamps_lit() -> bool:
	return lamps[&"king_left"].charge >= 0.55 and lamps[&"king_right"].charge >= 0.55

func get_room_count() -> int: return Layout.ROOMS.size()
func get_visited_count() -> int: return visited.size()
func get_current_room_id() -> StringName: return _current_room
func get_region_at(point: Vector3) -> Node3D:
	var id := Layout.room_at(Vector2(point.x, point.z))
	return $Rooms.get_node_or_null(NodePath(id)) if id != &"" else null

func is_camera_target_relevant(actor: Node3D, _target: Node3D) -> bool:
	return actor.is_visible_in_tree() and combat.get_encounter_enemies().has(actor)

func get_completion_snapshot() -> Dictionary:
	return {"puzzle_name": "王城回水机关", "puzzle_solved": circuit.solved and sluice.drained,
		"reward_name": "储烬间补给", "reward_claimed": claimed.has(&"store")}

func get_campaign_objectives() -> Dictionary: return ProgressView.objectives(self)
func get_hud_objective() -> Dictionary: return ProgressView.context(self)
func get_map_snapshot(status: Dictionary) -> Dictionary: return ProgressView.map_snapshot(self, status)

func get_route_reference() -> Dictionary:
	return {"title": "沉没王城 · 路线", "body": "从搜救碑向北到前庭，清场并点灯。西宴厅可借木箱掩护，东侍从廊可从救援龛切换闸影。两边都通向配灯司。\n\n定线后穿过回水闸室。拨杆会成对开合闸门，东台回水阀需要经过北台的那条管路。祭灯所的宫灯可驱离冠影。王座厅的两盏宫灯同亮时，王冠受到双倍伤害。调查碎冠后前往地缝。"}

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
