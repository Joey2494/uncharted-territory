extends Control

signal finished
signal closing_veil_changed(opacity: float)

const KINGDOM_STAGE := preload("res://scenes/cinematics/KingdomOfLight.tscn")
const KINGDOM_SHOT := preload("res://scenes/cinematics/kingdom_of_light.gd")
const NIGHT_STAGE := preload("res://scenes/cinematics/ExtinctionStage.tscn")
const RUIN_STAGE := preload("res://scenes/cinematics/FracturedKingdom.tscn")
const RUIN_SHOT := preload("res://scenes/cinematics/fractured_kingdom.gd")
const EMBER_STAGE := preload("res://scenes/cinematics/EmberTownStage.tscn")
const EMBER_SHOT := preload("res://scenes/cinematics/ember_town_stage.gd")
const FIREBEARER_STAGE := preload("res://scenes/cinematics/FirebearerStage.tscn")
const FIREBEARER_SHOT := preload("res://scenes/cinematics/firebearer_stage.gd")
const JOURNEY_SHOT := preload("res://scenes/cinematics/first_journey.gd")
const KINGDOM_DURATION := KINGDOM_SHOT.SHOT_DURATION
const NIGHT_DURATION := 14.35
const FADE_TO_BLACK := 11.85
const BLACK_HOLD := 13.48
const RUIN_FADE_START := 0.917
const RUIN_TO_EMBER_BLACK_HOLD := 0.60
const KINGDOM_FIRST_LINE := "这个世界的太阳，不在天空。"
const KINGDOM_SECOND_LINE := "它是一盏点燃在山顶观测站里的圣灯，照耀了王国一千年。"
const NIGHT_FIRST_LINE := "直到一百年前，熄灯之夜降临。"
const NIGHT_SECOND_LINE := "圣灯熄灭，王国陷入了漫长的黑暗。"
const VEIL_COLOR := Color(0.055, 0.063, 0.067)
## 旁白 cue：speaker 留空，渲染到独立旁白字幕，不显示人物名。
const EMBER_CUES := [
	{
		"speaker": "",
		"text": "百年长夜，吞没了整个王国。",
		"subtitle": Vector4(0.86, 1.39, 5.50, 6.04)
	},
	{
		"speaker": "",
		"text": "只有一座小镇，还没有放弃最后的灯火。",
		"subtitle": Vector4(6.18, 6.61, 12.21, 12.73)
	},
	{
		"speaker": "",
		"text": "那里，是余烬镇。",
		"subtitle": Vector4(13.26, 13.70, 17.02, 17.54)
	}
]
## 烬伯的对白 cue：灯房交付路线图一段，全部明确属于烬伯。
const KEEPER_NAME := "烬伯"
const FIREBEARER_CUES := [
	{"speaker": KEEPER_NAME, "text": "燃料只够再撑几夜。", "subtitle": Vector4(4.53, FIREBEARER_SHOT.DIALOGUE_START, 7.63, 7.99)},
	{"speaker": KEEPER_NAME, "text": "拿好这张旧路线图。白鸦修补过它。", "subtitle": Vector4(9.20, 9.54, 11.92, 12.25)},
	{"speaker": KEEPER_NAME, "text": "山上还有火。穿过北门，去找星煤和灯机。", "subtitle": Vector4(12.27, 12.59, 15.49, 15.76)},
	{"speaker": KEEPER_NAME, "text": "带着火种上山，试着重新点亮圣灯。", "subtitle": Vector4(15.82, 16.14, 18.72, 19.13)}
]

@export var start_with_kingdom := true
@export var include_aftermath := true

@onready var _frame: Control = %Frame
@onready var _display: SubViewportContainer = %RealTimeFrame
@onready var _subtitle: Label = %Subtitle
@onready var _narration: Label = %Narration
@onready var _veil: ColorRect = %Veil
var _stage: Node3D
var _viewport: SubViewport
var _mounted_scene: PackedScene
var _started_at := 0
var _elapsed := 0.0


func _ready() -> void:
	_frame.resized.connect(_size_subtitle)
	_size_subtitle()
	_mount_stage(KINGDOM_STAGE if start_with_kingdom else NIGHT_STAGE)
	_present()
	_started_at = Time.get_ticks_msec()


func _process(_delta: float) -> void:
	var duration := _firebearer_end() + JOURNEY_SHOT.DURATION if include_aftermath else _night_end()
	_elapsed = minf((Time.get_ticks_msec() - _started_at) * 0.001, duration)
	_present()
	if _elapsed >= duration:
		set_process(false)
		finished.emit()


func _size_subtitle() -> void:
	var font_size := clampi(roundi(_frame.size.x * 0.024), 20, 33)
	_subtitle.add_theme_font_size_override("font_size", font_size)
	_narration.add_theme_font_size_override("font_size", font_size)


func _show_narration(text: String, alpha: float) -> void:
	_narration.text = text
	_narration.modulate.a = alpha
	_subtitle.modulate.a = 0.0


func _show_dialogue(speaker: String, text: String, alpha: float) -> void:
	_subtitle.text = speaker + "：" + text
	_subtitle.modulate.a = alpha
	_narration.modulate.a = 0.0


func _present() -> void:
	if start_with_kingdom and _elapsed < KINGDOM_DURATION:
		_present_kingdom()
	elif include_aftermath and _elapsed >= _firebearer_end():
		_switch_stage(FIREBEARER_STAGE, Color.BLACK)
		_present_journey(_elapsed - _firebearer_end())
	elif include_aftermath and _elapsed >= _ember_end():
		_switch_stage(FIREBEARER_STAGE, Color.BLACK)
		_present_firebearer(_elapsed - _ember_end())
	elif include_aftermath and _elapsed >= _ruin_end():
		_switch_stage(EMBER_STAGE, Color.BLACK)
		_present_embers(_elapsed - _ember_start())
	elif include_aftermath and _elapsed >= _night_end():
		_switch_stage(RUIN_STAGE, Color.BLACK)
		_present_ruin(_elapsed - _night_end())
	else:
		_switch_stage(NIGHT_STAGE, VEIL_COLOR)
		_present_night(_elapsed - KINGDOM_DURATION if start_with_kingdom else _elapsed)


func _night_end() -> float:
	return (KINGDOM_DURATION if start_with_kingdom else 0.0) + NIGHT_DURATION


func _ruin_end() -> float:
	return _night_end() + RUIN_SHOT.DURATION


func _ember_start() -> float:
	return _ruin_end() + RUIN_TO_EMBER_BLACK_HOLD


func _ember_end() -> float:
	return _ember_start() + EMBER_SHOT.DURATION


func _firebearer_end() -> float:
	return _ember_end() + FIREBEARER_SHOT.DURATION


func _switch_stage(scene: PackedScene, veil_color: Color) -> void:
	if scene == _mounted_scene:
		return
	_veil.color = veil_color
	var started := Time.get_ticks_msec()
	_mount_stage(scene)
	_started_at += Time.get_ticks_msec() - started


func _mount_stage(scene: PackedScene) -> void:
	if _viewport != null:
		_display.remove_child(_viewport)
		_viewport.queue_free()
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.handle_input_locally = false
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_display.add_child(_viewport)
	_stage = scene.instantiate()
	_viewport.add_child(_stage)
	_mounted_scene = scene


func _present_kingdom() -> void:
	_stage.present_kingdom(_elapsed)
	if _elapsed < KINGDOM_SHOT.SECOND_LINE_START:
		_show_narration(KINGDOM_FIRST_LINE, _envelope(_elapsed, 1.15, 1.95, 4.55, 5.35))
	else:
		_show_narration(KINGDOM_SECOND_LINE, _envelope(_elapsed, KINGDOM_SHOT.SECOND_LINE_START, 6.45,
			KINGDOM_DURATION - 1.85, KINGDOM_DURATION - 0.95))
	var opening := 1.0 - smoothstep(0.0, 1.05, _elapsed)
	var closing := smoothstep(KINGDOM_DURATION - 1.57, KINGDOM_DURATION, _elapsed)
	_veil.color = Color(VEIL_COLOR, maxf(opening, closing))


func _present_night(time: float) -> void:
	_stage.present_night(time, time)
	if time < 8.23:
		_show_narration(NIGHT_FIRST_LINE, _envelope(time, 1.35, 2.05, 5.85, 6.87))
	else:
		_show_narration(NIGHT_SECOND_LINE, _envelope(time, 8.23, 9.02, 11.75, 13.08))
	var opening := 1.0 - smoothstep(0.08, 1.38, time)
	var closing := smoothstep(FADE_TO_BLACK, BLACK_HOLD, time)
	_veil.color = Color(VEIL_COLOR.lerp(Color.BLACK, closing), maxf(opening, closing))
	if not include_aftermath and time >= FADE_TO_BLACK:
		closing_veil_changed.emit(closing)


func _present_ruin(time: float) -> void:
	_stage.present_ruins(time, RUIN_FADE_START * RUIN_SHOT.DURATION)
	var progress := clampf(time / RUIN_SHOT.DURATION, 0.0, 1.0)
	_show_narration("百年后 · 瓦解的王国", _envelope(progress, 0.071, 0.1125, 0.255, 0.31))
	var opening := 1.0 - smoothstep(0.006, 0.091, progress)
	var closing := smoothstep(RUIN_FADE_START, 1.0, progress)
	_veil.color = Color(Color.BLACK, maxf(opening, closing))
	closing_veil_changed.emit(closing)


func _present_embers(time: float) -> void:
	_present_cues(EMBER_CUES, time)
	_stage.present_embers(maxf(0.0, time), _subtitle.modulate.a)
	var opening := 1.0 - smoothstep(0.0, 1.55, time)
	var closing := smoothstep(EMBER_SHOT.DURATION - 1.31, EMBER_SHOT.DURATION - 0.30, time)
	var opacity := maxf(opening, closing)
	_veil.color = Color(Color.BLACK, opacity)
	closing_veil_changed.emit(opacity)


func _present_firebearer(time: float) -> void:
	_present_cues(FIREBEARER_CUES, time + FIREBEARER_SHOT.DIALOGUE_START)
	_stage.present_firebearer(time, _subtitle.modulate.a)
	var opening := 1.0 - smoothstep(0.0, 0.64, time)
	var closing := smoothstep(FIREBEARER_SHOT.DURATION - 0.90, FIREBEARER_SHOT.DURATION - 0.18, time)
	var cut: float = _stage.cut_veil(time)
	_veil.color = Color(Color.BLACK, maxf(maxf(opening, cut), closing))
	closing_veil_changed.emit(maxf(opening, closing))


func _present_journey(time: float) -> void:
	_stage.present_journey(time)
	_subtitle.modulate.a = 0.0
	_narration.modulate.a = 0.0
	var opening := 1.0 - smoothstep(0.0, 0.74, time)
	var closing := smoothstep(JOURNEY_SHOT.DURATION - 1.05, JOURNEY_SHOT.DURATION - 0.14, time)
	var opacity := maxf(opening, closing)
	_veil.color = Color(Color.BLACK, opacity)
	closing_veil_changed.emit(opacity)


func _present_cues(cues: Array, time: float) -> void:
	var cue: Dictionary = cues[0]
	for candidate: Dictionary in cues:
		if time < candidate.subtitle.x:
			break
		cue = candidate
	var subtitle_times: Vector4 = cue.subtitle
	var alpha := _envelope(time, subtitle_times.x, subtitle_times.y, subtitle_times.z, subtitle_times.w)
	var speaker: String = cue.get("speaker", "")
	if speaker.is_empty():
		_show_narration(cue.text, alpha)
	else:
		_show_dialogue(speaker, cue.text, alpha)


func _envelope(time: float, start: float, full: float, fade: float, end: float) -> float:
	return smoothstep(start, full, time) * (1.0 - smoothstep(fade, end, time))
