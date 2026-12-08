extends Label
## 独白属于当前穿行者。字幕不接管输入，停顿、战斗和换场均让出声音。
const FONT := preload("res://scenes/ui/hand_paper_font.tres")

var story: Node
var spoken := {}
var current_id := ""
var _next_id := ""
var _next_line := ""
var _remaining := 0.0
var _gap := 0.0
var _expiry := 0.0
var _tts_id := -1
var _voice := ""
var _can_speak := false

func setup(owner_story: Node) -> void:
	story = owner_story
	name = "TravelerSubtitle"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	clip_text = true
	add_theme_font_override("font", FONT)
	add_theme_font_size_override("font_size", 17)
	add_theme_color_override("font_color", Color("#fff6de"))
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color(0.06, 0.055, 0.05, 0.9)
	backing.set_corner_radius_all(5)
	backing.content_margin_left = 12
	backing.content_margin_right = 12
	backing.content_margin_top = 5
	backing.content_margin_bottom = 5
	add_theme_stylebox_override("normal", backing)
	story.host._hud.add_child(self)
	get_parent().resized.connect(_place)
	_place()
	hide()
	_can_speak = DisplayServer.get_name() != "headless" and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH)

func _place() -> void:
	var extent: Vector2 = get_parent().size
	var width := minf(490.0, extent.x * 0.66)
	var font := get_theme_font("font")
	var measured := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, width - 24, get_theme_font_size("font_size"))
	size = Vector2(width, ceilf(measured.y) + 14)
	position = Vector2((extent.x - width) * 0.5, extent.y * 0.73 - size.y * 0.5)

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
		if _remaining <= 0 and (_tts_id == -1 or not DisplayServer.tts_is_speaking() or _remaining < -6): _finish()
		return
	if _next_id.is_empty() or _gap > 0: return
	current_id = _next_id
	spoken[current_id] = true
	_next_id = ""
	var full_name: String = story.host.CHARACTERS.definition(story.host._player.character_id).name
	var speaker := full_name.get_slice(" · ", 1) if " · " in full_name else full_name
	text = "%s　·　自语\n%s" % [speaker, _next_line]
	show()
	_place()
	_place.call_deferred()
	_remaining = clampf(1.5 + _next_line.length() * 0.22, 4.0, 9.0)
	if _can_speak:
		if _voice.is_empty():
			var voices := DisplayServer.tts_get_voices_for_language("zh")
			if not voices.is_empty(): _voice = voices[0]
		var master := AudioServer.get_bus_index("Master")
		var volume := roundi(clampf(db_to_linear(AudioServer.get_bus_volume_db(master)), 0, 1) * 90)
		if not _voice.is_empty() and volume > 0 and not AudioServer.is_bus_mute(master):
			_tts_id = get_instance_id() & 0x3fffffff
			DisplayServer.tts_speak(_next_line, _voice, volume, 1.0, 1.05, _tts_id)

func _finish() -> void:
	hide()
	current_id = ""
	_gap = 1.2
	_stop_voice()

func _stop_voice() -> void:
	if _tts_id != -1:
		DisplayServer.tts_stop()
		_tts_id = -1

func _exit_tree() -> void:
	_stop_voice()
