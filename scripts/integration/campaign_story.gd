extends Node
## Run-local evidence is merged into the campaign journal at the real exit.
const PLAN = preload("res://scenes/dungeon/level04/observatory_plan.gd")
const SITE = preload("res://scripts/integration/adventure_site.gd")
const READER = preload("res://scripts/integration/adventure_reader.gd")
const EARLY = preload("res://scripts/integration/adventure_early.gd")
const LATE = preload("res://scripts/integration/adventure_late.gd")
const PALACE = preload("res://scripts/integration/adventure_palace.gd")
const COPY = preload("res://scripts/integration/expedition_text.gd")
const SPEECH = preload("res://scripts/integration/traveler_speech.gd")
const ARRIVALS := COPY.ARRIVALS
var host: Node
var world: Node
var reader: Node
var speech: Label
var _reading_site := ""
const REQUIRED_STORY := ["palace_servant", "palace_verdict", "broken_pipe", "new_pact", "sunrise"]
var _battle_page := ""
var _pending_battle_room := ""
var _pending_battle_release: Callable
var _published_battles: Dictionary = {}
var _battle_queued_frame := -1
var _release: Callable
var _cinematic := false
var chapter: RefCounted
var records: Dictionary = {}
var evidence: Dictionary = {}
var _rooms: Array[String] = []
var _links: Array[String] = []
var _last_room := ""
var _started := false
var _owns_pause := false
var _focus: Control
var panel: CanvasLayer
var tokens := {}

func grant_token(id:String) -> void:
	tokens[id] = true
	if not host.practice_run:
		host.get_node("MenuNavigation").progress.acquire(id)

func has_token(id:String) -> bool:
	if tokens.has(id): return true
	return not host.practice_run and host.get_node("MenuNavigation").progress.has_acquired(id)

func note(id:String,title:String,body:String) -> void:
	if not _started: return
	var page := _entry(id,"paper",title,body)
	page.field_note = true
	records[id] = page
	discover(id)

func open_device(view:CanvasLayer) -> bool:
	if not _started or _cinematic or is_instance_valid(panel) or has_pending_battle_page() or not host.set_paused(true):
		view.free()
		return false
	host._commerce.pause_menu.hide()
	panel = view
	add_child(panel)
	return true

func close_device(view:CanvasLayer) -> void:
	if panel != view: return
	view.hide()
	view.queue_free()
	panel = null
	host.set_paused(false)

func choose(title:String,body:String,options:Array,callback:Callable) -> bool:
	if not open_device(preload("res://scenes/ui/field_panel.gd").new()): return false
	var pages := evidence.values().filter(func(p): return p.level == host.level_id)
	pages.reverse()
	panel.show_options(title,body,options,pages,_answered.bind(callback))
	return true

func _answered(index:int,callback:Callable) -> void:
	panel = null
	if not host.set_paused(false): return
	if callback.is_valid(): callback.call(index)


func bind(run: Node) -> void:
	host = run
	world = host._dungeon
	reader = READER.new()
	reader.name = "AdventureReader"
	add_child(reader)
	reader.closed.connect(_on_close)
	reader.record_read.connect(_mark_read)
	speech = SPEECH.new()
	speech.setup(self)
	if host.level_id >= 6:
		world.story = self
		return
	if host.level_id <= 3:
		var encounters: Array = world._encounters.values() if host.level_id == 2 else world._encounters
		for encounter: Node in encounters:
			encounter.after_battle = after_battle
	elif host.level_id == 4:
		world.after_battle = after_battle
	else:
		world.combat.after_battle = after_battle
	chapter = PALACE.new() if host.level_id == 5 else (EARLY.new() if host.level_id <= 2 else LATE.new())
	chapter.setup(self)
	if host.level_id == 1:
		var gatekeeper := preload("res://scripts/integration/gatekeeper_story.gd").new()
		gatekeeper.name = "GatekeeperStory"
		add_child(gatekeeper)
		gatekeeper.bind(self)
	if host.level_id == 3:
		var sand_king := preload("res://scripts/integration/sand_king_story.gd").new()
		sand_king.name = "SandKingStory"
		add_child(sand_king)
		sand_king.bind(self)
	if host.level_id == 4: world.room_changed.connect(_trace_room)

func begin() -> void:
	if _started: return
	_started = true
	var level: int = host.level_id
	# 直接选关与旧档只在本局借用前置道具，不伪造前关的实际收集记录。
	if level == 6: tokens["crown_piece"] = true
	if level == 7:
		tokens["crew_list"] = true
		tokens["broken_pipe"] = true
	if not host.practice_run:
		evidence = host.get_node("MenuNavigation").progress.story_pages.duplicate(true)
	if level == 4: _trace_room("", 0)
	var id := "field_note_%d" % level
	add_page(id, "paper")
	discover(id)
	if level != 1: host._hud.show_item_message(COPY.ARRIVALS[level-1],35,"拾火者手记")

	if level == 5: chapter.begin(self)

## Corridors are only inked once both ends have been walked in succession.
func _trace_room(_label: String, _count: int) -> void:
	var room := String(world.current_room)
	if not _started or not PLAN.CENTERS.has(room): return
	if room not in _rooms: _rooms.append(room)
	if _last_room != "" and _last_room != room:
		var link := _last_room + room
		if link not in PLAN.LINKS: link = room + _last_room
		if link in PLAN.LINKS and link not in _links: _links.append(link)
	_last_room = room

func add_page(id: String, kind: String) -> void:
	if records.has(id): return
	records[id] = _entry(id,kind,COPY.PAGES[id][0],COPY.body(id),COPY.visual(id))

func _entry(id: String, kind: String, title: String, body: String, visual: Dictionary = {}) -> Dictionary:
	var mark := "实测"
	if id.begins_with("field_note_"): mark = "传闻"
	if id in ["cave_sample","salt_tree","fourth_portrait"]: mark = "拓印"
	return {"mark":mark,"id":id,"level":host.level_id,"kind":kind,"title":title,"body":body,"visual":visual,"read":false}

func add_record(id: String, parent: Node3D, at: Vector3, kind: String, presentation: Script = SITE) -> Node3D:
	add_page(id,kind)
	var node: Node3D = presentation.new()
	node.name = id
	node.story = self
	node.record_id = id
	node.kind = kind
	node.title = records[id].title
	node.position = at
	parent.add_child(node)
	return node

func update_record(id: String, variant: String) -> void:
	records[id].variant = variant
	records[id].body = COPY.body(id, variant)
	if evidence.has(id): discover(id)

func react(id: String) -> void:
	if not _started: return
	var line: String = COPY.REACTIONS.get(id, "")
	if id == "castle_board":
		line = COPY.AT_BOARD.get(String(host._player.character_id), "")
	elif id == "field_note_5":
		line = COPY.AT_DESCENT.get(String(host._player.character_id), "")
	elif id == "cave_rescue_letter" and host._player.character_id == "lan":
		line = COPY.LAN_NOTE
	elif id == "mirror_log" and host._player.character_id == "astra":
		line = "三张脸，四个名字。是谁在镜头后面？"
	speech.offer(id, line)

func discover(id: String) -> void:
	if not _started or not records.has(id): return
	var page: Dictionary = records[id].duplicate()
	var prior: Dictionary = evidence.get(id,{})
	page.read = prior.get("read",false) and prior.get("body","") == page.body
	evidence[id] = page

func has_evidence(id: String) -> bool:
	return evidence.has(id)

func _mark_read(id: String) -> void:
	if not evidence.has(id) or evidence[id].read: return
	evidence[id].read = true
	if not host.practice_run and host.get_run_state() == host.RunState.VICTORY:
		host.get_node("MenuNavigation").progress.mark_story_read(id)

func set_cinematic(value: bool) -> void:
	_cinematic = value

func can_inspect() -> bool:
	if _cinematic or not _started or host._transition_queued or host.get_run_state() != host.RunState.PLAYING or get_tree().paused: return false
	if host._is_dungeon_modal_open() or host._commerce.view != host._commerce.View.NONE: return false
	match host.level_id:
		1,2:
			var encounters: Array = world._encounters if host.level_id == 1 else world._encounters.values()
			for encounter: Node in encounters:
				if encounter._active and not encounter._completed: return false
		3: return world._active_room == &""
		4: return world.combat.active_room.is_empty() and not world.needle.is_folding
		5: return world.combat.active_room.is_empty()
		6,7: return not world.in_combat()
	return true

## 清场信号仍立即结算掉落和波次。门锁与下一个任务留到手记确认后再交接。
func has_pending_battle_page() -> bool:
	return not _pending_battle_room.is_empty() or not _battle_page.is_empty()

func after_battle(room: String, release: Callable) -> void:
	# An early or unrelated notification must not reserve the next room's release callback.
	if _published_battles.has(room) or has_pending_battle_page() or not _battle_room_is_clear(room): return
	_pending_battle_room = room
	_battle_queued_frame = Engine.get_process_frames()
	_pending_battle_release = release

func _battle_room_is_clear(room: String) -> bool:
	match host.level_id:
		1,2,3:
			var encounters: Array = world._encounters.values() if host.level_id == 2 else world._encounters
			for encounter: Node in encounters:
				if String(encounter._room_id) != room: continue
				if not encounter._completed or not encounter._controller.is_complete(encounter._room_id): return false
				if encounter._controller.get_remaining_enemies(encounter._room_id) != 0: return false
				return encounter.get_encounter_enemies().is_empty()
			return false
		4:
			return world.combat.is_clear(room) and world.combat.get_encounter_enemies().is_empty()
		5:
			var encounter: Node = world.combat._encounters.get(StringName(room))
			return encounter != null and encounter._cleared and encounter.living_count() == 0
		6:
			if world.cycle.encounters.has(room):
				var encounter: Node = world.cycle.encounters[room]
				return encounter._cleared and encounter.living_count() == 0
			if room == "C": return world._platform_clear()
			if room == "D": return world.boss.is_dead()
		7:
			var conflict = world.conflict
			if room == "shell":
				# The shell frees itself after emitting cracked. The THIN step
				# persists until confirmation, whereas a checkpoint retry exits it.
				return world.step == world.Step.THIN and not world.in_combat()
			if not conflict.rivals.is_empty() or not conflict.suspended.is_empty(): return false
			if room == "F":
				var echoes: Array = conflict.reserves.F
				return world.step == world.Step.ECHO and not echoes.is_empty() and echoes.all(func(unit): return not is_instance_valid(unit) or unit.is_dead())
			if room == "B": return world.eater.is_dead()
			if room == "D": return world.boss.is_dead()
	return false

func _publish_battle(room: String, release: Callable) -> void:
	_published_battles[room] = true
	var id := "battle_%d_%s" % [host.level_id, room]
	if room == "l1_boss" and world.get("watch") != null:
		if not world.watch.get("handed_over"): id += "_force"
		if host._player.character_id == "iron": id += "_iron"
	if evidence.get(id, {}).get("read", false):
		if release.is_valid(): release.call()
		return
	read_before_release(id, release)

func read_before_release(id: String, release: Callable) -> void:
	if _battle_page == id: return
	assert(_battle_page.is_empty())
	_battle_page = id
	_release = release
	if can_inspect(): add_page(id,"paper")

func _process(_delta: float) -> void:
	if not _pending_battle_room.is_empty() and Engine.get_process_frames() > _battle_queued_frame and _battle_room_is_clear(_pending_battle_room) and can_inspect():
		var room := _pending_battle_room
		var release := _pending_battle_release
		_pending_battle_room = ""
		_pending_battle_release = Callable()
		_publish_battle(room, release)
	# 等本轮死亡信号分发完毕。复活、暂停、其他读物结束后仍能接回这一页。
	if not _battle_page.is_empty() and _reading_site.is_empty() and can_inspect():
		if not records.has(_battle_page): add_page(_battle_page,"paper")
		inspect(_battle_page)

func inspect(id: String) -> bool:
	if not _battle_page.is_empty() and id != _battle_page: return false
	if not records.has(id) or not can_inspect(): return false
	_focus = get_viewport().gui_get_focus_owner()
	if not host.set_paused(true): return false
	_owns_pause = true
	_reading_site = id
	speech.silence()
	host._commerce.pause_menu.hide()
	discover(id)
	var required := id == _battle_page or id in REQUIRED_STORY
	if not required: _mark_read(id)
	var page: Dictionary = records[id]
	reader.open_record(page.kind,page.title,page.body,host.level_id != 1,page.get("visual",{}))
	if required: reader.require_confirmation()
	return true

## 暂借机关已经取得的暂停。返回时恢复焦点和未提交的机关草稿。
func attach_journal(layer: CanvasLayer) -> void:
	if not _started or reader.is_open() or not get_tree().paused or not layer.visible: return
	var previous := layer.process_mode
	var focus := get_viewport().gui_get_focus_owner()
	layer.process_mode = Node.PROCESS_MODE_DISABLED
	layer.hide()
	reader.closed.connect(func():
		if not is_instance_valid(layer) or not layer.is_inside_tree(): return
		layer.process_mode = previous
		layer.show()
		if is_instance_valid(focus) and focus.is_visible_in_tree(): focus.grab_focus()
	, CONNECT_ONE_SHOT)
	open_journal()

## The map keeps its existing pause while the back page is unfolded.
func open_journal(initial_id: String = "") -> void:
	speech.silence()
	reader.open_journal(evidence.values(),initial_id)
	if reader.is_open(): get_tree().call_group("tutorial_guides","observe","journal")

func _on_close() -> void:
	if _owns_pause:
		_owns_pause = false
		if host.get_run_state() == host.RunState.PAUSED: host.set_paused(false)
		_mark_read(_reading_site)
		if _reading_site == _battle_page:
			var release := _release
			_release = Callable()
			_battle_page = ""
			if release.is_valid(): release.call()
		react(_reading_site)
		if host.level_id == 5: chapter.record_closed(self, _reading_site)
		_reading_site = ""
		if is_instance_valid(_focus) and _focus.is_visible_in_tree(): _focus.grab_focus()
	_focus = null

## 出口的推进行为负责解锁手记与结算，跳过所有可选读物也能获得主线信息。
func settle() -> void:
	var summary: String = COPY.SUMMARIES[host.level_id - 1]
	if host.level_id == 3:
		# 保留正式地图记录的战斗、泄压及灯机取得状态。
		summary = host._run_result.get("completion_summary", summary)
	if host.level_id == 1:
		if not world.watch.get("handed_over"):
			summary = summary.replace("铜卫终于交岗。", "铜卫倒下了，手里仍攥着那把守门的剑。")
		elif host._player.character_id == "iron":
			summary = "「教官，你可以交岗了。」铜卫认出了当年的新兵。\n" + summary
	if host.level_id == 4:
		if has_evidence("needle_folded"):
			var traveler: String = host.CHARACTERS.definition(host._player.character_id).name
			var id := "return_bay"
			add_page(id, "paper")
			records[id].traveler = traveler
			records[id].body = COPY.body(id, "", traveler)
			records[id].rooms = _rooms.duplicate()
			records[id].links = _links.duplicate()
			discover(id)
			summary += "\n归路已画在手记背面。白鸦会把图送往驿站，替后来的人留一条回去的路。"
		summary += "\n支线 %d/4" % world.optional_count()
	host._run_result["completion_summary"] = summary
	if not host.practice_run:
		host.get_node("MenuNavigation").progress.complete(host.level_id,evidence)
