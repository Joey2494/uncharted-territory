extends Node
## First-level dialogue follows the original combat and death events.
signal line_started(speaker: String, line: String)

const CHALLENGE := "门后的人还没撤。没有命令，谁也不许过。"
const DEFEAT := "命令……现在到了。"
const IRON_RELEASE := "教官。你可以交岗了。"
const IRON_REPLY := "……还是你啊。总算等到你回来了。"
const Subtitle = preload("res://scenes/ui/story_subtitle.gd")
var story: Node
var host: Node
var boss: CharacterBody3D
var subtitle: Subtitle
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
	subtitle = Subtitle.new()
	subtitle.mount(host._hud, "GatekeeperSubtitle")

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
	subtitle.set_line("%s\n%s" % [entry.speaker, entry.line])
	line_started.emit(entry.speaker, entry.line)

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
