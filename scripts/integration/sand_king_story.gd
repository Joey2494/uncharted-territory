extends Node
## 第三关沙缚王对白只跟随真实战斗信号，不替换原有倒地动画。
signal line_started(speaker: String, line: String)

const CHALLENGE := "你也来取灯机？王的人要拿它烧夜。"
const DEFEAT := "不是王的人……好。灯机拿去。黎说要去拦下灯芯。去找她，问问她，能不能让火歇一歇。"
const Keys = preload("res://scripts/integration/game_controls.gd")
const Subtitle = preload("res://scenes/ui/story_subtitle.gd")
var story: Node
var host: Node
var boss: CharacterBody3D
var subtitle: Subtitle
var _queue: Array[Dictionary] = []
var _remaining := 0.0
var _challenged := false
var _defeated := false
var _asked := false
var _answered := false

func bind(controller: Node) -> void:
	story = controller
	host = story.host
	boss = host._boss
	if boss == null: return
	boss.battle_started.connect(_on_challenge)
	boss.died.connect(_on_defeat)
	subtitle = Subtitle.new()
	subtitle.mount(host._hud, "SandKingSubtitle")

func _on_challenge() -> void:
	if _challenged or host.get_run_state() != host.RunState.PLAYING: return
	_challenged = true
	_queue.append({"speaker": "沙缚王", "line": CHALLENGE, "duration": 6.4})
	_start_next_line()

func _on_defeat() -> void:
	if _defeated: return
	_defeated = true
	# 战后对白由手记完整呈现，避免合上手记又从头播放字幕。
	_queue.clear()
	_remaining = 0.0
	if is_instance_valid(subtitle): subtitle.hide()
	line_started.emit("沙缚王", DEFEAT)

func _start_next_line() -> void:
	if _remaining > 0.0 or _queue.is_empty(): return
	story.speech.silence()
	var entry: Dictionary = _queue.pop_front()
	_remaining = float(entry.duration)
	if is_instance_valid(subtitle):
		subtitle.set_line("%s\n%s" % [entry.speaker, entry.line])
	line_started.emit(String(entry.speaker), String(entry.line))

func _process(delta: float) -> void:
	if not is_instance_valid(host) or not is_instance_valid(subtitle): return
	var running: bool = host.get_run_state() == host.RunState.PLAYING and not get_tree().paused
	subtitle.visible = running and _remaining > 0.0
	if not running: return
	if _challenged and not _defeated and is_instance_valid(boss):
		if boss._phase_two and not _asked:
			_asked = true
			_say("你，又要烧什么？" + ("　[%s] 出示工牌" % Keys.key("interact") if story.world.devices.brick_open else ""))
		if boss.reminded and not _answered:
			_answered = true
			_say("这是我的名字。你看，还有人记得。那就……让我再看看。")
	if _remaining > 0.0:
		_remaining = maxf(0.0, _remaining - delta)
		if _remaining == 0.0: _start_next_line()

func _say(line: String) -> void:
	_remaining = 0.0
	_queue.append({"speaker":"坊主","line":line,"duration":5.0})
	_start_next_line()
