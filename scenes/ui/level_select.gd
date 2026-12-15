extends Control
## Reads history without changing campaign rules or save data.
const ENTRY = preload("res://scenes/ui/treasure_map_entry.gd")
const LANDMARKS := ["旧王城遗迹", "星煤矿井", "潮汐工坊", "日晷观测站", "沉没王城 · 无光之王", "深渊兵工厂 · 吞光夜炉", "夜之层 · 晦"]
const CAPTIONS := ["旧王城遗迹", "星煤矿井", "潮汐工坊", "日晷观测站", "沉没王城\n无光之王", "深渊兵工厂\n吞光夜炉", "夜之层 · 晦"]
const REGION_CENTERS := [Vector2(.20,.22),Vector2(.49,.135),Vector2(.79,.25),Vector2(.80,.535),Vector2(.50,.43),Vector2(.20,.56),Vector2(.48,.79)]
const ENTRY_CENTERS := [Vector2(.20,.35),Vector2(.49,.215),Vector2(.79,.34),Vector2(.80,.68),Vector2(.56,.572),Vector2(.17,.66),Vector2(.48,.895)]
const ART_RECTS := [Vector4(.20,.20,.185,.155),Vector4(.49,.13,.15,.12),Vector4(.79,.245,.16,.115),Vector4(.80,.53,.17,.14),Vector4(.50,.43,.18,.15),Vector4(.20,.56,.14,.115),Vector4(.48,.79,.23,.15)]
const CLEAR_RECTS := [Vector4(.20,.25,.185,.19),Vector4(.49,.17,.145,.145),Vector4(.79,.28,.16,.14),Vector4(.80,.575,.17,.19),Vector4(.49,.48,.18,.20),Vector4(.19,.605,.15,.185),Vector4(.48,.81,.23,.18)]
# Animation memory is cosmetic and never written to the campaign file.
static var _seen_by_save: Dictionary = {}
signal back_requested
signal preview_requested
signal palace_preview_requested
signal level_selected(level_id: StringName)
@onready var start_button: Button = %BackButton
@onready var status_label: Label = %StatusLabel
@onready var _paper: TextureRect = %Map
@onready var _fog: ColorRect = %Fog
@onready var _entries: Control = %Entries
var _levels: Array[Dictionary] = []
var _progress: RefCounted
var _buttons: Dictionary = {}
var _revealed := PackedFloat32Array([1,0,0,0,0,0,0])
var _reveal_tweens: Dictionary = {}
var _save_key := ""
var _routes: Control

func _ready() -> void:
	_routes=preload("res://scenes/ui/treasure_map_routes.gd").new()
	_paper.add_child(_routes)
	_paper.material=_paper.material.duplicate()
	_paper.material.set_shader_parameter("centers",PackedVector2Array(REGION_CENTERS))
	_paper.material.set_shader_parameter("regions",PackedVector4Array(ART_RECTS))
	_fog.material = _fog.material.duplicate()
	_fog.material.set_shader_parameter("centers", PackedVector2Array(REGION_CENTERS))
	_fog.material.set_shader_parameter("clear_rects", PackedVector4Array(CLEAR_RECTS))
	_sync_fog()
	%PreviewButton.pressed.connect(func() -> void: preview_requested.emit())
	%PalacePreviewButton.pressed.connect(func() -> void: palace_preview_requested.emit())
	start_button.pressed.connect(func() -> void: back_requested.emit())
	visibility_changed.connect(_on_visibility_changed)
	resized.connect(_layout_map)
	for button: Button in [start_button, %PreviewButton, %PalacePreviewButton]:
		for state: String in ["normal","hover","pressed","disabled","focus"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		button.add_theme_color_override("font_color", Color("c9af7c"))
		button.add_theme_color_override("font_hover_color", Color("f2ddb0"))
		button.add_theme_color_override("font_focus_color", Color("f2ddb0"))
	_layout_map()

func configure(levels: Array[Dictionary], progress: RefCounted) -> void:
	for tween: Tween in _reveal_tweens.values():
		tween.kill()
	_reveal_tweens.clear()
	_levels = levels.duplicate()
	_progress = progress
	_save_key = ProjectSettings.globalize_path(progress.path).simplify_path()
	for child in _entries.get_children():
		_entries.remove_child(child)
		child.queue_free()
	_buttons.clear()
	_revealed = PackedFloat32Array([1,0,0,0,0,0,0])
	if not _seen_by_save.has(_save_key):
		var baseline: Array = [0]
		for i in mini(_levels.size(),LANDMARKS.size()):
			if _is_region_known(i):
				baseline.append(i)
		_seen_by_save[_save_key] = baseline
	for i: int in _seen_by_save[_save_key]:
		_revealed[i] = 1.0
	for i in mini(_levels.size(),LANDMARKS.size()):
		var level: Dictionary = _levels[i]
		var button := ENTRY.new()
		button.name = String(level.id).to_pascal_case() + "Button"
		button.pressed.connect(_on_level_pressed.bind(level.id))
		_entries.add_child(button)
		_buttons[level.id] = button
	_sync_fog()
	_layout_map()
	refresh_progress()

func refresh_progress() -> void:
	if _progress == null:
		return
	for i in mini(_levels.size(),LANDMARKS.size()):
		var id: StringName = _levels[i].id
		var button: Button = _buttons[id]
		button.disabled = not _progress.is_unlocked(id)
		button.completed = _progress.is_completed(id)
		var known := _is_region_known(i)
		if known and _revealed[i] < 1.0 and not _reveal_tweens.has(i) and is_visible_in_tree():
			var tween := create_tween()
			_reveal_tweens[i] = tween
			tween.tween_method(_set_region_reveal.bind(i),float(_revealed[i]),1.0,2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tween.tween_callback(_remember_region.bind(i))
	_update_labels()
	status_label.text = _progress.message

func _is_region_known(index: int) -> bool:
	var id: StringName = _levels[index].id
	return _progress.is_unlocked(id) or _progress.has_played(id) or _progress.is_completed(id)

func _set_region_reveal(value: float, index: int) -> void:
	_revealed[index] = value
	_sync_fog()
	_update_labels()

func _remember_region(index: int) -> void:
	if index not in _seen_by_save[_save_key]:
		_seen_by_save[_save_key].append(index)
	_reveal_tweens.erase(index)

func _sync_fog() -> void:
	_fog.material.set_shader_parameter("revealed",_revealed)
	_paper.material.set_shader_parameter("revealed",_revealed)
	if _routes!=null: _routes.set_reveal(_revealed)

func _update_labels() -> void:
	for i in mini(_levels.size(),LANDMARKS.size()):
		var button: Button = _buttons[_levels[i].id]
		button.exploration = _revealed[i]
		button.add_theme_color_override("font_color",Color("b3a17f").lerp(Color("3e2c1c"),_revealed[i]))
		button.text = CAPTIONS[i] if _revealed[i] > .55 else ""
		button.visible = _revealed[i] > .55
		button.tooltip_text = LANDMARKS[i] if _revealed[i] > .55 else "迷雾中的入口"
		button.queue_redraw()

func _layout_map() -> void:
	if not is_node_ready():
		return
	var available := Vector2(maxf(200,size.x-32),maxf(150,size.y-108))
	var paper_size := Vector2(minf(available.x,available.y*1.5),minf(available.y,available.x/1.5))
	_paper.position = Vector2((size.x-paper_size.x)*.5,(available.y-paper_size.y)*.5+12)
	_paper.size = paper_size
	_fog.position = _paper.position
	_fog.size = paper_size
	_entries.position = _paper.position
	_entries.size = paper_size
	%TitleLabel.position = _paper.position + paper_size*Vector2(.68,.91)
	%TitleLabel.add_theme_font_size_override("font_size",clampi(int(paper_size.x*.029),8,36))
	%TitleLabel.reset_size()
	for i in mini(_levels.size(),LANDMARKS.size()):
		var button: Button = _buttons[_levels[i].id]
		var font_size:=clampi(int(paper_size.x*.019),8,23)
		button.add_theme_font_size_override("font_size",font_size)
		button.marker_height=maxf(12.,font_size*1.05)
		for state: String in ["normal","hover","pressed","disabled","focus"]:
			var empty:=StyleBoxEmpty.new()
			empty.content_margin_top=button.marker_height+2
			button.add_theme_stylebox_override(state,empty)
		var font:=button.get_theme_font("font")
		var text_size:=font.get_multiline_string_size(CAPTIONS[i],HORIZONTAL_ALIGNMENT_CENTER,-1,font_size)
		button.size=Vector2(paper_size.x*.21,maxf(paper_size.y*.08,text_size.y+button.marker_height+2))
		button.position=paper_size*ENTRY_CENTERS[i]-Vector2(button.size.x*.5,button.marker_height*.5)
	var small := size.x < 600
	%Actions.add_theme_constant_override("separation", 12 if small else 32)
	%PreviewButton.text = "试玩观测站" if small else "独立试玩 · 日晷观测站"
	%PalacePreviewButton.text = "体验沉没王城" if small else "体验第五关 · 沉没王城"
	for button: Button in [start_button, %PreviewButton, %PalacePreviewButton]:
		button.add_theme_font_size_override("font_size",14 if small else 19)

func get_level_button(level_id: StringName) -> Button:
	return _buttons.get(level_id)

func show_menu() -> void:
	show()
	refresh_progress()
	_focus_action()

func show_status(message: String) -> void:
	status_label.text = message

func _on_level_pressed(level_id: StringName) -> void:
	if _progress != null and _progress.is_unlocked(level_id):
		level_selected.emit(level_id)

func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		refresh_progress()
		_focus_action()

func _focus_action() -> void:
	if is_node_ready() and is_visible_in_tree():
		var target: Button = start_button
		if _progress != null:
			var recent: StringName = _progress.get_last_played_level()
			if _buttons.has(recent):
				target = _buttons[recent]
			elif not _levels.is_empty():
				target = _buttons[_levels[0].id]
		_safe_focus.call_deferred(target)

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		back_requested.emit()

func _safe_focus(button: Button) -> void:
	if is_instance_valid(button) and button.is_inside_tree() and button.is_visible_in_tree() and not button.disabled:
		button.grab_focus()
