extends Control

signal playback_started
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
const LOADING_SCREEN := preload("res://scenes/ui/loading_screen.gd")
const KINGDOM_DURATION := KINGDOM_SHOT.SHOT_DURATION
const NIGHT_DURATION := 14.35
const FADE_TO_BLACK := 11.85
const BLACK_HOLD := 13.48
const RUIN_CAMERA_STOP := 0.917
const CROSSFADE_DURATION := 0.42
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
@onready var _previous_frame: TextureRect = %PreviousFrame
var _stage: Node3D
var _viewport: SubViewport
var _mounted_scene: PackedScene
var _camera_shot: StringName
var _crossfade: Tween
var _prepared_viewports := {}
var _started_at := 0
var _elapsed := 0.0
var _grade:=ShaderMaterial.new()
var _cut_seconds:=CROSSFADE_DURATION


func _ready() -> void:
	var shade:=ColorRect.new()
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_grade.shader=preload("res://scenes/cinematics/opening_frame.gdshader")
	shade.material=_grade
	_frame.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.move_child(shade,_subtitle.get_index())
	for label: Label in [_subtitle,_narration]:
		label.add_theme_constant_override("outline_size",3)
		label.add_theme_constant_override("shadow_offset_y",2)
		label.add_theme_color_override("font_shadow_color",Color(0,0,0,.75))
	_subtitle.add_theme_color_override("font_color",Color("ffdfaa"))
	_frame.resized.connect(_size_subtitle)
	_size_subtitle()
	if DisplayServer.get_name() != "headless":
		set_process(false)
		await _prepare_stages()
	_mount_stage(KINGDOM_STAGE if start_with_kingdom else NIGHT_STAGE)
	_present()
	_started_at = Time.get_ticks_msec()
	set_process(true)
	playback_started.emit()


func _process(_delta: float) -> void:
	var duration := _firebearer_end() + JOURNEY_SHOT.DURATION if include_aftermath else _night_end()
	_elapsed = minf((Time.get_ticks_msec() - _started_at) * 0.001, duration)
	_present()
	if _elapsed >= duration:
		set_process(false)
		finished.emit()


func _size_subtitle() -> void:
	var font_size := clampi(roundi(_frame.size.x * 0.022), 12, 40)
	_subtitle.add_theme_font_size_override("font_size", font_size)
	_narration.add_theme_font_size_override("font_size", roundi(font_size*.94))


func _show_narration(text: String, alpha: float) -> void:
	_narration.text = text
	_narration.modulate.a = alpha
	_subtitle.modulate.a = 0.0


func _show_dialogue(speaker: String, text: String, alpha: float) -> void:
	_subtitle.text = speaker + "：" + text
	_subtitle.modulate.a = alpha
	_narration.modulate.a = 0.0


func _present() -> void:
	_present_frame()
	_grade.set_shader_parameter("narration",_narration.modulate.a)
	_grade.set_shader_parameter("dialogue",_subtitle.modulate.a)
	var warm:=1. if _mounted_scene==KINGDOM_STAGE or _camera_shot in [&"hearth",&"handover"] else .12
	_grade.set_shader_parameter("warmth",warm)

func _present_frame() -> void:
	_veil.color = Color(VEIL_COLOR, 1.0 - smoothstep(0.0, 0.65, _elapsed))
	if start_with_kingdom and _elapsed < KINGDOM_DURATION:
		_switch_stage(KINGDOM_STAGE)
		_present_kingdom()
	elif include_aftermath and _elapsed >= _firebearer_end():
		_switch_stage(FIREBEARER_STAGE, &"journey")
		_present_journey(_elapsed - _firebearer_end())
	elif include_aftermath and _elapsed >= _ember_end():
		_present_firebearer(_elapsed - _ember_end())
	elif include_aftermath and _elapsed >= _ember_start():
		_switch_stage(EMBER_STAGE)
		_present_embers(_elapsed - _ember_start())
	elif include_aftermath and _elapsed >= _night_end():
		_switch_stage(RUIN_STAGE)
		_present_ruin(_elapsed - _night_end())
	else:
		_switch_stage(NIGHT_STAGE)
		_present_night(_elapsed - KINGDOM_DURATION if start_with_kingdom else _elapsed)


func _night_end() -> float:
	return (KINGDOM_DURATION if start_with_kingdom else 0.0) + NIGHT_DURATION


func _ember_start() -> float:
	return _night_end() + RUIN_SHOT.DURATION


func _ember_end() -> float:
	return _ember_start() + EMBER_SHOT.DURATION


func _firebearer_end() -> float:
	return _ember_end() + FIREBEARER_SHOT.DURATION


func _switch_stage(scene: PackedScene, camera_shot: StringName = &"") -> void:
	if scene == _mounted_scene and camera_shot == _camera_shot:
		return
	var started := Time.get_ticks_msec()
	_cut_seconds=.74 if scene==RUIN_STAGE or scene==EMBER_STAGE else CROSSFADE_DURATION
	if camera_shot==&"handover": _cut_seconds=.21
	if camera_shot==&"journey": _cut_seconds=.32
	_hold_previous_frame()
	if scene != _mounted_scene:
		_mount_stage(scene)
	_camera_shot = camera_shot
	_started_at += Time.get_ticks_msec() - started


## The snapshot remains valid after its original SubViewport is released.
func capture_frame() -> ImageTexture:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(_viewport):
		return null
	var frame := _viewport.get_texture().get_image()
	if frame == null or frame.is_empty():
		return null
	return ImageTexture.create_from_image(frame)


func _hold_previous_frame() -> void:
	var frame := capture_frame()
	if frame == null:
		return
	if _crossfade != null:
		_crossfade.kill()
	_previous_frame.texture = frame
	_previous_frame.modulate.a = 1.0
	_previous_frame.show()
	# 下一幕刚重建视口时先保留上一帧，等新视口真正画好才开始叠化。
	if not RenderingServer.frame_post_draw.is_connected(_dissolve_previous_frame):
		RenderingServer.frame_post_draw.connect(_dissolve_previous_frame, CONNECT_ONE_SHOT)


func _dissolve_previous_frame() -> void:
	_crossfade = create_tween().set_trans(Tween.TRANS_SINE)
	_crossfade.tween_property(_previous_frame, "modulate:a", 0.0, _cut_seconds)
	_crossfade.tween_callback(_release_previous_frame)


func _release_previous_frame() -> void:
	_previous_frame.hide()
	_previous_frame.texture = null
	_crossfade = null


func _prepare_stages() -> void:
	var scenes: Array[PackedScene] = [NIGHT_STAGE]
	if start_with_kingdom:
		scenes.push_front(KINGDOM_STAGE)
	if include_aftermath:
		scenes.append_array([RUIN_STAGE, EMBER_STAGE, FIREBEARER_STAGE])
	var loading := LOADING_SCREEN.new()
	add_child(loading)
	loading.status.text = "正在准备序章"
	await loading.present()
	for index in scenes.size():
		var scene := scenes[index]
		var viewport := _create_stage_viewport(scene)
		viewport.size = Vector2i(480, 270)
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(viewport)
		# 在加载页后完成首次渲染，避免播放途中初始化场景和编译着色器。
		await loading.present()
		await loading.present()
		if scene == FIREBEARER_STAGE:
			viewport.get_child(0).present_journey(0.0)
			await loading.present()
			await loading.present()
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_prepared_viewports[scene] = viewport
		loading.set_progress(float(index + 1) / scenes.size())
	await loading.present()
	loading.queue_free()


func _create_stage_viewport(scene: PackedScene) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.handle_input_locally = false
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.add_child(scene.instantiate())
	return viewport


func _mount_stage(scene: PackedScene) -> void:
	if _viewport != null:
		_display.remove_child(_viewport)
		_viewport.queue_free()
	_viewport = _prepared_viewports.get(scene) as SubViewport
	if _viewport == null:
		_viewport = _create_stage_viewport(scene)
		_display.add_child(_viewport)
	else:
		_prepared_viewports.erase(scene)
		_viewport.reparent(_display)
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_stage = _viewport.get_child(0)
	_mounted_scene = scene


func _present_kingdom() -> void:
	_stage.present_kingdom(_elapsed)
	if _elapsed < KINGDOM_SHOT.SECOND_LINE_START:
		_show_narration(KINGDOM_FIRST_LINE, _envelope(_elapsed, 1.15, 1.95, 4.55, 5.35))
	else:
		_show_narration(KINGDOM_SECOND_LINE, _envelope(_elapsed, KINGDOM_SHOT.SECOND_LINE_START, 6.45,
			KINGDOM_DURATION - 1.85, KINGDOM_DURATION - 0.95))


func _present_night(time: float) -> void:
	_stage.present_night(time, time)
	if time < 8.23:
		_show_narration(NIGHT_FIRST_LINE, _envelope(time, 1.35, 2.05, 5.85, 6.87))
	else:
		_show_narration(NIGHT_SECOND_LINE, _envelope(time, 8.23, 9.02, 11.75, 13.08))
	if not include_aftermath and time >= FADE_TO_BLACK:
		var closing := smoothstep(FADE_TO_BLACK, BLACK_HOLD, time)
		_veil.color = Color(VEIL_COLOR.lerp(Color.BLACK, closing), closing)
		closing_veil_changed.emit(closing)


func _present_ruin(time: float) -> void:
	_stage.present_ruins(time, RUIN_CAMERA_STOP * RUIN_SHOT.DURATION)
	var progress := clampf(time / RUIN_SHOT.DURATION, 0.0, 1.0)
	_show_narration("百年后 · 瓦解的王国", _envelope(progress, 0.071, 0.1125, 0.255, 0.31))


func _present_embers(time: float) -> void:
	_present_cues(EMBER_CUES, time)
	_stage.present_embers(maxf(0.0, time), 0.0)


func _present_firebearer(time: float) -> void:
	var scene_time := time + FIREBEARER_SHOT.DIALOGUE_START
	var shot:=&"hearth" if scene_time<FIREBEARER_SHOT.HANDOFF_CUT else &"handover"
	if scene_time>=FIREBEARER_SHOT.DEPARTURE_CUT: shot=&"departure"
	_switch_stage(FIREBEARER_STAGE, shot)
	_present_cues(FIREBEARER_CUES, scene_time)
	_stage.present_firebearer(time, _subtitle.modulate.a)


func _present_journey(time: float) -> void:
	_stage.present_journey(time)
	_subtitle.modulate.a = 0.0
	_narration.modulate.a = 0.0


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
		if time<FIREBEARER_SHOT.HANDOFF_CUT:
			alpha*=smoothstep(FIREBEARER_SHOT.DIALOGUE_START,FIREBEARER_SHOT.DIALOGUE_START+.42,time)
		_show_dialogue(speaker, cue.text, alpha)


func _envelope(time: float, start: float, full: float, fade: float, end: float) -> float:
	return smoothstep(start, full, time) * (1.0 - smoothstep(fade, end, time))
