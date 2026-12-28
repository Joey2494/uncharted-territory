extends "res://scenes/ui/story_subtitle.gd"
## 独白只显示为字幕，不接管输入。暂停、战斗和换场时收起。

var story: Node
var spoken := {}
var current_id := ""
var _next_id := ""
var _next_line := ""
var _remaining := 0.0
var _gap := 0.0
var _expiry := 0.0

func setup(owner_story: Node) -> void:
	story = owner_story
	process_mode = Node.PROCESS_MODE_ALWAYS
	mount(story.host._hud, "TravelerSubtitle", Color("#fff6de"))

func offer(id: String, line: String) -> void:
	if id in spoken or line.is_empty() or _next_id == id: return
	# 快速连续调查时，只保留最近一处尚未说出的反应。
	_next_id = id
	_next_line = line
	_expiry = 10.0
	_gap = maxf(_gap, 0.35)

func silence() -> void:
	_next_id = ""
	if not current_id.is_empty(): _finish()

func _process(delta: float) -> void:
	if current_id.is_empty() and _next_id.is_empty(): return
	_expiry -= delta
	if _expiry <= 0: _next_id = ""
	if not is_instance_valid(story) or not story.can_inspect():
		if not current_id.is_empty(): _finish()
		return
	_gap = maxf(0.0, _gap - delta)
	if not current_id.is_empty():
		_remaining -= delta
		if _remaining <= 0: _finish()
		return
	if _next_id.is_empty() or _gap > 0: return
	current_id = _next_id
	spoken[current_id] = true
	_next_id = ""
	var full_name: String = story.host.CHARACTERS.definition(story.host._player.character_id).name
	var speaker := full_name.get_slice(" · ", 1) if " · " in full_name else full_name
	set_line("%s　·　自语\n%s" % [speaker, _next_line])
	show()
	_remaining = clampf(1.5 + _next_line.length() * 0.22, 4.0, 9.0)

func _finish() -> void:
	hide()
	current_id = ""
	_gap = 1.2
