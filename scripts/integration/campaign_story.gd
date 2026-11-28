extends Node
## Run-local evidence is merged into the campaign journal at the real exit.
const PLAN = preload("res://scenes/dungeon/level04/observatory_plan.gd")
const SITE = preload("res://scripts/integration/adventure_site.gd")
const READER = preload("res://scripts/integration/adventure_reader.gd")
const EARLY = preload("res://scripts/integration/adventure_early.gd")
const LATE = preload("res://scripts/integration/adventure_late.gd")
const NOTES := [
	["门下的贝壳","离最近的海还有半年脚程。今早，一枚湿贝壳从封了百年的城门底下滚出来，在我的旧地图背面印下一道岸线。半尺说，越过此门便能找到指向归途的泊星针。"],
	["洞口的岔路","探险者半尺沿盐线找海，留下了指向洞窟的虚线。矿工曾在这里接通东西两条线，也许他们知道潮声从哪里来。"],
	["进入回流工坊","旧地图把城堡和洞窟画在遥远的两端，门后却能从一处走到另一处。工坊里的人留下了测水的刻度。"],
	["找针的人","前人怀疑，泊星针每指一次归途，就从别处借走一截岸。观测站保存着镜师绫砂的底片，或许还能找到归还海岸的办法。"]
]
const ARRIVALS := [
	"湿贝壳在地图背面留下一道盐印。门旁钉着半尺的告示。",
	"洞口的铜牌分出两道线，一道通向岩芯勘验室。",
	"井壁留着两排刻痕。有人在旧水线旁量过另一件东西。",
	"值班台上压着一片旧底片。往前的路在观测站分成两翼。"
]
var host: Node
var world: Node
var reader: Node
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
	chapter = EARLY.new() if host.level_id <= 2 else LATE.new()
	chapter.setup(self)
	if host.level_id == 4: world.room_changed.connect(_trace_room)

func begin() -> void:
	if _started: return
	_started = true
	var level: int = host.level_id
	if not host.practice_run:
		evidence = host.get_node("MenuNavigation").progress.story_pages.duplicate(true)
	if chapter.has_method("begin"): chapter.begin()
	if level == 4: _trace_room("",0)
	var id := "field_note_%d" % level
	records[id] = _entry(id,"paper",NOTES[level-1][0],NOTES[level-1][1])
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

func add_page(id: String, kind: String, title: String, body: String) -> void:
	assert(not records.has(id), "Duplicate expedition record: "+id)
	records[id] = _entry(id,kind,title,body)

func _entry(id: String, kind: String, title: String, body: String) -> Dictionary:
	var mark := "实测"
	if id.begins_with("field_note_") or id == "castle_board": mark = "传闻"
	if id in ["castle_cliff","cave_sample","salt_tree","fourth_portrait"]: mark = "拓印"
	return {"mark":mark,"id":id,"level":host.level_id,"kind":kind,"title":title,"body":body,"read":false}

func add_record(id: String, parent: Node3D, at: Vector3, kind: String, title: String, body: String) -> Node3D:
	add_page(id,kind,title,body)
	var node := SITE.new()
	node.name = id
	node.story = self
	node.record_id = id
	node.kind = kind
	node.title = title
	node.position = at
	parent.add_child(node)
	return node

func update_record(id: String, body: String) -> void:
	if records.has(id): records[id].body = body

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

func can_inspect() -> bool:
	if not _started or host._transition_queued or host.get_run_state() != host.RunState.PLAYING or get_tree().paused: return false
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
	host._commerce.pause_menu.hide()
	discover(id)
	_mark_read(id)
	var page: Dictionary = records[id]
	reader.open_record(page.kind,page.title,page.body)
	return true

## The map keeps its existing pause while the back page is unfolded.
func open_journal(initial_id: String = "") -> void:
	reader.open_journal(evidence.values(),initial_id)

func _on_close() -> void:
	if _owns_pause:
		_owns_pause = false
		if host.get_run_state() == host.RunState.PAUSED: host.set_paused(false)
		if is_instance_valid(_focus) and _focus.is_visible_in_tree(): _focus.grab_focus()
	_focus = null

func settle() -> void:
	if host.level_id == 4 and has_evidence("needle_folded"):
		var traveler: String = host.CHARACTERS.definition(host._player.character_id).name
		var id := "return_bay"
		records[id] = _entry(id,"paper","还岸湾 · 归途实测","我们收起泊星针，亲自走完最后一段路。地图背面的海终于有了岸。绘图人："+traveler+"。")
		records[id]["rooms"] = _rooms.duplicate()
		records[id]["links"] = _links.duplicate()
		discover(id)
		host._run_result["completion_summary"] = "%s\n还岸湾 · %s署名" % [host._run_result.get("completion_summary","归途已绘入地图纸背。"),traveler]
	if not host.practice_run:
		host.get_node("MenuNavigation").progress.complete(host.level_id,evidence)
