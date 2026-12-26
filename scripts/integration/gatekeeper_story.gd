extends Node
## First-level dialogue follows the original combat and death events.
signal line_started(speaker: String, line: String)

const CHALLENGE := "门后的人还没撤。没有命令，谁也不许过。"
const DEFEAT := "命令……现在到了。"
const IRON_RELEASE := "教官。你可以交岗了。"
const IRON_REPLY := "……还是你啊。总算等到你回来了。"
const FONT := preload("res://scenes/ui/hand_paper_font.tres")
var story: Node
var host: Node
var boss: CharacterBody3D
var subtitle: Label
var _queue: Array[Dictionary] = []
var _remaining := 0.0
var _challenged := false
var _defeated := false

func bind(controller: Node) -> void:
	story = controller
	host = story.host
	boss = host._boss
	boss.battle_started.connect(_challenge)
	boss.died.connect(_on_defeated)
	for encounter: Node in story.world._encounters:
		encounter.battle_started.connect(_on_room_started)
	subtitle = Label.new()
	subtitle.name = "GatekeeperSubtitle"
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_override("font", FONT)
	subtitle.add_theme_font_size_override("font_size", 17)
	subtitle.add_theme_color_override("font_color", Color("fff2cf"))
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.06, 0.055, 0.05, 0.9)
	background.set_corner_radius_all(5)
	background.content_margin_left = 12
	background.content_margin_right = 12
	background.content_margin_top = 5
	background.content_margin_bottom = 5
	subtitle.add_theme_stylebox_override("normal", background)
	host._hud.add_child(subtitle)
	host._hud.resized.connect(_place_subtitle)
	subtitle.hide()

func _on_room_started(id: StringName) -> void:
	if id == &"l1_boss":
		_challenge()

func _challenge() -> void:
	if _challenged or host.get_run_state() != host.RunState.PLAYING:
		return
	_challenged = true
	_queue.append({"speaker": "遗迹守门者", "line": CHALLENGE, "duration": 5.4})
	_start_next_line()

func _on_defeated() -> void:
	if _defeated:
		return
	_defeated = true
	# 战后对白由手记完整呈现，避免合上手记又从头播放字幕。
	_queue.clear()
	_remaining = 0.0
	if is_instance_valid(subtitle): subtitle.hide()
	if not story.world.watch.handed_over:
		if host._player.character_id == "iron":
			line_started.emit("Iron", "教官，我还是慢了一步。")
		return
	line_started.emit("遗迹守门者", DEFEAT)
	if host._player.character_id == "iron":
		line_started.emit("Iron", IRON_RELEASE)
		line_started.emit("遗迹守门者", IRON_REPLY)

func _start_next_line() -> void:
	if _remaining > 0.0 or _queue.is_empty():
		return
	story.speech.silence()
	var entry: Dictionary = _queue.pop_front()
	_remaining = entry.duration
	subtitle.text = "%s\n%s" % [entry.speaker, entry.line]
	_place_subtitle()
	line_started.emit(entry.speaker, entry.line)

func _place_subtitle() -> void:
	if not is_instance_valid(subtitle):
		return
	var extent: Vector2 = host._hud.size
	var width := minf(490.0, extent.x * 0.66)
	var height := FONT.get_multiline_string_size(subtitle.text, HORIZONTAL_ALIGNMENT_CENTER, width - 24.0, 17).y + 14.0
	subtitle.size = Vector2(width, height)
	subtitle.position = Vector2((extent.x - width) * 0.5, extent.y * 0.73 - height * 0.5)

func _process(delta: float) -> void:
	if not is_instance_valid(host) or not is_instance_valid(subtitle):
		return
	var running: bool = host.get_run_state() == host.RunState.PLAYING and not get_tree().paused
	subtitle.visible = running and _remaining > 0.0
	if not running:
		return
	if _remaining > 0.0:
		_remaining = maxf(0.0, _remaining - delta)
		if _remaining == 0.0:
			_start_next_line()
