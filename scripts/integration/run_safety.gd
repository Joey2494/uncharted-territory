extends CanvasLayer
## Room entry grants a brief grace period without obscuring play or stopping movement.
## Checkpoint retries keep this run. Full restarts and card revivals are separate actions.
const GRACE := 0.8
const TIP_SECONDS := 8.0
const STOPS := {1:"ABCH", 2:"ABCD", 3:"ABDI", 4:"ACEH", 5:"ABDN", 6:"AHCI", 7:"AFCG"}
const CASTLE := {"EntranceHall":"A","Crossroads":"B","DutyRoom":"C","BossArena":"D","ExitChamber":"E","SupplyChamber":"F","HiddenRewardRoom":"G","CourtPassage":"H"}
const MINES := {"l2_arrival":"A","l2_hub":"B","l2_relay":"C","l2_antechamber":"D","l2_boss":"E","l2_exit":"F","l2_archive":"G","l2_vault":"H"}
const Keys = preload("res://scripts/integration/game_controls.gd")
var host: Node
var world: Node3D
var player: CharacterBody3D
var checkpoint := Vector3.ZERO
var checkpoint_name := "关卡入口"
var room := ""
var room_label := ""
var remaining := 0.0
var _frozen := {}
var _pending := ""
var _was_fighting := false
var _lessons: Array[String] = []
var _tip_time := 0.0
var _seen := {}
var _gold := 0
var _prompt := Label.new()
var _location := Label.new()

func _ready() -> void:
	host = get_parent()
	world = host._dungeon
	player = host._player
	process_mode = PROCESS_MODE_PAUSABLE
	layer = 8
	process_physics_priority = -90
	add_child(_prompt)
	_prompt.hide()
	if host.level_id == 1: host._hud.hint_dock.bind_route_tip(_prompt)
	add_child(_location)
	_location.hide()
	_location.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_location.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_location.add_theme_color_override("font_color",Color("ffe4a6"))
	_location.add_theme_color_override("font_outline_color",Color.BLACK)
	_location.add_theme_constant_override("outline_size",6)
	_location.add_theme_font_size_override("font_size",16)
	_location.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_location.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_location.minimum_size_changed.connect(_fit_location_height,CONNECT_DEFERRED)
	for panel: Control in [host._hud.get_node("Panel"),host._hud.get_node("ResourcesPanel")]:
		panel.item_rect_changed.connect(_layout_location,CONNECT_DEFERRED)
	_layout_location()

func _layout_location() -> void:
	if not is_inside_tree() or not is_instance_valid(host._hud): return
	var left: float = host._hud.get_node("Panel").get_global_rect().end.x + 6
	var right: float = host._hud.get_node("ResourcesPanel").get_global_rect().position.x - 6
	var center := get_viewport().get_visible_rect().size.x * 0.5
	# The castle's paired panels leave only a 16 px gap but have a free top row.
	if right - left < 64:
		_location.size = Vector2(320,0)
		_location.position = Vector2(center - 160,0)
	else:
		var width := minf(320.0,right-left)
		_location.size = Vector2(width,0)
		_location.position = Vector2(clampf(center-width*0.5,left,right-width),8)

func _fit_location_height() -> void:
	# Reset the previous line count when changing rooms or widening the window.
	_location.size.y = _location.get_combined_minimum_size().y

func begin() -> void:
	checkpoint = player.global_position
	_gold = host._items.gold
	visit()
	if room.is_empty():
		room = "A"
		if host.level_id in [6,7]: room_label = "A " + str(world.names["A"])
		elif host.level_id == 5: room_label = "A " + str(world.Layout.NAMES[&"A"])
		_location.text = room_label
	_save()
	get_tree().node_added.connect(_on_node_added)

func is_combat() -> bool:
	if world.has_method("is_combat_active"): return world.is_combat_active()
	if world.has_method("in_combat"): return world.in_combat()
	return false

func visit() -> void:
	var id: String
	var title: String
	if host.level_id <= 2:
		var region: Node3D = world.get_region_at(player.global_position)
		if not region: return
		id = CASTLE.get(String(region.name),"") if host.level_id == 1 else MINES.get(String(world.get_current_room_id()),"")
		title = region.display_name.trim_prefix(id + " · ").trim_prefix("支线 · ")
	else:
		id = str(world.get_current_room_id())
		if id.length() != 1: return
		match host.level_id:
			3: title = world.Layout.ROOM_NAMES.get(id,"")
			4: title = world.NAMES.get(id,"")
			5: title = world.Layout.NAMES.get(id,"")
			6,7: title = world.names.get(id,"")
	if id.is_empty() or id == room or title.is_empty(): return
	var first := room.is_empty()
	room = id
	room_label = id + " " + title
	_location.text = room_label
	_pending = id if STOPS[host.level_id].contains(id) else ""
	if host.level_id == 7 and world.step >= world.Step.FIGHT:
		_pending = ""
		return
	if not first: protect()

func _save() -> void:
	checkpoint = player.global_position
	checkpoint_name = room_label if not room_label.is_empty() else "关卡入口"
	_pending = ""

func retry() -> bool:
	if not player.can_revive(): return false
	var point := checkpoint
	if world.has_method("retry_checkpoint"): point = world.retry_checkpoint(checkpoint)
	player.global_position = point
	if not player.revive(-1,0.0): return false
	player.energy = player.max_energy
	player.energy_changed.emit(player.energy,player.max_energy)
	host._revive.panel.hide()
	host._restore_boss_bar = false
	host._on_revival_confirmed()
	_was_fighting = false
	room = ""
	_pending = ""
	if host.level_id == 4 and world.layout.room_at(point) == "":
		# 桥面没有房号。沿用来路，下一次进入战斗房仍要触发入场保护。
		room = checkpoint_name.left(1)
		room_label = room + " " + str(world.NAMES[room])
		_location.text = checkpoint_name
	else:
		visit()
	protect()
	return true

func protect() -> void:
	player.set_meta("arrival_protection",true)
	remaining = GRACE
	for enemy in get_tree().get_nodes_in_group("enemies"): _freeze(enemy)

func _on_node_added(node: Node) -> void:
	if remaining > 0 and node is CharacterBody3D: _freeze.call_deferred(node)

func _freeze(enemy: Node) -> void:
	if remaining <= 0 or not is_instance_valid(enemy) or enemy in _frozen: return
	if not enemy.is_in_group("enemies") or not world.is_ancestor_of(enemy): return
	if enemy.process_mode == PROCESS_MODE_DISABLED or not enemy is CollisionObject3D: return
	_frozen[enemy] = [enemy.process_mode,enemy.disable_mode]
	enemy.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	enemy.process_mode = PROCESS_MODE_DISABLED

# 地图、手记和商店成功打开后各自确认。被其他面板拦下的按键不能跳过提示。
func acknowledge(action: String) -> void:
	if action in _lessons:
		if action == _lessons.front():
			_tip_time = 0.0
			_prompt.text = ""
			_prompt.hide()
		_lessons.erase(action)

func _teach(action: String) -> void:
	if action not in _seen:
		_lessons.append(action)
		_seen[action] = true

func _lessons_tick(delta: float) -> void:
	var pages: Dictionary = host._story.evidence
	if pages.has("watch_badge") and world.get_node("RoomProgress").is_complete(&"l1_badge"): _teach("open_map")
	if world.watch.reached and pages.get("courtyard",{}).get("read",false): _teach("open_journal")
	if host._items.gold > _gold: _teach("open_shop")
	_gold = host._items.gold
	if _lessons.is_empty(): return
	# 不强迫玩家先去商店才能看到地图和手记说明。只轮播屏幕上实际读到的提示。
	if _lessons.size() > 1 and _prompt.is_visible_in_tree():
		_tip_time += delta
		if _tip_time >= TIP_SECONDS:
			_lessons.append(_lessons.pop_front())
			_tip_time = 0.0
	var action: String = _lessons.front()
	var copy := {"open_map":"按 %s 查看地图上的菱形目标。","open_journal":"按 %s 回看手记中的线索。","open_shop":"按 %s 打开商店购买补给。"}
	_prompt.text = copy[action] % Keys.key(action)

func _physics_process(delta: float) -> void:
	var playing: bool = host.get_run_state() == host.RunState.PLAYING
	_location.visible = playing and not host._boss_bar.visible
	if not playing:
		_prompt.hide()
		return
	if host.level_id <= 2: visit()
	if remaining > 0.0:
		remaining = maxf(0.0,remaining - delta)
		if remaining <= 0.0:
			for enemy in _frozen:
				if is_instance_valid(enemy) and enemy.process_mode == PROCESS_MODE_DISABLED:
					enemy.process_mode = _frozen[enemy][0]
					enemy.disable_mode = _frozen[enemy][1]
			_frozen.clear()
			player.remove_meta("arrival_protection")
		else: return
	if host.level_id == 1: _lessons_tick(delta)
	# 同一房间的休整间共用一个存档位，只有真正走入安全区才移动重试点。
	if host.level_id == 4 and world.current_room == "" and not is_combat() and not host._story.has_pending_battle_page():
		_location.text = room_label
		var here := Vector2(player.position.x,player.position.z)
		for link: String in world.REST_LANDINGS:
			if not world._rested.has(link): continue
			var stop: Array = world.REST_LANDINGS[link]
			var offset: Vector2 = (here - stop[0]).abs()
			if offset.x > 1.8 or offset.y > 1.9: continue
			var label := link.left(1) + " " + str(world.NAMES[link.left(1)]) + " · " + str(stop[1])
			if checkpoint_name != label:
				_save()
				checkpoint_name = label
			_location.text = label
			break
	var combat := is_combat()
	if _was_fighting and not combat:
		host._hud.show_item_message("战斗胜利 · " + room_label,90,"战斗结算")
	_was_fighting = combat
	if not combat and _pending == room and not room.is_empty() and not host._story.has_pending_battle_page():
		if host.level_id == 2 and room != "A" and not world.progress.is_complete(world.get_current_room_id()): return
		if host.level_id == 3 and room == "I" and not world._progress.is_complete(&"I"): return
		if host.level_id == 4 and room == "H" and not world.combat.is_clear("H"): return
		if host.level_id == 6 and room == "C" and not world.cleared: return
		if host.level_id == 7 and room == "F" and world.step < world.Step.NORTH: return
		if host.level_id == 5 and room == "B" and not world.lamp_lit: return
		_save()
