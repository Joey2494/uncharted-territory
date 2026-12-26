extends Node3D
const Keys = preload("res://scripts/integration/game_controls.gd")
## G 岩芯台使用 C 的供电，H 仍通过实体闸门与正式背包发放一次性补给。
signal feedback(message: String)
signal reward_claimed
enum State { SUPPLY_OFF, READY, OPENING, OPEN, CLAIMED }

const Gate = preload("res://scenes/dungeon/components/progression_gate.gd")
const Inventory = preload("res://scenes/items/item_inventory.gd")
const Survey = preload("res://scenes/puzzles/energy_relay/core_survey.gd")
const OFFLINE := "台灯未亮。先到东侧供能回廊接通主电。"

@export var gate_path: NodePath
@export var reward_point_path: NodePath
@export var player_path := NodePath("../Player")

@onready var _gate := get_node_or_null(gate_path) as Gate
@onready var _player := get_node_or_null(player_path) as CharacterBody3D
@onready var _board: CanvasLayer = $SurveyBoard
var _survey := Survey.new()
var _state := State.SUPPLY_OFF
var _active := false
var _stopped := false
var _claiming := false

func _ready() -> void:
	var marker := get_node_or_null(reward_point_path) as Marker3D
	if marker: $Reward.global_position = marker.global_position
	if _gate: _gate.opened.connect(_on_gate_opened)
	_refresh_devices()

func begin_run() -> void:
	_active = not _stopped and _gate != null and _player != null and has_node(reward_point_path)

func stop_run() -> void:
	_active = false
	_stopped = true
	if is_modal_open(): _board.close_board()

func enable_supply() -> void:
	if _active and _state == State.SUPPLY_OFF:
		_state = State.READY
		_refresh_devices()

func get_state() -> State:
	return _state

func is_solved() -> bool:
	return _state in [State.OPEN, State.CLAIMED]

func is_reward_claimed() -> bool:
	return _state == State.CLAIMED

func get_survey_status() -> Dictionary:
	var status := _survey.snapshot()
	status.opened = _state in [State.OPEN,State.CLAIMED]
	status.selected = _survey.drawer
	return status

func get_objective() -> String:
	match _state:
		State.SUPPLY_OFF: return OFFLINE
		State.OPENING: return "样本库闸门正在升起"
		State.OPEN: return "进入北侧样本库，领取矿工补给"
		State.CLAIMED: return "已领取样本库补给"
	if _survey.aligned: return "对照骨纹所在的孔深，取出同层留样"
	return "在岩芯台接回矿脉与渗水沟"

func is_modal_open() -> bool:
	return is_instance_valid(_board) and _board.is_open()

func get_control_prompt(id: StringName) -> String:
	match id:
		&"inspect": return "矿工铸牌\n[" + Keys.key("interact") + "] 辨认取样方向"
		&"survey":
			return "断层取样台 · 等待供电\n[" + Keys.key("interact") + "] 检查台灯" if _state == State.SUPPLY_OFF else "断层取样台\n[" + Keys.key("interact") + "] 勘验岩芯"
		&"reward": return "生命药剂、守护符文各一份，金币 ×20\n[" + Keys.key("interact") + "] 领取样本库补给"
	return ""

func is_control_available(id: StringName, player: CharacterBody3D) -> bool:
	if not _active or not can_process() or player != _player or player.is_dead(): return false
	match id:
		&"survey", &"inspect": return _state != State.OPENING
		&"reward": return _state == State.OPEN and not _claiming and _gate.is_open()
	return false

func perform_control(id: StringName, player: CharacterBody3D) -> bool:
	if not is_control_available(id, player): return false
	match id:
		&"inspect":
			feedback.emit("取样从井口到井底，按浅、中、深归档。金属矿脉在石里，渗水沟在石面。断处两样都应接上。")
		&"survey":
			if _state == State.SUPPLY_OFF: feedback.emit(OFFLINE)
			else: _board.open_board()
		&"reward": return _claim_reward(player)
	return true

func _can_edit() -> bool:
	return _active and _state == State.READY and is_modal_open() and not _player.is_dead()

func flip_core(slot: int) -> bool:
	if not _can_edit() or not _survey.flip_core(slot): return false
	_board.refresh()
	return true

func swap_cores(a: int, b: int) -> bool:
	if not _can_edit() or not _survey.swap_cores(a,b): return false
	_board.refresh()
	return true

func test_fit() -> bool:
	if not _can_edit(): return false
	var matched := _survey.test_fit()
	_board.refresh()
	return matched

func choose_drawer(index: int) -> bool:
	if not _can_edit(): return false
	if not _survey.choose_drawer(index):
		_board.refresh()
		return false
	# 门的动画和碰撞必须在世界恢复物理处理后开始。
	_state = State.OPENING
	_board.close_board()
	if not _gate.open_gate():
		_state = State.READY
		feedback.emit("库门未能开启，可在取样台重试。")
		return false
	feedback.emit("骨纹样签与留样相合，北侧样本库闸门开始升起。")
	return true

func _on_gate_opened(_id: StringName) -> void:
	if not _active or _state != State.OPENING or not _gate.is_open(): return
	_state = State.OPEN
	_refresh_devices()
	feedback.emit("样本库已开。架上还有一块可以拓印的矿层切片。")

func _claim_reward(player: CharacterBody3D) -> bool:
	_claiming = true
	var inventory := player.get_node_or_null("ItemInventory") as Inventory
	var delivered := inventory != null and preload("res://data/reward_balance.gd").grant(inventory, "level02_archive", "l2_archive")
	if delivered:
		_state = State.CLAIMED
		_refresh_devices()
		reward_claimed.emit()
		feedback.emit("获得生命药剂、守护符文各一，金币 ×20。")
	else:
		feedback.emit("背包空间不足，补给仍留在样本库。")
	_claiming = false
	return delivered

func _refresh_devices() -> void:
	$SurveyBench.set_display("岩芯勘验台",_state != State.SUPPLY_OFF)
	$Reward.visible = _state == State.OPEN
	$Reward.get_node("Base/CollisionShape3D").set_deferred("disabled",_state != State.OPEN)
	$Reward.set_display("样本库补给",_state == State.OPEN)
