extends Control
signal closed
const REFERENCE = preload("res://scenes/tutorial/control_reference.gd")
var _card: PanelContainer
var _scroll: ScrollContainer
var _close: Button
var _level_reference: VBoxContainer
var _route_title: Label
var _route_body: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.025, 0.03, 0.025, 0.98)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	_card = PanelContainer.new()
	_card.name = "GuidePanel"
	add_child(_card)
	var padding := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		padding.add_theme_constant_override("margin_" + edge, 24)
	_card.add_child(padding)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	padding.add_child(content)
	var title := Label.new()
	title.text = "操作指南"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color("ddc58e"))
	content.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "随时查阅全部操作，按自己的节奏探索遗迹。"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 15)
	content.add_child(subtitle)
	content.add_child(HSeparator.new())
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(_scroll)
	var rows := VBoxContainer.new()
	rows.name = "Bindings"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 4)
	_scroll.add_child(rows)
	var replay := Button.new()
	replay.name = "RestartGuidance"
	replay.text = "重新开启行旅指引"
	replay.tooltip_text = "重置教学记录，在旧王城重新学习。保留剧情与关卡进度。"
	rows.add_child(replay)
	var dismiss := Button.new()
	dismiss.name = "DismissGuidance"
	dismiss.text = "关闭行旅提醒"
	rows.add_child(dismiss)
	dismiss.pressed.connect(func():
		var guide := get_tree().get_first_node_in_group("tutorial_guides")
		var profile = preload("res://scripts/integration/player_profile.gd")
		profile.ensure_loaded()
		var saved: bool = guide.skip() if guide else profile.save_tutorial(profile.tutorial_lessons.duplicate(), true)
		dismiss.text = "已关闭行旅提醒" if saved else "未能保存，请重试"
		replay.text = "重新开启行旅指引")
	replay.pressed.connect(func():
		var profile = preload("res://scripts/integration/player_profile.gd")
		if profile.save_tutorial([], false):
			get_tree().call_group("tutorial_guides", "restart")
			replay.text = "已开启 · 返回旧王城后继续"
			dismiss.text = "关闭行旅提醒"
		else:
			replay.text = "未能保存，请重试")
	# 地图可选的只读路线说明与按键表共用滚动区、关闭按钮和暂停宿主。
	_level_reference = VBoxContainer.new()
	_level_reference.name = "LevelReference"
	_level_reference.hide()
	rows.add_child(_level_reference)
	_route_title = Label.new()
	_route_title.add_theme_font_size_override("font_size", 20)
	_route_title.add_theme_color_override("font_color", Color("d4bc84"))
	_level_reference.add_child(_route_title)
	_route_body = Label.new()
	_route_body.name = "RouteBody"
	_route_body.add_theme_font_size_override("font_size", 15)
	_route_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_level_reference.add_child(_route_body)
	_level_reference.add_child(HSeparator.new())
	for entry in REFERENCE.GUIDE:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		rows.add_child(row)
		var key := REFERENCE.keycap(entry[0], 18)
		key.custom_minimum_size = Vector2(245, 40)
		row.add_child(key)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		words.add_theme_constant_override("separation", 1)
		row.add_child(words)
		var label := Label.new()
		label.text = entry[1]
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_color_override("font_color", Color("d4bc84"))
		words.add_child(label)
		var detail := Label.new()
		detail.text = REFERENCE.Keys.text(entry[2])
		detail.add_theme_font_size_override("font_size", 13)
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(detail)
	_close = Button.new()
	_close.name = "CloseGuideButton"
	_close.text = "返回设置"
	_close.custom_minimum_size.y = 44
	_close.pressed.connect(close_guide)
	content.add_child(_close)
	get_viewport().size_changed.connect(_layout)
	_layout()

func _layout() -> void:
	var viewport := get_viewport_rect().size
	var dimensions := Vector2(minf(820.0, viewport.x - 48.0), minf(680.0, viewport.y - 48.0))
	_scroll.custom_minimum_size.y = maxf(100.0, dimensions.y - 220.0)
	_card.size = dimensions
	_card.position = (viewport - dimensions) * 0.5

func open_guide(back_label: String = "返回设置") -> void:
	_close.text = back_label
	show()
	_scroll.scroll_vertical = 0
	_safe_focus.call_deferred(_close)

## 只配置额外说明，不操纵游戏状态或新增独立输入处理器。
func set_level_reference(reference: Dictionary) -> void:
	_route_title.text = reference.get("title", "")
	_route_body.text = REFERENCE.Keys.text(reference.get("body", ""))
	_level_reference.visible = not _route_body.text.is_empty()

func close_guide() -> void:
	hide()
	closed.emit()


func _safe_focus(control: Control) -> void:
	if is_instance_valid(control) and control.is_inside_tree() and control.is_visible_in_tree():
		control.grab_focus()
