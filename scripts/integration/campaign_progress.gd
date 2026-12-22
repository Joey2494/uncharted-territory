extends RefCounted
## Scene-local facades share one authoritative in-memory state per save file.
static var override_path: String = ""
const STORY_TEXT = preload("res://scripts/integration/expedition_text.gd")
const LEVEL_IDS := ["level1", "level2", "level3", "level4", "level5", "level6", "level7"]

class SessionState:
	var message: String = ""
	var completed: Array = []
	var played: Array = []
	var story_pages := {}
	var last_played: StringName = &""
	var acquired_items: Array = []

static var _sessions: Dictionary = {}
var _state: SessionState
var message: String:
	get: return _state.message
	set(value): _state.message = value
var completed: Array:
	get: return _state.completed
	set(value): _state.completed = value
var played: Array:
	get: return _state.played
	set(value): _state.played = value
var story_pages: Dictionary:
	get: return _state.story_pages
var _last_played: StringName:
	get: return _state.last_played
	set(value): _state.last_played = value
var path := "user://campaign_progress.cfg"

func _init(save_path: String = "user://campaign_progress.cfg") -> void:
	path = override_path if not override_path.is_empty() else save_path
	var session_key := ProjectSettings.globalize_path(path).simplify_path()
	if _sessions.has(session_key):
		_state = _sessions[session_key]
		return
	_state = SessionState.new()
	_sessions[session_key] = _state
	# Load only on the first access in this process. A scene replacement must not
	# replace unsaved completions, visits or the warning with an older disk snapshot.
	var config := ConfigFile.new()
	if config.load(path) == OK:
		var acquired: Variant = config.get_value("campaign", "acquired_items", [])
		if acquired is Array:
			_state.acquired_items = acquired.filter(func(id: Variant) -> bool: return id is String)
		var revision: String = str(config.get_value("expedition", "revision", ""))
		# 藏宝图版同时开始写入剧情道具，可据此识别未标版本的手记。
		var from_map := revision.is_empty() and config.has_section_key("campaign", "acquired_items")
		var pages: Variant = config.get_value("expedition", "pages", {})
		if pages is Dictionary and (from_map or revision in [STORY_TEXT.REVISION, STORY_TEXT.PREVIEW_REVISION]):
			for key: Variant in pages:
				var page: Variant = pages[key]
				if not key is String or not page is Dictionary:
					continue
				if page.get("id") != key or page.get("level") not in range(1, LEVEL_IDS.size()+1):
					continue
				if STORY_TEXT.PAGES.has(key):
					_state.story_pages[key] = STORY_TEXT.refresh_saved(page)
				elif page.get("field_note") == true and page.get("title") is String and page.get("body") is String:
					_state.story_pages[key] = {"id":key,"field_note":true,"kind":"paper","level":page.level,
						"mark":"实测","title":page.title,"body":page.body,"visual":{},"read":page.get("read")==true}
		var stored: Variant = config.get_value("campaign", "completed", [])
		if stored is Array: completed = stored.filter(func(v: Variant) -> bool: return str(v) in LEVEL_IDS)
		stored = config.get_value("campaign", "played", [])
		if stored is Array: played = stored.filter(func(v: Variant) -> bool: return str(v) in LEVEL_IDS)
		stored = config.get_value("campaign", "last_played", "")
		if (stored is String or stored is StringName) and str(stored) in played:
			_last_played = StringName(stored)
		elif not played.is_empty():
			# Older saves only have first-visit history. Preserve their previous continue target
			# until the next actual run writes an explicit recent level.
			_last_played = StringName(played.back())

func is_unlocked(id: StringName) -> bool:
	# 本地测试版七关均开放，通关和最近游玩仍按真实行为记录。
	return String(id) in LEVEL_IDS
func has_played(id: StringName) -> bool: return String(id) in played
func is_completed(id: StringName) -> bool: return String(id) in completed
func recommended_level() -> StringName:
	for index in range(LEVEL_IDS.size() - 1, -1, -1):
		if is_unlocked(StringName(LEVEL_IDS[index])): return StringName(LEVEL_IDS[index])
	return &"level1"
func get_last_played_level() -> StringName: return _last_played

func has_acquired(id: String) -> bool:
	return id in _state.acquired_items

func acquire(id: String) -> void:
	if id in _state.acquired_items: return
	_state.acquired_items.append(id)
	_save()

func has_saved_progress() -> bool:
	return not played.is_empty() or not completed.is_empty() or FileAccess.file_exists(path)

func mark_played(level: int) -> void:
	var id := "level%d" % level
	if id not in LEVEL_IDS: return
	if id not in played: played.append(id)
	# Main calls this only after starting gameplay, including re-entered levels.
	_last_played = StringName(id)
	_save()
func complete(level: int, pages: Dictionary = {}) -> void:
	var id := "level%d" % level
	if id not in LEVEL_IDS: return
	if id not in completed: completed.append(id)
	_state.story_pages.merge(pages.duplicate(true),true)
	_save()
func mark_story_read(id: String) -> void:
	if not story_pages.has(id) or story_pages[id].read: return
	story_pages[id].read = true
	_save()

func _save() -> void:
	var config := ConfigFile.new()
	# Retain unrelated fields already present in the save.
	config.load(path)
	config.set_value("expedition", "revision", STORY_TEXT.REVISION)
	config.set_value("expedition","pages",story_pages)
	config.set_value("campaign", "completed", completed)
	config.set_value("campaign", "played", played)
	config.set_value("campaign", "last_played", String(_last_played))
	config.set_value("campaign", "acquired_items", _state.acquired_items)
	message = "" if config.save(path) == OK else "进度保存失败，当前会话仍可继续"
