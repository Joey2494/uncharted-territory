extends Node
## Run-local evidence is merged into the campaign journal at the real exit.
const PLAN = preload("res://scenes/dungeon/level04/observatory_plan.gd")
const SITE = preload("res://scripts/integration/adventure_site.gd")
const READER = preload("res://scripts/integration/adventure_reader.gd")
const EARLY = preload("res://scripts/integration/adventure_early.gd")
const LATE = preload("res://scripts/integration/adventure_late.gd")
const COPY = preload("res://scripts/integration/expedition_text.gd")
const SPEECH = preload("res://scripts/integration/traveler_speech.gd")
const ARRIVALS := [
	"旧王城在百年前沉入地下。穿过遗迹，沿北门山路寻找星煤与灯机。",
	"王族拆走了灯芯。北门后的矿道里，还留着最后一车星煤。",
	"下游少了半个蝎巢。要知道是水在涨，还是岸在动，得在工坊亲眼看一次退潮。",
	"针就在山上。到达台的救难图里，夹着守镜人绫砂留下的一封信。"
]
var host: Node
var world: Node
var reader: Node
var speech: Label
var _reading_site := ""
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
	chapter = EARLY.new() if host.level_id <= 2 else LATE.new()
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
	if not host.practice_run:
		evidence = host.get_node("MenuNavigation").progress.story_pages.duplicate(true)
	if level == 4: _trace_room("",0)
	var id := "field_note_%d" % level
	add_page(id, "paper")
	discover(id)
	host._hud.show_item_message(ARRIVALS[level-1],35,"探险手记")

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
	assert(not records.has(id), "Duplicate expedition record: "+id)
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
	elif id == "cave_nest" and host.level_id == 2 and String(host._player.character_id) == "lan":
		line = COPY.LAN_NOTE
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
	return true

func inspect(id: String) -> bool:
	if not records.has(id) or not can_inspect(): return false
	_focus = get_viewport().gui_get_focus_owner()
	if not host.set_paused(true): return false
	_owns_pause = true
	_reading_site = id
	speech.silence()
	host._commerce.pause_menu.hide()
	discover(id)
	_mark_read(id)
	var page: Dictionary = records[id]
	reader.open_record(page.kind,page.title,page.body,host.level_id != 1,page.get("visual",{}))
	return true

## The map keeps its existing pause while the back page is unfolded.
func open_journal(initial_id: String = "") -> void:
	speech.silence()
	reader.open_journal(evidence.values(),initial_id)

func _on_close() -> void:
	if _owns_pause:
		_owns_pause = false
		if host.get_run_state() == host.RunState.PAUSED: host.set_paused(false)
		react(_reading_site)
		_reading_site = ""
		if is_instance_valid(_focus) and _focus.is_visible_in_tree(): _focus.grab_focus()
	_focus = null

func settle() -> void:
	if host.level_id == 4 and has_evidence("needle_folded"):
		var traveler: String = host.CHARACTERS.definition(host._player.character_id).name
		var id := "return_bay"
		add_page(id, "paper")
		records[id].traveler = traveler
		records[id].body = COPY.body(id, "", traveler)
		records[id]["rooms"] = _rooms.duplicate()
		records[id]["links"] = _links.duplicate()
		discover(id)
		host._run_result["completion_summary"] = "%s\n边城驿站 · %s把图翻到背面：「从升降台到还岸湾，这段可以抄。」" % [host._run_result.get("completion_summary","归途已绘入地图纸背。"),traveler]
	if not host.practice_run:
		host.get_node("MenuNavigation").progress.complete(host.level_id,evidence)
