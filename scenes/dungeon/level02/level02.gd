extends Node3D
## 第二关顺序、房间归属与实际出口。地图几何、门和出生位置都在场景中编辑。

signal relay_powered
signal exit_reached
signal feedback(message: String)

const Guard = preload("res://scenes/dungeon/early/guard_detail.gd")
const Keys = preload("res://scripts/integration/game_controls.gd")
const Encounter = preload("res://scenes/dungeon/components/combat_room_encounter.gd")
const Gate = preload("res://scenes/dungeon/components/progression_gate.gd")
const Progress = preload("res://scenes/dungeon/components/room_progress_controller.gd")
const Rewards = preload("res://data/reward_balance.gd")
const ARRIVAL := &"l2_arrival"
const HUB := &"l2_hub"
const RELAY := &"l2_relay"
const ANTECHAMBER := &"l2_antechamber"
const BOSS := &"l2_boss"
const EXIT := &"l2_exit"
const ARCHIVE := &"l2_archive"
const VAULT := &"l2_vault"

@onready var player: CharacterBody3D = $Player
@onready var progress: Progress = $RoomProgress
@onready var boss: CharacterBody3D = $Boss
@onready var puzzle := $EnergyRelayPuzzle
@onready var _exit: Area3D = $ExitArea
@onready var _regions := $Regions.get_children()
@onready var _room_ids := {
	$Regions/Arrival: ARRIVAL, $Regions/Hub: HUB, $Regions/Relay: RELAY,
	$Regions/Antechamber: ANTECHAMBER, $Regions/Boss: BOSS, $Regions/Exit: EXIT,
	$Regions/Archive: ARCHIVE, $Regions/Vault: VAULT,
}
@onready var _gates := $Gates.get_children()

var dispatch: Node3D
var relay_activated := false
var shortcut_unlocked := false
var _encounters: Dictionary = {}
var _visited: Dictionary = {}
var _configured := false
var _active := false
var death_is_recoverable := false
var _stopped := false
var _exit_recorded := false
var _recovery := preload("res://scenes/dungeon/level02/rock_recovery.gd").new()

func _ready() -> void:
	# 运行时以到达平台确定出生点，避免导出场景中的旧 Player 变换落在平台外。
	player.global_position = $Regions/Arrival/ArrivalSpawn.global_position
	player.velocity = Vector3.ZERO
	progress.room_completed.connect(_on_room_completed)
	_configured = progress.define_room(ARRIVAL)
	_configured = _configure(HUB, $Regions/Hub, ARRIVAL, [
		$Enemies/Hub1, $Enemies/Hub2,
		Guard.place($Enemies, "Hub3", Vector3(-4, 0.05, -23), 2),
		Guard.place($Enemies, "Hub4", Vector3(6, 0.05, -24), 2)],
		[$Gates/HubSouth, $Gates/HubEast, $Gates/HubWest, $Gates/HubNorth]) and _configured
	_configured = _configure(RELAY, $Regions/Relay, HUB, [
		$Enemies/Relay1, $Enemies/Relay2,
		Guard.place($Enemies, "Relay3", Vector3(25, 0.05, -20), 2),
		Guard.place($Enemies, "Relay4", Vector3(35, 0.05, -31), 2)],
		[$Gates/RelayWest, $Gates/RelayNorth]) and _configured
	_configured = _configure(ANTECHAMBER, $Regions/Antechamber, RELAY,
		[$Enemies/Antechamber1, $Enemies/Antechamber2, $Enemies/Antechamber3,
		Guard.place($Enemies, "Antechamber4", Vector3(20, 0.05, -49.5), 2)],
		[$Gates/AntechamberSouth, $Gates/AntechamberNorth, $Gates/AntechamberWest]) and _configured
	_configured = _configure(BOSS, $Regions/Boss, ANTECHAMBER, [boss],
		[$Gates/BossSouth, $Gates/BossNorth]) and _configured
	if not _configured:
		push_error("第二关战斗配置无效")
	player.run_failed.connect(stop_run)
	puzzle.feedback.connect(func(message: String) -> void: feedback.emit(message))
	$Camera3D.set_safe_frame(Rect2(0.13, 0.16, 0.74, 0.67))
	$Camera3D.reset_follow()
	dispatch = preload("res://scenes/dungeon/level02/dispatch.gd").new()
	add_child(dispatch)
	_refresh_controls()
	process_mode = Node.PROCESS_MODE_DISABLED

## 正常进入必须先封存敌人名单，避免空名单直接开门。
func _configure(id: StringName, region: Node3D, previous: StringName, enemies: Array, gates: Array) -> bool:
	var encounter := Encounter.new()
	encounter.name = String(id)
	add_child(encounter)
	_encounters[id] = encounter
	return progress.define_room(id, [previous], &"enemies", enemies.size()) and encounter.configure(player, region, progress, id, enemies, gates)

## 从菜单启动这一局。终局只能通过重新实例化场景开启新一局。
func begin_run() -> bool:
	if not _configured or _active or _stopped or get_tree().paused or player.is_dead():
		return false
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if not progress.activate_room(ARRIVAL):
		process_mode = Node.PROCESS_MODE_DISABLED
		return false
	_active = true
	_visited[ARRIVAL] = true
	puzzle.begin_run()
	return true

## 先废弃机关与门的异步动作，再冻结世界；死亡后清敌和开门都不再推进。
func stop_run() -> void:
	if _stopped:
		return
	_stopped = true
	_active = false
	# 终局清理：移除蛛丝/毒刺等危险物，并打断正在进行的怪物攻击。
	for hazard in get_tree().get_nodes_in_group("creature_hazards"):
		if is_ancestor_of(hazard): hazard.queue_free()
	for actor in $Enemies.get_children() + [boss]:
		if is_instance_valid(actor) and actor.has_method("cancel_combat"): actor.cancel_combat()
	puzzle.stop_run()
	progress.stop_run()
	for encounter in _encounters.values():
		encounter.stop()
	for gate in _gates:
		if is_instance_valid(gate):
			gate.freeze_gate()
	process_mode = Node.PROCESS_MODE_DISABLED

func is_combat_active() -> bool:
	for encounter in _encounters.values():
		if encounter.in_combat(): return true
	return false

func retry_checkpoint(point: Vector3) -> Vector3:
	for encounter in _encounters.values():
		if not encounter.in_combat(): continue
		encounter.reset_for_retry()
		if encounter._room_id == BOSS: dispatch.reset_cart()
	for group in ["creature_hazards", "player_projectiles", "gravity_fields"]:
		for shot in get_tree().get_nodes_in_group(group):
			if is_ancestor_of(shot): shot.queue_free()
	return point

func is_run_active() -> bool:
	return _active

func _on_player_died() -> void:
	if not death_is_recoverable: stop_run()

func is_modal_open() -> bool:
	return puzzle.is_modal_open() or dispatch.desk.visible

func get_region_at(point: Vector3) -> Node3D:
	for region in _regions:
		if region.contains_point(point):
			return region
	return null

func get_current_room_id() -> StringName:
	return _room_ids.get(get_region_at(player.global_position), &"")

func get_room_count() -> int:
	return _room_ids.size()

func get_visited_count() -> int:
	return _visited.size()

func is_room_complete(id: StringName) -> bool:
	return progress.is_complete(id)

func is_camera_target_relevant(actor: Node3D, target: Node3D) -> bool:
	return actor.can_process() and get_region_at(actor.global_position) == get_region_at(target.global_position)

func _physics_process(delta: float) -> void:
	if not _active or player.is_dead():
		return
	_recovery.step(self, player, delta)
	var id := get_current_room_id()
	if id != &"":
		if not _visited.has(id) and id in [RELAY, ARCHIVE, ANTECHAMBER]:
			Rewards.scatter(self, "l2_random:" + String(id), 2, get_region_at(player.global_position).global_position + Vector3(2, 0.34, 2))
		_visited[id] = true
	if not player.has_meta("arrival_protection") and _encounters.has(id) and (id not in [ANTECHAMBER, BOSS] or relay_activated):
		if id != BOSS or (dispatch.checked and dispatch.ticket): _encounters[id].try_activate()
	# 真实物理重叠与门开态同时成立才结算；抢先触发或重复进入无效。
	if not _exit_recorded and progress.is_complete(BOSS) and $Gates/BossNorth.is_open() and _exit.overlaps_body(player):
		_exit_recorded = true
		stop_run()
		exit_reached.emit()

func _on_room_completed(id: StringName) -> void:
	if id in [HUB, RELAY, ANTECHAMBER, BOSS]:
		var region := {HUB:$Regions/Hub, RELAY:$Regions/Relay, ANTECHAMBER:$Regions/Antechamber, BOSS:$Regions/Boss}[id] as Node3D
		# 金币在任务发放点左侧 1.6 米。让出幼蛛巢的正面与三道车辙。
		var drop := Vector3(-2, 0.34, 2)
		if id == RELAY: drop = Vector3(-3.5,0.34,-4.2)
		if id == ANTECHAMBER: drop = Vector3(7.1,0.34,2.8)
		Rewards.spawn_task(self, "l2_clear:" + String(id), String(id), region.global_position + drop)
	match id:
		ARRIVAL:
			$Gates/Arrival.open_gate()
		HUB:
			$Gates/HubEast.open_gate()
		BOSS:
			$Gates/BossNorth.open_gate()
	_refresh_controls()

## 导能需要 C 清敌，回环需要 D 清敌；两个按钮只认玩家本人。
func is_control_available(id: StringName, actor: CharacterBody3D) -> bool:
	if not _active or not can_process() or actor != player or actor.is_dead() or is_combat_active():
		return false
	if id == &"west_panel":
		return true
	if id == &"relay":
		return progress.is_complete(RELAY)
	return id == &"shortcut" and not shortcut_unlocked and progress.is_complete(ANTECHAMBER)

func get_control_prompt(id: StringName) -> String:
	var prompt := "[%s] " % Keys.key("interact")
	match id:
		&"relay":
			return prompt + ("查看供电状态" if relay_activated else "拼接导能核心")
		&"west_panel":
			return prompt + "翻看西口供电牌"
		&"shortcut":
			return prompt + "开启回环通道"
	return ""

func perform_control(id: StringName, actor: CharacterBody3D) -> bool:
	if not is_control_available(id, actor):
		return false
	if id == &"west_panel":
		dispatch.turn_sign()
		return true
	if id == &"relay":
		if not relay_activated:
			if not dispatch.wired:
				dispatch.start_board()
				return true
			if not $Gates/RelayNorth.open_gate():
				return false
			relay_activated = true
			puzzle.enable_supply()
			_light_west_feeder()
			relay_powered.emit()
			feedback.emit("向北直达共鸣前厅。要去勘验室，可沿铜线穿回中庭，从西口进。")
		else:
			feedback.emit("供电稳定。北路通往巨蝎前厅，回到中庭向西可去岩芯勘验室。")
	else:
		return open_loop()
	_refresh_controls()
	return true

func open_loop() -> bool:
	if shortcut_unlocked: return true
	if not (dispatch.ticket or progress.is_complete(ANTECHAMBER)): return false
	var hub_gate: Gate = $Gates/HubNorth
	var antechamber_gate: Gate = $Gates/AntechamberWest
	if not hub_gate.can_combat_lock() or not antechamber_gate.can_combat_lock():
		return false
	if not antechamber_gate.open_gate() or not hub_gate.open_gate():
		return false
	shortcut_unlocked = true
	$Supplies/ReturnLoopPotion.show()
	feedback.emit("回环已开 · 向西回中庭，去 G 勘验室与 H 档案区。")
	_refresh_controls()
	return true

## 导能成功后按线路方向逐段点亮；与门禁授权独立，重读供电状态不会重播。
func _light_west_feeder() -> void:
	var lit: Material = $Paths/Vault.material_override
	var sequence := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_BOUND)
	var segments := $WestFeeder.get_children()
	segments.append_array([$Paths/Archive, $RouteBeacons/ArchiveApproach/Lamp])
	for segment: MeshInstance3D in segments:
		sequence.tween_callback(segment.set_material_override.bind(lit))
		sequence.tween_interval(0.16)

func _refresh_controls() -> void:
	$Devices/WestPanel.set_display("← 岩芯勘验室 · " + ("已供电" if relay_activated else "断电"), relay_activated)
	var relay_status := "清敌后可用"
	if relay_activated:
		relay_status = "已供电"
	elif progress.is_complete(RELAY):
		relay_status = Keys.key("interact") + " 启动"
	$Devices/Relay.set_display("导能核心 · " + relay_status, relay_activated or progress.is_complete(RELAY))
	var shortcut_status := "清敌后可用"
	if shortcut_unlocked:
		shortcut_status = "已开启"
	elif progress.is_complete(ANTECHAMBER):
		shortcut_status = Keys.key("interact") + " 开启"
	$Devices/Shortcut.set_display("回环 · " + shortcut_status, shortcut_unlocked or progress.is_complete(ANTECHAMBER))

func get_campaign_objectives() -> Dictionary:
	return preload("res://scenes/ui/objective_presenter.gd").mine(self)

func get_objective() -> String:
	return preload("res://scenes/ui/objective_presenter.gd").read(self).title
