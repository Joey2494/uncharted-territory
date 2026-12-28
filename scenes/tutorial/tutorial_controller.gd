extends Node
## Contextual guidance records successful actions, never changes gameplay resources.
const Profile = preload("res://scripts/integration/player_profile.gd")
const STEPS = ["move", "interact", "attack", "spell", "dodge", "heal", "rune", "skill", "explore", "puzzle", "combat", "map", "journal"]
const MIN_READ := 6.5
const GAP := 0.9
const STALL := 12.0
const CORE = ["move", "interact", "attack", "dodge", "spell", "skill", "explore"]
@onready var bindings = get_parent()
@onready var host = bindings.host
@onready var player = bindings.player
@onready var items = bindings.items
@onready var hud = bindings.hud
var index = 0
var active = false
var finished = false
var moved: Array[String] = []
var revealed: Array[String] = ["attack", "spell", "dodge"]
var completed: Array[String] = []
var _rune_encountered = false
var _branch_rune_collected = false
var _rune_used_after_encounter = false
var _heal_prepared = false
var _lesson = ""
var _read_time = 0.0
var _gap = 0.0
var _started = false
var _dirty = false
var _retry = 0.0
var _combat_seen = false
var _idle := 0.0
var _quiet := 0.0
var _shown: Dictionary = {}
var _visual: Control
var _had_combat := false
var _shown_this_fight := {}
var _repeat: Dictionary = {}
var _skipped := false

func _ready() -> void:
	add_to_group("tutorial_guides")
	Profile.ensure_loaded()
	completed.assign(Profile.tutorial_lessons)
	_restore_skill(player.character_id)
	_skipped = Profile.tutorial_skipped
	finished = _skipped or _all_done()
	for record in completed:
		if record.begins_with("seen:"):
			_shown[record.trim_prefix("seen:")] = true
			_repeat[record.trim_prefix("seen:")] = 1
	_visual = preload("res://scenes/tutorial/scene_guidance.gd").new()
	_visual.name = "SceneGuidance"
	_visual.controller = self
	hud.add_child(_visual)
	items.pickup_succeeded.connect(_on_pickup)
	player.get_node("MeleeAttack").attack_started.connect(func(): observe("attack"))
	player.get_node("WeaponLoadout").fired.connect(func(_bolt: Node3D):
		observe("attack")
		if player.get_node("WeaponLoadout").active == 1: observe("spell"))
	player.dodge_started.connect(func(): observe("dodge"))
	player.get_node("CharacterAbility").activated.connect(func(): observe("skill"))
	items.item_used.connect(_on_item_used)
	var puzzle = host.get_node_or_null("DungeonTest/RunePuzzle")
	if puzzle != null: puzzle.solved.connect(func(): observe("puzzle"))
	var progress = host.get_node_or_null("DungeonTest/RoomProgress")
	if progress != null: progress.room_completed.connect(_on_room_completed)
	_update_index()

# The generic flag only represents the current character. Switching characters
# and saving another lesson must not erase earlier skill mastery.
func _restore_skill(character: String) -> void:
	completed.erase("skill")
	if "skill:" + character in completed: completed.append("skill")

func _physics_process(delta: float) -> void:
	if _skipped or host._run_state != host.RunState.PLAYING or not player.can_process() or player.is_dead(): return
	_started = true
	finished = _all_done()
	active = not finished
	if host._is_dungeon_modal_open(): return
	_retry = maxf(0.0, _retry-delta)
	if _dirty and _retry == 0.0: _save()
	var velocity: Vector3 = player.get_real_velocity()
	var movement := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var walking := movement.length() > 0.1 and Vector2(velocity.x, velocity.z).length() > 0.1
	if walking: observe("move")
	_idle = 0.0 if walking else _idle+delta
	var fighting: bool = items.in_combat()
	# 切换到战斗时立即介绍攻击和闪避，非战斗教学留到安全时继续。
	if _had_combat != fighting:
		_gap = 0.0
		_shown_this_fight.clear()
		# 重新选择此时最需要的动作，避免把脱战后的教学带到下一场战斗。
		if not _lesson.is_empty(): _clear()
	_had_combat = fighting
	_combat_seen = _combat_seen or fighting
	_quiet = 0.0 if fighting or hud.has_feedback_message() or not hud._nearby_prompt.is_empty() else _quiet+delta
	_gap = maxf(0.0, _gap-delta)
	# 新玩家可能先绕房间，再走到第一个物件旁。此时重新给出 E，直到交互成功或走开。
	if not fighting and "move" in completed and "interact" not in completed and not hud._nearby_prompt.is_empty():
		if _lesson != "interact":
			_clear()
			_lesson = "interact"
			_gap = 0.0
	if not _lesson.is_empty():
		if _lesson in completed or not _relevant(_lesson):
			_clear()
		elif hud.get_node("%TutorialPrompt").is_visible_in_tree():
			# 避让、暂停或弹窗期间不计阅读时间。完整展示后才记为看过。
			_read_time += delta
			if _read_time >= MIN_READ and not _wait_for_action(_lesson):
				_record_shown(_lesson)
				_clear()
				_gap = GAP
	if _lesson.is_empty() and _gap == 0.0:
		_lesson = _candidate()
	_show()

func _wait_for_action(step: String) -> bool:
	return step == "move" or (step == "interact" and not hud._nearby_prompt.is_empty())

func _record_shown(step: String) -> void:
	_shown[step] = true
	if _had_combat: _shown_this_fight[step] = true
	_idle = 0.0
	_repeat[step] = int(_repeat.get(step, 0)) + 1
	if "seen:" + step not in completed:
		completed.append("seen:" + step)
		_dirty = true
		_save()

func _candidate() -> String:
	var fighting: bool = items.in_combat()
	var steps: Array = ["attack", "dodge", "skill"] if fighting else ["move", "interact", "puzzle", "heal", "dodge", "spell", "skill", "rune", "explore"]
	for step: String in steps:
		if step in completed or not _relevant(step): continue
		# 旧档有可能只记录了未实际显示的方向标记。未走动就继续显示移动键。
		if not _wait_for_action(step) and _shown.has(step):
			if int(_repeat.get(step,0)) >= 2: continue
			if fighting:
				if _shown_this_fight.has(step): continue
			elif _idle < STALL: continue
		return step
	return ""

func _relevant(step: String) -> bool:
	match step:
		"move": return not items.in_combat()
		"attack", "combat": return items.in_combat()
		"dodge": return items.in_combat() or _combat_seen
		"spell": return _combat_seen and not items.in_combat()
		"interact": return not items.in_combat() and ("move" in completed or not hud._nearby_prompt.is_empty())
		"heal": return player.hp < player.max_hp and items.potion_count > 0 and not items.in_combat()
		"rune": return not items.in_combat() and items.rune_count > 0
		"skill":
			if not _combat_seen: return false
			var ability = player.get_node("CharacterAbility")
			return ability.cooldown_remaining <= 0 and (player.character_id != "knight" or player.energy < player.max_energy)
		"explore": return not items.in_combat() and (_lesson == "explore" or _quiet >= STALL)
		"puzzle":
			var puzzle = host.get_node_or_null("DungeonTest/RunePuzzle")
			if puzzle == null or puzzle.is_solved() or items.in_combat(): return false
			for name in ["SunRune", "MoonRune", "StarRune"]:
				var rune = puzzle.get_node_or_null(name)
				if rune != null and rune.has_method("can_interact") and rune.can_interact(player): return true
	return false

func observe(step: String) -> void:
	if _skipped or step not in STEPS or step in completed: return
	# Map/journal opens pause the world after the real interaction succeeded.
	if not _started or host._run_state not in [host.RunState.PLAYING, host.RunState.PAUSED]: return
	if step == "skill" and "skill:" + player.character_id not in completed:
		completed.append("skill:" + player.character_id)
	completed.append(step)
	if _lesson == step: _clear()
	if step in ["map", "journal"]:
		if "map" in completed and "journal" in completed and "explore" not in completed:
			completed.append("explore")
			if _lesson == "explore": _clear()
		elif _lesson == "explore":
			# 同一张卡片会从 M 切到 N，新的按键需要完整的阅读时间。
			_read_time = 0.0
			_visual.clear()
	_update_index()
	_dirty = true
	_save()

func complete(step: String) -> void:
	observe(step)

func _update_index() -> void:
	index = 0
	while index < STEPS.size() and STEPS[index] in completed: index += 1

func _all_done() -> bool:
	for step in CORE:
		if step not in completed: return false
	return true

func _save() -> void:
	if host.practice_run:
		_dirty = false
		return
	if Profile.save_tutorial(completed, false):
		_dirty = false
	else:
		_retry = 5.0

func _clear() -> void:
	_lesson = ""
	_read_time = 0.0
	hud.set_tutorial_guidance("", revealed)
	if is_instance_valid(_visual): _visual.clear()

func _show() -> void:
	if _lesson.is_empty():
		hud.set_tutorial_guidance("", revealed)
		return
	if not is_instance_valid(_visual): return
	_visual.present(_lesson)
	hud.set_tutorial_guidance(_lesson, revealed, moved)
	if _lesson == "interact":
		var prompt = hud.get_node("%TutorialPrompt")
		prompt._title.text = "靠近物品再交互" if hud._nearby_prompt.is_empty() else "拾取或交互"
	if _lesson == "explore":
		var prompt = hud.get_node("%TutorialPrompt")
		prompt._title.text = "回看手记" if "map" in completed else "查看地图"
		for i in prompt._keys.get_child_count():
			prompt._keys.get_child(i).visible = i == (1 if "map" in completed else 0)
	if _lesson == "puzzle" and host._dungeon.get("watch") == null:
		hud.get_node("%TutorialPrompt")._title.text = "对照门楣石刻"
	if _lesson == "skill":
		var prompt = hud.get_node("%TutorialPrompt")
		match player.character_id:
			"iron": prompt._title.text = "按住举盾 · 松开反击"
			"astra": prompt._title.text = "按住瞄准 · 松开释放"
			_: prompt._title.text = "使用技能"

func _is_rune_nearby() -> bool:
	var rune = host.get_node_or_null("DungeonTest/AttackRune")
	return rune != null and rune.is_visible_in_tree() and rune.can_collect(player)

func _update_rune_encounter() -> void:
	if _branch_rune_collected or _is_rune_nearby(): _rune_encountered = true

func _prepare_heal() -> void:
	# Kept for integrations. Healing lessons never injure the player.
	_heal_prepared = true

func _on_pickup(target: Node) -> void:
	observe("interact")
	if target == host.get_node_or_null("DungeonTest/AttackRune"):
		_branch_rune_collected = true
		_rune_encountered = true

func _on_item_used(id: int) -> void:
	if id == items.HEALTH_POTION: observe("heal")
	elif id == items.ATTACK_RUNE:
		_rune_used_after_encounter = true
		observe("rune")

func _on_room_completed(room_id: StringName) -> void:
	var progress = host.get_node("DungeonTest/RoomProgress")
	if progress._rooms.get(room_id, {}).get("objective", "") == &"enemies":
		observe("combat")

func skip() -> bool:
	if _skipped and Profile.tutorial_skipped: return true
	var saved: bool = host.practice_run or Profile.save_tutorial(completed, true)
	if not saved:
		hud.show_item_message("教学偏好未能保存，下次进入仍会提供引导。")
	_skipped = true
	finished = true
	active = false
	_clear()
	return saved

func restart() -> void:
	_skipped = false
	_shown.clear()
	_shown_this_fight.clear()
	_repeat.clear()
	_combat_seen = false
	_had_combat = false
	_dirty = false
	_retry = 0.0
	_idle = 0.0
	_quiet = 0.0
	completed.clear()
	finished = false
	active = false
	_started = false
	_update_index()
	_clear()
	_gap = 0.0
