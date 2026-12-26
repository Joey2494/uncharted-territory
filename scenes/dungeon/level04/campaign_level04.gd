extends "res://scenes/dungeon/level04/mirror_observatory.gd"
## 将观测站的实际房间、袍冠女巫、通路和结局交给共用战役宿主。
signal room_changed(room_name: String, visited_count: int)
signal progression_feedback(message: String)
signal exit_reached
signal exit_unlocked
signal exit_opening_started

var _running := false
var _exit_announced := false

func _ready() -> void:
	super._ready()
	combat.prepared_dome_boss.boss_name = "黎 · 最后的守灯人"
	feedback.connect(func(message: String) -> void: progression_feedback.emit(message))
	completed.connect(func() -> void: exit_reached.emit())

func begin_run() -> bool:
	if _running or finished or get_tree().paused or player.is_dead(): return false
	_running = true
	_record_location()
	note(Keys.text("向北前往 B 折尺装卸场。按 M 可打开或关闭地图。"))
	return true

func is_run_active() -> bool:
	return _running and not finished

func stop_run() -> void:
	_running = false
	combat.stop()
	trial._reset()

func _physics_process(delta: float) -> void:
	if not is_run_active(): return
	if not _exit_announced and is_exit_open():
		_exit_announced = true
		exit_unlocked.emit()
	super._physics_process(delta)

func _record_location() -> void:
	var last := current_room
	super._record_location()
	if last != current_room and NAMES.has(current_room):
		room_changed.emit(current_room + " " + NAMES[current_room], get_visited_count())

func _release_room(id: String) -> void:
	super._release_room(id)
	if id == "I": exit_opening_started.emit()

func get_current_room_id() -> StringName: return StringName(current_room)
func get_room_count() -> int: return NAMES.size()
func get_visited_count() -> int: return visited.size()
func get_campaign_boss() -> CharacterBody3D:
	return combat.prepared_dome_boss if is_instance_valid(combat.prepared_dome_boss) else null
func is_completion_ready() -> bool: return combat.is_clear("I")
func is_departure_confirmed() -> bool: return won and needle.is_folded
func is_exit_open() -> bool: return is_completion_ready() and layout.passage_open("I","J")
func is_exit_opening() -> bool: return is_completion_ready() and not is_exit_open()

## 宿主在女巫倒下时调用，尖蓟近卫清除前保持实体北门封锁。
func unlock_exit() -> bool: return is_completion_ready()

func is_modal_open() -> bool:
	return puzzles.modal_open()

func get_completion_snapshot() -> Dictionary:
	return {"completion_summary": "圣灯重燃 · 支线 %d/4\n%s" % [optional_count(), return_postcard()],
		"puzzle_name": "曝光记录室密码柜", "puzzle_solved": puzzles.calibrated,
		"reward_name": "旧镜室星图符文", "reward_claimed": puzzles.mirror_claimed}

func get_hud_objective() -> Dictionary:
	var title := objective()
	var category := "当前任务"
	var detail := "探索 %d/%d · 支线 %d/4" % [get_visited_count(), get_room_count(), optional_count()]
	if combat.active_room != "":
		category = "战斗"
		title = "清除%s的守卫" % NAMES[combat.active_room]
		detail = "剩余 %d 名" % combat.enemy_count()
	elif current_room in PLAN.OPTIONAL and not optional_done(current_room):
		category = "支线任务"
		title = side_hint().trim_prefix("支线 · ")
	elif combat.is_clear("B") and (not puzzles.calibrated or not combat.is_clear("F")):
		category = "双翼任务"
		detail = "东翼校准 %d/1 · 西翼清场 %d/1" % [int(puzzles.calibrated), int(combat.is_clear("F"))]
	var steps: Array[String] = []
	for id: String in combat.ROSTERS:
		if combat.is_clear(id): steps.append("combat_" + id)
	for id: String in PLAN.OPTIONAL:
		if optional_done(id): steps.append("optional_" + id)
	if puzzles.calibrated: steps.append("calibrated")
	return {"id":title, "title":title, "category":category, "progress":detail, "completed":steps}

func get_route_reference() -> Dictionary:
	return {"title":"日晷观测站 · 路线", "body":"A 到达台 → B 装卸场 → C 分度大厅。东去 E 校准曝光柜，西去 F 清除栈道守卫，两翼可任选先后。\n完成一翼可过横桥，完成两翼可从任一侧进 H 试车场。H 清场后直达 I 主穹顶，或在 L 显影后经侧门前往。暗场跟随交接星片，在地上寻找安全格。过关后在 J 右杆开启供光。\n可选探索：D 配重井通往栈道，G 邮轨检修台连通双翼，E 东侧白鸦账本可开启 K 旧镜室，进门即可读到镜文。" + Keys.caps("M 打开或关闭地图。")}
