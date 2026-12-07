extends Node
## Run-local evidence is merged into the campaign journal at the real exit.
const SITE = preload("res://scripts/integration/adventure_site.gd")
const READER = preload("res://scripts/integration/adventure_reader.gd")
const EARLY = preload("res://scripts/integration/adventure_early.gd")
const LATE = preload("res://scripts/integration/adventure_late.gd")
const PALACE = preload("res://scripts/integration/adventure_palace.gd")
const COPY = preload("res://scripts/integration/expedition_text.gd")
const SPEECH = preload("res://scripts/integration/traveler_speech.gd")
var host: Node
var world: Node
var reader: Node
var speech: Label
var _reading_site := ""
var chapter: RefCounted
var records: Dictionary = {}
var evidence: Dictionary = {}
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
	chapter = PALACE.new() if host.level_id == 5 else (EARLY.new() if host.level_id <= 2 else LATE.new())
	chapter.setup(self)

func begin() -> void:
	if _started: return
	_started = true
	var level: int = host.level_id
	if not host.practice_run:
		evidence = host.get_node("MenuNavigation").progress.story_pages.duplicate(true)
	var id := "field_note_%d" % level
	add_page(id, "paper")
	discover(id)
	host._hud.show_item_message(COPY.ARRIVALS[level-1],35,"拾火者手记")

	if level == 1: speech.offer("departure", COPY.AT_BOARD.get(String(host._player.character_id), ""))
	if level == 5: chapter.begin(self)

func add_page(id: String, kind: String) -> void:
	assert(not records.has(id), "Duplicate expedition record: "+id)
	records[id] = _entry(id,kind,COPY.PAGES[id][0],COPY.body(id))

func _entry(id: String, kind: String, title: String, body: String) -> Dictionary:
	var mark := "实测"
	if id.begins_with("field_note_") or id == "castle_board": mark = "传闻"
	if id in ["castle_cliff","cave_sample","salt_tree","fourth_portrait"]: mark = "拓印"
	return {"mark":mark,"id":id,"level":host.level_id,"kind":kind,"title":title,"body":body,"read":false}

func add_record(id: String, parent: Node3D, at: Vector3, kind: String) -> Node3D:
	add_page(id,kind)
	var node := SITE.new()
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
		line = "矿难后第九天……原来你也等过我。哥再往前找一段。"
	elif id == "mirror_log" and host._player.character_id == "astra":
		line = "老师，原来那些笔记是和粮车一起走过夜路的。"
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
		5: return world.combat.active_room.is_empty()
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
	reader.open_record(page.kind,page.title,page.body)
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
		if host.level_id == 5: chapter.record_closed(self, _reading_site)
		_reading_site = ""
		if is_instance_valid(_focus) and _focus.is_visible_in_tree(): _focus.grab_focus()
	_focus = null

## 出口的推进行为负责解锁手记与结算，跳过所有可选读物也能获得主线信息。
func settle() -> void:
	if host.level_id == 3:
		discover("workshop_alarm")
	var summary: String = COPY.SUMMARIES[host.level_id - 1]
	if host.level_id == 1 and host._player.character_id == "iron":
		summary = "「教官，你可以交岗了。」铜卫认出了当年的新兵。\n" + summary
	if host.level_id == 4:
		summary += "\n支线 %d/4" % world.optional_count()
	host._run_result["completion_summary"] = summary
	if not host.practice_run:
		host.get_node("MenuNavigation").progress.complete(host.level_id,evidence)
