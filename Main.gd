extends Node3D
signal run_started
signal run_finished
## 正式战役和独立试玩共享会话、暂停和结算界面。

const LEVEL02_PATH := "res://scenes/dungeon/Level02Run.tscn"
const LEVEL03_PATH := "res://scenes/dungeon/Level03Run.tscn"
const LEVEL04_PATH := "res://scenes/dungeon/Level04Run.tscn"
const LEVEL05_PATH := "res://scenes/dungeon/Level05Run.tscn"
const LEVEL06_PATH := "res://scenes/dungeon/Level06Run.tscn"
const LEVEL07_PATH := "res://scenes/dungeon/Level07Run.tscn"
const PALACE_PREVIEW_PATH := LEVEL05_PATH # Compatibility for older scene callers.
const LEVEL_PATHS := {1: "res://Main.tscn", 2: LEVEL02_PATH, 3: LEVEL03_PATH, 4: LEVEL04_PATH, 5: LEVEL05_PATH, 6: LEVEL06_PATH, 7: LEVEL07_PATH}

@export var level_id: int = 1
## 试玩直接开局，金币、继续游戏与通关记录只在正式战役中保存。
@export var practice_run := false

const CHARACTERS = preload("res://scenes/player/character_catalog.gd")
const PROFILE = preload("res://scripts/integration/player_profile.gd")

var _safety: CanvasLayer

func _enter_tree() -> void:
	PROFILE.ensure_loaded()
	# Campaign deaths remain recoverable until the death-choice UI settles the run.
	$DungeonTest.death_is_recoverable = true
	# Restore before Player builds its model/stats; an explicit scene handoff wins in flight.
	if not CHARACTERS.start_pending:
		CHARACTERS.selected_id = PROFILE.get_selected_character()
	if not PROFILE.owns(CHARACTERS.selected_id): CHARACTERS.selected_id = "knight"
	$DungeonTest/Player.character_id = CHARACTERS.selected_id

@onready var _dungeon: Node3D = $DungeonTest
@onready var _player: CharacterBody3D = $DungeonTest/Player
@onready var _hud: Control = $UILayer/HUD
@onready var _items: Node3D = $DungeonTest/Player/ItemInventory
@onready var _boss: CharacterBody3D = _dungeon.get_campaign_boss() if _dungeon.has_method("get_campaign_boss") else _dungeon.get_node_or_null("Boss" if level_id == 2 else "RuinGatekeeper")
@onready var _boss_bar: Control = $UILayer/BossHealthBar
@onready var _rune_puzzle: Node3D = $DungeonTest.get_node_or_null("RunePuzzle")
@onready var _start_screen: Control = $UILayer/StartScreen
@onready var _commerce: CanvasLayer = $CommerceLayer

@onready var _overlay: Control = $UILayer/RunOverlay

enum RunState { MENU, PLAYING, DEAD, VICTORY, DYING, PAUSED, GUIDE, REVIVE, CODEX }

var _transition_queued: bool = false
var _transition_executing: bool = false
var _transition_snapshot: Dictionary = {}
var _story: Node
var _run_state: RunState = RunState.MENU
var _elapsed_seconds: float = 0.0
var _boss_defeated: bool = false
var _boss_name: String = ""
var _run_result: Dictionary = {}
var _death_room_index: int = 0
var _settlement_id := ""
var _settled := false
var _revive: Node
var _revive_eligible := false
var _restore_boss_bar := false


func _ready() -> void:
	# 官方导出模板禁用命令行场景覆盖；从正式入口一次性交给既有白名单自检。
	if "--week09-test" in OS.get_cmdline_user_args() and not get_tree().has_meta("package_self_test_started"):
		get_tree().set_meta("package_self_test_started", true)
		get_tree().change_scene_to_file.call_deferred("res://tools/export/PackageEntry.tscn")
		return
	PROFILE.ensure_loaded()
	# Formal campaigns and character purchases share the saved wallet.
	if not practice_run: _items.bind_shared_wallet()
	var story_copy = preload("res://scripts/integration/expedition_text.gd")
	_start_screen.get_node("Center/Card/Padding/Content/Tagline").text = story_copy.MENU_LINES[level_id - 1]
	var descriptions := [
		"太阳坠落后，王国用圣灯照亮了千年。百年前灯灭了，如今余烬镇的最后一座灯塔也快烧尽。你带着火种，从旧王城出发。",
		"第二关 · 深矿\n修复矿轨，击败灾厄巨蝎，取回最后一车星煤。",
		"第三关 · 潮汐工坊\n调节潮位并泄压，穿过中心闸，取回灯机。",
		"第四关 · 日晷观测站\n校准双翼，通过主穹顶试炼，到北侧升降台与黎确认库存，拉下供光杆。",
		"第五关 · 沉没王城\n追踪夺光管路，打开祭灯所的门，打碎日蚀冠。",
		"第六关 · 深渊兵工厂\n穿过检修道，关停夜炉，把迷失的名字带回井口。",
		"第七关 · 夜之层\n接通三盏古灯，找到小满，替坠火寻一夜安眠。"
	]
	_start_screen.get_node("Center/Card/Padding/Content/Description").text = descriptions[level_id - 1]
	_hud.get_node("LevelObjective").world = _dungeon
	_overlay.resume_requested.connect(_resume_playing)
	_overlay.restart_requested.connect(_on_restart_requested)
	_overlay.shop_requested.connect(_commerce.open_shop)
	_overlay.backpack_requested.connect(_commerce.open_backpack)
	_hud.update_hp_bar(_player.hp, _player.max_hp)
	_hud.total_rooms = _dungeon.get_room_count()
	_hud.update_room_label(_dungeon.get_visited_count() - 1)
	_dungeon.room_changed.connect(_on_room_changed)
	_dungeon.progression_feedback.connect(_on_world_feedback)
	_dungeon.exit_reached.connect(_on_exit_reached)
	_dungeon.exit_unlocked.connect(_on_exit_unlocked)
	_dungeon.exit_opening_started.connect(_on_exit_opening_started)
	_commerce.bind_inventory(_items, func() -> bool:
		var menus := get_node_or_null("MenuNavigation")
		return _run_state in [RunState.PLAYING, RunState.PAUSED] and not _is_dungeon_modal_open() \
			and (menus == null or not menus.settings_screen.visible),
		func() -> float: return _elapsed_seconds)
	_commerce.external_pause_state = func() -> bool: return _run_state == RunState.PAUSED
	_start_screen.shop_requested.connect(_commerce.open_menu_shop)
	_start_screen.backpack_requested.connect(_commerce.open_menu_backpack)
	if _rune_puzzle != null:
		_rune_puzzle.feedback.connect(_on_world_feedback)
		_rune_puzzle.solved.connect(_on_rune_puzzle_solved)
	_hud.update_weapon_status(true)
	_hud.bind_combat_actions(_player)
	_player.hp_changed.connect(_hud.update_hp_bar)
	var overhead_bars := preload("res://scripts/integration/player_overhead_bars.gd").new()
	overhead_bars.name = "PlayerOverheadBars"
	_player.add_child(overhead_bars)
	overhead_bars.bind(_player, self)
	_player.died.connect(_on_player_died)
	_player.revival_host = self
	_player.death_animation_finished.connect(_on_player_death_animation_finished)
	_hud.restart_requested.connect(_on_restart_requested)
	_hud.next_level_requested.connect(advance_to_next_level)
	_hud.update_inventory(_items.potion_count, _items.rune_count)
	_hud.update_attack_buff(_items.get_multiplier(), _items.get_buff_remaining())
	_items.inventory_changed.connect(_hud.update_inventory)
	_items.buff_changed.connect(_hud.update_attack_buff)
	_items.pickup_prompt_changed.connect(_hud.update_pickup_prompt)
	_items.feedback.connect(_on_world_feedback)
	_hud.use_potion_requested.connect(_items.try_use_potion)
	_hud.use_rune_requested.connect(_items.try_use_rune)
	# 地图可提供动态生成的真实首领；无首领的地图仍可使用自身完成协议。
	if _boss != null:
		_boss_bar.update_hp(_boss.hp, _boss.max_hp)
		_boss_name = _boss.boss_name
		_boss.hp_changed.connect(_boss_bar.update_hp)
		_boss.state_changed.connect(_boss_bar.update_state)
		_boss.battle_started.connect(_on_boss_battle_started)
		_boss.died.connect(_on_boss_died)
		_boss.tree_exiting.connect(_on_boss_exiting)
	else:
		_boss_bar.hide()
	_player.feedback.connect(_hud.show_item_message)
	_player.get_node("CharacterAbility").feedback.connect(_hud.show_item_message)
	var bindings := preload("res://scripts/integration/run_bindings.gd").new()
	bindings.name = "RunBindings"
	add_child(bindings)
	var navigation := preload("res://scripts/integration/menu_navigation.gd").new()
	navigation.name = "MenuNavigation"
	add_child(navigation)
	var enemy_codex := preload("res://scripts/integration/enemy_codex_controller.gd").new()
	enemy_codex.name = "EnemyCodexController"
	add_child(enemy_codex)
	_story = preload("res://scripts/integration/campaign_story.gd").new()
	_story.name = "CampaignStory"
	add_child(_story)
	_story.bind(self)
	_safety = preload("res://scripts/integration/run_safety.gd").new()
	_safety.name = "RunSafety"
	add_child(_safety)
	var victory_presentation := preload("res://scenes/ui/victory_battlefield.gd").new()
	victory_presentation.name = "VictoryPresentation"
	add_child(victory_presentation)
	var ui_input := preload("res://scenes/ui/modal_space_input.gd").new()
	ui_input.name = "ModalSpaceInput"
	add_child(ui_input)
	_revive = preload("res://scenes/ui/death_revive_controller.gd").new()
	_revive.name = "DeathRevive"
	add_child(_revive)
	_revive.abandoned.connect(_finish_player_death)
	_revive.revival_confirmed.connect(_on_revival_confirmed)
	var revive_service := preload("res://scripts/integration/revive_card_service.gd").new()
	revive_service.name = "ReviveCardService"
	add_child(revive_service)
	if CHARACTERS.start_pending or practice_run:
		CHARACTERS.start_pending = false
		_start_screen.hide()
		_on_run_started.call_deferred()
	else:
		MusicManager.play_context(&"menu")


func _process(delta: float) -> void:
	if _run_state == RunState.PLAYING and not get_tree().paused:
		_elapsed_seconds += delta


func _on_run_started() -> void:
	if _run_state != RunState.MENU or _transition_queued or _commerce.view != _commerce.View.NONE:
		return
	if not PROFILE.owns(_start_screen.selected_character_id):
		_start_screen.show_status("请先使用金币解锁该角色")
		return
	if _player.character_id != _start_screen.selected_character_id:
		request_scene_change("", {"character_id": _start_screen.selected_character_id, "start_run": true})
		return
	_settlement_id = "%d-%d" % [Time.get_unix_time_from_system() * 1000000, Time.get_ticks_usec()]
	PROFILE.upgrade_menu_open = false
	_player.refresh_upgrade_stats(true)
	_player.get_node("WeaponLoadout").refresh_upgrades(true)
	_run_state = RunState.PLAYING
	MusicManager.play_level(level_id)
	_elapsed_seconds = 0.0
	_start_screen.hide()
	_dungeon.process_mode = Node.PROCESS_MODE_PAUSABLE
	_hud.show()
	_dungeon.begin_run()
	_story.begin()
	var activity := preload("res://scripts/rendering/room_activity.gd").new()
	activity.name = "RoomActivity"
	_dungeon.add_child(activity)
	activity.bind(_dungeon)
	_safety.begin()
	var guidance := preload("res://scenes/ui/quest_guidance.gd").new()
	guidance.name = "QuestGuidance"
	add_child(guidance)
	if not practice_run:
		get_node("MenuNavigation").progress.mark_played(level_id)
	_commerce.set_run_active(true)
	_refresh_overlay()
	run_started.emit()


func _on_world_feedback(message: String) -> void:
	_hud.show_item_message(message, -1, "", _items.is_dispatching_interaction())


func _on_room_changed(room_name: String, visited_count: int) -> void:
	_hud.total_rooms = _dungeon.get_room_count()
	_hud.update_room_label(visited_count - 1)
	if _safety != null and _run_state == RunState.PLAYING:
		_safety.visit()
		room_name = _safety.room_label
	_hud.show_item_message("%s · 已探索 %d/%d" % [room_name, visited_count, _dungeon.get_room_count()])


func _on_rune_puzzle_solved() -> void:
	_hud.total_rooms = _dungeon.get_room_count()
	_hud.update_room_label(_dungeon.get_visited_count() - 1)


func _on_boss_battle_started() -> void:
	_boss_bar.begin_encounter(_boss.boss_name, _boss.hp, _boss.max_hp)
	var line: String = preload("res://scripts/integration/expedition_text.gd").BOSS_START[level_id - 1]
	if not line.is_empty():
		_hud.show_item_message(line, 45, "拾火者")


func _on_boss_died() -> void:
	if _run_state != RunState.PLAYING or _player.is_dead() or _boss_defeated:
		return
	_boss_defeated = true
	_boss_bar.show_defeated()
	_dungeon.unlock_exit()
	if not _dungeon.is_exit_opening() and not _dungeon.is_exit_open():
		var objective := "进入大厅解除出口封印"
		if level_id == 7:
			_hud.show_item_message("外壳碎了 · 收住武器，听晦说完")
			return
		if level_id == 6: objective = "回投料台，接回记忆"
		if level_id == 3: objective = "检查井壁暗格，取走灯机并读完警报"
		if level_id == 4: objective = "清除主穹顶近卫后前往北侧升降台"
		_hud.show_item_message("已击败%s · %s" % [_boss_name, objective])


## 以世界真正开始开门的事件提示，不能把提前击败Boss误报为出口已解锁。
func _on_exit_opening_started() -> void:
	if _run_state == RunState.PLAYING and level_id != 7:
		_hud.show_item_message("已击败%s · 出口封印正在解除" % _boss_name if not _boss_name.is_empty() else "最终守卫已清除 · 远航出口正在开启")


func _on_exit_unlocked() -> void:
	# 剧情已经在开门前读完。抬闸结束只提示实际通路，不再排队播放同一段对白。
	if _run_state != RunState.PLAYING or level_id == 7: return
	var routes := [
		"北门已开 · 沿旧矿轨前进", "矿道已通 · 向北前往出口",
		"灯机已经收好 · 沿北闸前往山顶", "通往北侧升降台的路已开",
		"地缝已通 · 从王座后下行", "接应井南侧的下行井已开"
	]
	_hud.show_item_message(routes[level_id - 1], 65)


func _on_exit_reached() -> void:
	if _run_state != RunState.PLAYING or _player.is_dead():
		return
	# 有 Boss 的地图保持原权限；无 Boss 的地图必须明确提供完成条件。
	var authorized: bool = _boss_defeated if not _boss_name.is_empty() else (_dungeon.has_method("is_completion_ready") and _dungeon.is_completion_ready())
	if not authorized:
		return
	if _dungeon.has_method("is_completion_ready") and not _dungeon.is_completion_ready():
		return
	if _dungeon.has_method("is_departure_confirmed") and not _dungeon.is_departure_confirmed(): return
	if not _dungeon.is_exit_open() or not _dungeon.is_player_in_exit_area():
		return
	# Set the terminal state before any UI signals; death/exit cannot replace it.
	_run_state = RunState.VICTORY
	run_finished.emit()
	MusicManager.play_context(&"victory")
	# Only a successful run can atomically store its coins and backpack.
	var pending: int = _items.pending_gold()
	_settled = practice_run or _items.settle_backpack(_settlement_id)
	if practice_run:
		_items.gold = 0
		_items._publish_state()
	_commerce.finish_run()
	_run_result = {
		"elapsed_seconds": _elapsed_seconds,
		"rooms_visited": _dungeon.get_visited_count(),
		"rooms_total": _dungeon.get_room_count(),
		"player_hp": _player.hp,
		"player_max_hp": _player.max_hp,
		"boss_name": _boss_name,
		"boss_defeated": _boss_defeated,
		"level_id": level_id,
		"settled_gold": pending if _settled and not practice_run else 0,
		"wallet_balance": PROFILE.coins,
		"settlement_ok": _settled,
		"practice_run": practice_run,
	}
	_run_result.merge(_get_completion_snapshot(), true)
	_player.velocity = Vector3.ZERO
	_dungeon.stop_run()
	_dungeon.process_mode = Node.PROCESS_MODE_DISABLED
	_boss_bar.hide()
	_refresh_overlay()
	_story.settle()
	_hud.show_win_screen(_run_result, not practice_run and LEVEL_PATHS.has(level_id + 1))
	_hud.get_result_screen().settlement_retry_requested.connect(retry_settlement)


## 关卡自行描述可选机关与奖励，避免共享宿主要求每关都具备二关谜题。
func _get_completion_snapshot() -> Dictionary:
	if _dungeon.has_method("get_completion_snapshot"):
		return _dungeon.get_completion_snapshot()
	if _rune_puzzle != null:
		return {"puzzle_solved": _rune_puzzle.is_solved(), "reward_claimed": _rune_puzzle.is_reward_claimed()}
	if level_id == 2:
		return {"puzzle_solved": _dungeon.puzzle.get_state() >= _dungeon.puzzle.State.OPEN,
			"reward_claimed": _dungeon.puzzle.get_state() == _dungeon.puzzle.State.CLAIMED}
	return {}


func _on_boss_exiting() -> void:
	if is_instance_valid(_boss_bar) and not _boss_bar.is_defeated():
		_boss_bar.hide()


func _on_player_died() -> void:
	if _run_state != RunState.PLAYING:
		return
	# Freeze the live world without destroying encounters, gate tweens or puzzle state.
	# Only the player's manual death animation continues through this temporary freeze.
	_run_state = RunState.DYING
	_player.get_node("DeathAnimation").process_mode = Node.PROCESS_MODE_ALWAYS
	_dungeon.process_mode = Node.PROCESS_MODE_DISABLED
	# Keep rewards and wallet intact until the player chooses revival or restart.
	_revive_eligible = true
	_commerce.set_run_active(false)
	_commerce.close_all()
	_restore_boss_bar = _boss_bar.visible
	_boss_bar.hide()
	_death_room_index = _dungeon.get_visited_count() - 1
	_refresh_overlay()


func _on_player_death_animation_finished() -> void:
	if _run_state != RunState.DYING:
		return
	_player.get_node("DeathAnimation").process_mode = Node.PROCESS_MODE_INHERIT
	_dungeon.process_mode = Node.PROCESS_MODE_DISABLED
	if _revive_eligible:
		_run_state = RunState.REVIVE
		_revive.show_choice()
		return
	_finish_player_death()

func _finish_player_death() -> void:
	if _run_state not in [RunState.DYING,RunState.REVIVE]: return
	# Permanent cleanup belongs to giving up, never the recoverable died signal.
	_dungeon.stop_run()
	if _revive_eligible:
		_player.confirm_death()
		_items.forfeit_run(_settlement_id)
		_commerce.finish_run()
	_revive_eligible = false
	_run_state = RunState.DEAD
	_dungeon.process_mode = Node.PROCESS_MODE_DISABLED
	_hud.show_death_screen(_death_room_index)

func _on_revival_confirmed() -> void:
	if _run_state != RunState.REVIVE or _player.is_dead(): return
	_revive_eligible = false
	_dungeon.process_mode = Node.PROCESS_MODE_PAUSABLE
	_commerce.set_run_active(true)
	_hud.update_hp_bar(_player.hp,_player.max_hp)
	if _restore_boss_bar and is_instance_valid(_boss) and _boss.hp > 0: _boss_bar.show()
	_set_play_mode(RunState.PLAYING)


## 暂停与指引共用世界冻结机制。终局和切换期间拒绝状态变更。
func set_paused(value: bool) -> bool:
	if _transition_queued or _is_dungeon_modal_open():
		return false
	if value and _run_state == RunState.PLAYING:
		_set_play_mode(RunState.PAUSED)
	elif not value and _run_state == RunState.PAUSED:
		_set_play_mode(RunState.PLAYING)
	else:
		return false
	return true


func open_guide() -> bool:
	if _transition_queued or _run_state != RunState.PLAYING or _is_dungeon_modal_open():
		return false
	_set_play_mode(RunState.GUIDE)
	return true


func close_guide() -> bool:
	if _transition_queued or _run_state != RunState.GUIDE:
		return false
	_set_play_mode(RunState.PLAYING)
	return true


func get_run_state() -> RunState:
	return _run_state


func _set_play_mode(state: RunState) -> void:
	_run_state = state
	get_tree().paused = state != RunState.PLAYING
	if state == RunState.PLAYING:
		var focus := get_viewport().gui_get_focus_owner()
		if focus != null: focus.release_focus()
	_refresh_overlay()


func _refresh_overlay() -> void:
	_overlay.update_view(_run_state == RunState.PLAYING, false, false)
	if _commerce.view == _commerce.View.NONE:
		if _run_state == RunState.PAUSED:
			_commerce.pause_menu.show_pause(_elapsed_seconds)
		else:
			_commerce.pause_menu.hide()
	if _run_state == RunState.GUIDE:
		get_node("MenuNavigation").open_settings()


func _resume_playing() -> void:
	if not close_guide():
		set_paused(false)


## 路线图与机关面板自行处理关闭按键，防止同一帧叠开共享暂停界面。
func _is_dungeon_modal_open() -> bool:
	var codex := get_node_or_null("EnemyCodexController")
	return (codex != null and codex.is_open()) or (_story != null and (is_instance_valid(_story.panel) or _story._cinematic or (_story.reader != null and _story.reader.is_open()))) or (_dungeon.has_method("is_modal_open") and _dungeon.is_modal_open())


func _input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_action_pressed("pause") or _is_dungeon_modal_open():
		return
	var navigation := get_node_or_null("MenuNavigation")
	if navigation != null and navigation.load_error.visible:
		return
	if navigation != null and navigation.settings_screen.visible:
		navigation.settings_screen.go_back()
		get_viewport().set_input_as_handled()
		return
	if _commerce.view != _commerce.View.NONE:
		return
	if _run_state == RunState.PLAYING:
		if set_paused(true):
			get_viewport().set_input_as_handled()
	elif _run_state in [RunState.PAUSED, RunState.GUIDE]:
		_resume_playing()
		get_viewport().set_input_as_handled()


func _on_restart_requested() -> void:
	restart_run()


func retry_checkpoint() -> bool:
	if _transition_queued or _run_state != RunState.REVIVE or not _revive.can_choose():
		return false
	return _safety.retry()


func restart_run() -> bool:
	# The revival panel must explicitly abandon the run before allowing navigation.
	if _transition_queued or _run_state not in [RunState.PAUSED, RunState.DEAD, RunState.VICTORY]:
		return false
	return request_scene_change("", {"character_id": _player.character_id, "start_run": true})


## Settlement starts a fresh run with the live character; progress stays in the session.
func advance_to_next_level() -> bool:
	if _transition_queued or _run_state != RunState.VICTORY:
		return false
	var reason := get_next_level_block_reason()
	if not reason.is_empty():
		var screen: Control = _hud.get_result_screen()
		if is_instance_valid(screen): screen.show_progress_message(reason)
		return false
	return request_scene_change(LEVEL_PATHS[level_id + 1],
		{"character_id": _player.character_id, "start_run": true})


func get_next_level_block_reason() -> String:
	if practice_run:
		return "已完成独立试玩 · 可再次挑战，或返回关卡选择"
	var progress: RefCounted = get_node("MenuNavigation").progress
	if not LEVEL_PATHS.has(level_id + 1):
		# 允许单关开局，只有全部关卡通关才算战役完成。
		for id in progress.LEVEL_IDS:
			if not progress.is_completed(id):
				return "已完成战役末关 · 可返回关卡选择查看通关进度"
		return "已完成全部关卡 · 可再次挑战，或返回关卡选择 / 主菜单"
	if not progress.is_unlocked(StringName("level%d" % (level_id + 1))):
		return "下一关尚未解锁 · 请先完成本关，或返回关卡选择"
	return ""


## 第四关结算的剧情入口与下一关按钮共用正式战役切换。
func can_descend_to_palace() -> bool:
	return level_id == 4 and not practice_run and _run_state == RunState.VICTORY and _dungeon.is_departure_confirmed()


func descend_to_palace() -> bool:
	if not can_descend_to_palace(): return false
	return advance_to_next_level()


## Compatibility for existing callers; never loops the final level back to level two.
func advance_to_level02() -> bool:
	return advance_to_next_level()


## All live-run navigation queues here. The first accepted request owns the handoff.
func request_scene_change(destination: String, handoff: Dictionary = {}) -> bool:
	if _transition_queued or not is_inside_tree() or is_queued_for_deletion():
		return false
	if _run_state in [RunState.CODEX, RunState.DYING, RunState.REVIVE]: return false
	var character_id: String = handoff.get("character_id", CHARACTERS.selected_id)
	if character_id not in CHARACTERS.IDS or not PROFILE.owns(character_id):
		return false
	# Leaving a failed victory settlement used to discard its only pending
	# balance. Retry first and keep the result screen open if storage still fails.
	if _run_state == RunState.VICTORY and not _settled:
		retry_settlement()
		if not _settled:
			_hud.get_result_screen().show_progress_message("金币和道具尚未保存，请重试保存后再离开。")
			return false
	_transition_queued = true
	var navigation: Node = get_node("MenuNavigation")
	_transition_snapshot = {
		"character_id": CHARACTERS.selected_id,
		"from_levels": navigation.level_select.visible,
		"handoff": {"character_id": character_id, "start_run": handoff.get("start_run", false),
			"show_levels": handoff.get("show_levels", false)},
	}
	CHARACTERS.selected_id = character_id
	CHARACTERS.start_pending = handoff.get("start_run", false)
	navigation.pending_level_select = handoff.get("show_levels", false)
	navigation.clear_load_error()
	_change_scene.call_deferred(destination)
	return true


func _change_scene(destination: String) -> void:
	# A detached old scene or an extra deferred callback cannot execute a second switch.
	if not _transition_queued or _transition_executing or not is_inside_tree() or is_queued_for_deletion():
		return
	_transition_executing = true
	var tree := get_tree()
	var was_paused := tree.paused
	_commerce.close_all()
	tree.paused = true
	var path := scene_file_path if destination.is_empty() else destination
	var error: Error = await preload("res://scripts/integration/resource_transition.gd").change(tree,path)
	if error != OK:
		var failed_request := _transition_snapshot.duplicate(true)
		CHARACTERS.selected_id = failed_request.character_id
		# A failed arrival must never auto-start a later, unrelated navigation request.
		CHARACTERS.start_pending = false
		get_node("MenuNavigation").pending_level_select = false
		_transition_snapshot.clear()
		_transition_executing = false
		_transition_queued = false
		tree.paused = was_paused
		_refresh_overlay()
		const MESSAGE := "无法载入关卡，请重试。"
		get_node("MenuNavigation").restore_after_load_failure(destination, failed_request, MESSAGE)
		push_error("%s %s" % [MESSAGE, error_string(error)])


## 存档失败时可在胜利页重试结算；同一局不会重复入账。
func retry_settlement() -> void:
	if practice_run or _run_state != RunState.VICTORY or _settled: return
	var pending: int = _items.pending_gold()
	_settled = _items.settle_backpack(_settlement_id)
	_run_result["settlement_ok"] = _settled
	_run_result["wallet_balance"] = PROFILE.coins
	_run_result["settled_gold"] = pending if _settled else 0
	_hud.get_result_screen().set_run_result(_run_result)
