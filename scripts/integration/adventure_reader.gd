extends CanvasLayer
const ControlKeys = preload("res://scripts/integration/game_controls.gd")
## 世界交互和暂停归关卡管理。这里仅保存读物、纸背以及返回位置。

signal closed
signal record_read(id: String)

const FONT_PAPER := preload("res://scenes/ui/hand_paper_font.tres")
const FONT_LEDGER := preload("res://scenes/ui/hand_ledger_font.tres")
const FONT_STONE := preload("res://scenes/ui/hand_stone_font.tres")
const FONT_METAL := preload("res://scenes/ui/hand_metal_font.tres")
const FONT := FONT_PAPER
const SURFACE := preload("res://assets/shaders/adventure_record_surface.gdshader")
const ROUTE_SKETCH := preload("res://scripts/integration/adventure_route_sketch.gd")
const ERASURE := preload("res://scripts/integration/record_erasure.gd")
const CHAPTERS := ["旧王城", "深矿", "潮汐工坊", "日晷观测站", "沉没王城", "深渊兵工厂", "夜之层"]
# 材质名、基色、磨损色、正文墨色和题签色。墨色与整页纹理保持对比。
const STOCK := [
	["纸页", "#f0e2c3", "#bc9869", "#30251d", "#794522"],
	["木牌", "#624229", "#30281f", "#fff0d6", "#efd097"],
	["石刻", "#434b49", "#263637", "#faf4dd", "#e3d398"],
	["铜铭", "#324a45", "#99683d", "#fff2d7", "#fbd18e"],
	["玻璃底片", "#173744", "#577f85", "#eef9f3", "#a2dfd5"],
]

var _veil: ColorRect
var _sheet: ColorRect
var _material := ShaderMaterial.new()
var _margin: MarginContainer
var _content: VBoxContainer
var _heading: Label
var _tag: Label
var _rule: ColorRect
var _scroll: ScrollContainer
var _column: VBoxContainer
var _footer: Button
var required_read := false
var _confirm_delay := 0.0
var _index_button: Button
var _seal: Control
var _erasure: Control
var _previous_focus: WeakRef
var _entries: Array = []
var _in_journal := false
var _on_index := false
var _selected_id := ""
var _index_scroll := 0
var _page_text := ""
var _has_sketch := false
var _from_victory := false
var _stock := 0
var _ink := Color.BLACK
var _accent := Color.BLACK


func _ready() -> void:
	layer = 105
	process_mode = Node.PROCESS_MODE_ALWAYS
	_veil = ColorRect.new()
	_veil.color = Color("#0c1215c7")
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet = ColorRect.new()
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet.material = _material
	_material.shader = SURFACE
	_veil.add_child(_sheet)
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_seal = Control.new()
	_seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(_seal)
	_seal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_seal.draw.connect(_draw_imprint)
	_margin = MarginContainer.new()
	_sheet.add_child(_margin)
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 9)
	_margin.add_child(_content)
	_tag = _label("", 14)
	_content.add_child(_tag)
	_heading = _label("", 32)
	_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(_heading)
	_rule = ColorRect.new()
	_rule.custom_minimum_size.y = 1
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(_rule)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	_content.add_child(_scroll)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 7)
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_column)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	_content.add_child(actions)
	_index_button = Button.new()
	_index_button.text = "纸背总目"
	_index_button.hide()
	_index_button.pressed.connect(_show_index)
	actions.add_child(_index_button)
	_footer = Button.new()
	_footer.pressed.connect(_back)
	_footer.size_flags_horizontal = Control.SIZE_SHRINK_END
	actions.add_child(_footer)
	get_viewport().size_changed.connect(_resize)
	_resize()
	_veil.hide()


func is_open() -> bool:
	return is_instance_valid(_veil) and _veil.visible


func open_record(kind: String, title: String, body: String, show_material_label := true, visual: Dictionary = {}) -> void:
	_begin()
	_in_journal = false
	_from_victory = false
	_display(kind, title, body, show_material_label, visual)


func open_journal(entries: Array, initial_id: String = "") -> void:
	_begin()
	_entries = entries.duplicate(true)
	_in_journal = true
	_from_victory = not initial_id.is_empty()
	_selected_id = ""
	_index_scroll = 0
	_show_index()
	if not initial_id.is_empty():
		for entry: Dictionary in _entries:
			if entry.get("id") == initial_id:
				_select(entry)
				break


func require_confirmation() -> void:
	required_read = true
	_confirm_delay = 0.4
	_footer.text = "读完继续   " + ControlKeys.key("interact")
	set_process(true)

func _more_below() -> bool:
	var bar := _scroll.get_v_scroll_bar()
	return bar.value + bar.page < bar.max_value - 2.0

func _process(delta: float) -> void:
	if not required_read:
		set_process(false)
		return
	_confirm_delay = maxf(0.0, _confirm_delay - delta)
	_footer.text = "下一页   " + ControlKeys.key("interact") if _more_below() else "读完继续   " + ControlKeys.key("interact")

func close() -> void:
	if not is_open():
		return
	if required_read:
		if _confirm_delay > 0.0: return
		if _more_below():
			_scroll.scroll_vertical += maxi(28, int(_scroll.size.y) - 26)
			_confirm_delay = 0.25
			return
		required_read = false
	_veil.hide()
	_entries.clear()
	if _previous_focus != null:
		var control: Control = _previous_focus.get_ref() as Control
		if is_instance_valid(control) and control.is_visible_in_tree():
			control.grab_focus()
	_previous_focus = null
	closed.emit()


func _begin() -> void:
	if not is_open():
		var focus := get_viewport().gui_get_focus_owner()
		_previous_focus = weakref(focus) if focus != null else null
		_veil.show()


func _resize() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var width := minf(640, viewport_size.x - 24)
	var inset := 36 if width >= 460 else 20
	var height := 442.0
	if not _on_index and not _page_text.is_empty():
		var body_height := _font_for_stock(_stock).get_multiline_string_size(_page_text, HORIZONTAL_ALIGNMENT_LEFT, maxf(30, width - inset * 2 - 18), 20).y
		height = clampf(body_height * 1.3 + 176 + (180 if _has_sketch else 0), 285, 480)
	var area := Vector2(width, minf(height, viewport_size.y - 24))
	_sheet.offset_left = -area.x * 0.5
	_sheet.offset_top = -area.y * 0.5
	_sheet.offset_right = area.x * 0.5
	_sheet.offset_bottom = area.y * 0.5
	for side in ["left", "right"]:
		_margin.add_theme_constant_override("margin_" + side, inset)
	for side in ["top", "bottom"]:
		_margin.add_theme_constant_override("margin_" + side, 22 if area.y >= 330 else 12)
	_heading.add_theme_font_size_override("font_size", 30 if area.x >= 460 and area.y >= 330 else 22)
	_seal.queue_redraw()


func _font_for_stock(stock: int) -> Font:
	match stock:
		1: return FONT_LEDGER
		2: return FONT_STONE
		3: return FONT_METAL
		4: return FONT_LEDGER
	return FONT_PAPER

func _label(value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font", _font_for_stock(_stock))
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", _ink)
	return label


func _stock_for(kind: String) -> int:
	match kind:
		"wood", "wooden", "board", "木", "木牌", "告示牌": return 1
		"stone", "slate", "石", "石刻", "石碑": return 2
		"metal", "copper", "bronze", "铜", "铜牌", "铜铭": return 3
		"glass", "photo", "photograph", "plate", "玻璃", "底片", "照片": return 4
	return 0


func _prepare(stock: int, title: String, tag: String) -> void:
	if is_instance_valid(_erasure):
		_erasure.queue_free()
		_erasure = null
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	var palette: Array = STOCK[stock]
	_stock = stock
	_material.set_shader_parameter("material_kind", stock)
	_material.set_shader_parameter("base", Color(palette[1]))
	_material.set_shader_parameter("patina", Color(palette[2]))
	_ink = Color(palette[3])
	_accent = Color(palette[4])
	var font := _font_for_stock(stock)
	_heading.add_theme_font_override("font", font)
	_tag.add_theme_font_override("font", font)
	_footer.add_theme_font_override("font", font)
	_index_button.add_theme_font_override("font", font)
	_heading.text = title
	_heading.add_theme_color_override("font_color", _ink)
	_tag.text = tag
	_tag.visible = not tag.is_empty()
	_tag.add_theme_color_override("font_color", _accent)
	_rule.color = Color(_accent, 0.5)
	_style_button(_footer)
	_style_button(_index_button)
	_index_button.visible = _from_victory and not _on_index
	_seal.queue_redraw()
	_scroll.scroll_vertical = 0


func _display(kind: String, title: String, body: String, show_material_label := true, visual: Dictionary = {}) -> void:
	_on_index = false
	_has_sketch = false
	body = ControlKeys.text(body)
	_page_text = body
	_resize()
	var stock := _stock_for(kind)
	var tag := ("纸背拓录  /  " if _in_journal else "") + str(STOCK[stock][0]) if show_material_label else ""
	_prepare(stock, title, tag)
	var prose := _label(body, 20)
	prose.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prose.add_theme_constant_override("line_spacing", 7)
	prose.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(prose)
	if bool(visual.get("erased_first_line", false)):
		_erasure = ERASURE.new()
		_erasure.configure(prose, Color(STOCK[stock][1]), _font_for_stock(stock))
		_erasure.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sheet.add_child(_erasure)
		_erasure.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		prose.resized.connect(_erasure.queue_redraw)
		_scroll.get_v_scroll_bar().value_changed.connect(_erasure.queue_redraw)
	_footer.text = "返回纸背   Esc" if _in_journal else "收起   %s / Esc" % ControlKeys.key("interact")
	if _from_victory:
		_footer.text = "返回结算   Esc"
	_footer.grab_focus()


func _show_index() -> void:
	_on_index = true
	_resize()
	_prepare(0, "拾火者手记", "章节档案")
	_footer.text = "返回结算   Esc" if _from_victory else "合上地图   Esc"
	var selected: Button
	var first: Button
	for level in range(1, CHAPTERS.size() + 1):
		var has_chapter := false
		for entry: Dictionary in _entries:
			if int(entry.get("level", 0)) != level:
				continue
			if not has_chapter:
				var header := _label("卷 %d   ·   %s" % [level, CHAPTERS[level - 1]], 16)
				header.add_theme_color_override("font_color", _accent)
				_column.add_child(header)
				has_chapter = true
			var button := Button.new()
			_style_button(button)
			var mark := str(entry.get("mark", "实测"))
			var glyph := str({"传闻": "┄", "实测": "━", "拓印": "▧"}.get(mark, "━"))
			var read_state := "已读" if entry.get("read", false) else "未读"
			button.text = "%s %s   %s   ·   %s" % [glyph, mark, read_state, entry.get("title", "")]
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			button.pressed.connect(_select.bind(entry))
			_column.add_child(button)
			if first == null:
				first = button
			if str(entry.get("id", "")) == _selected_id:
				selected = button
	if first == null:
		_column.add_child(_label("纸背还是空的。沿途留意刻痕和路牌。", 18))
	var focus_target := selected if selected != null else first
	if focus_target == null:
		focus_target = _footer
	focus_target.grab_focus()
	_scroll.set_deferred("scroll_vertical", _index_scroll)


func _select(entry: Dictionary) -> void:
	_index_scroll = _scroll.scroll_vertical
	_selected_id = str(entry["id"])
	entry["read"] = true
	var visual: Dictionary = entry.get("visual", {})
	_display(str(entry["kind"]), str(entry["title"]), str(entry["body"]), int(entry.get("level", 0)) != 1, visual if visual is Dictionary else {})
	if _selected_id == "return_bay" and entry.get("rooms", []) is Array and not entry.get("rooms", []).is_empty():
		var sketch := ROUTE_SKETCH.new()
		var links: Variant = entry.get("links", [])
		sketch.configure(entry["rooms"], links if links is Array else [])
		_column.add_child(sketch)
		_has_sketch = true
		_resize()
	record_read.emit(_selected_id)


func _style_button(button: Button) -> void:
	button.add_theme_font_override("font", _font_for_stock(_stock))
	button.add_theme_font_size_override("font_size", 17)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, _ink)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(_accent, 0.08)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 5
	normal.content_margin_bottom = 5
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(_accent, 0.20)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.draw_center = false
	focus.set_border_width_all(1)
	focus.border_color = _accent
	button.add_theme_stylebox_override("focus", focus)


# 方位刻度和四角压印属于器物自身，保留正文周围的留白。
func _draw_imprint() -> void:
	var size := _seal.size
	if size.x < 32 or size.y < 16:
		return
	var faint := Color(_accent, 0.46)
	_seal.draw_rect(Rect2(Vector2(6, 6), size - Vector2(12, 12)), faint, false, 1)
	if _stock == 1 or _stock == 3:
		for x in [13.0, size.x - 13.0]:
			for y in [13.0, size.y - 13.0]:
				var nail := Vector2(x, y)
				_seal.draw_circle(nail, 3.3, Color("#302a23"))
				_seal.draw_arc(nail, 3.3, PI, TAU, 8, faint, 1, true)
				_seal.draw_line(nail + Vector2(-1.4, 1), nail + Vector2(1.4, -1), faint, 1, true)
	elif _stock == 4:
		for i in 4:
			var offset := Vector2(18 + 6 * i, size.y - 13)
			_seal.draw_rect(Rect2(offset, Vector2(3, 4)), faint)
	elif _stock == 2:
		var crack := PackedVector2Array([Vector2.ZERO, Vector2(17, 11), Vector2(23, 10), Vector2(30, 15)])
		_seal.draw_polyline(crack, faint, 1, true)
	var center := Vector2(size.x - (51 if size.x >= 460 else 32), 28)
	_seal.draw_arc(center, 10, 0, TAU, 48, faint, 1, true)
	_seal.draw_line(center + Vector2(-16, 0), center + Vector2(16, 0), faint, 1, true)
	_seal.draw_line(center + Vector2(0, -14), center + Vector2(0, 14), faint, 1, true)
	_seal.draw_colored_polygon(PackedVector2Array([center + Vector2(7, -9), center + Vector2(2, 2), center + Vector2(-2, -2)]), _accent)
	_seal.draw_polyline(PackedVector2Array([center + Vector2(-7, 9), center + Vector2(2, 2), center + Vector2(-2, -2), center + Vector2(-7, 9)]), faint, 1, true)


func _back() -> void:
	if _in_journal and not _on_index and not _from_victory:
		_show_index()
	else:
		close()


func _input(event: InputEvent) -> void:
	if not is_open():
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.keycode == KEY_ESCAPE or key.physical_keycode == KEY_ESCAPE or ControlKeys.matches(key,"interact") or (not required_read and ControlKeys.matches(key,"open_journal")):
			get_viewport().set_input_as_handled()
			if required_read and (key.keycode == KEY_ESCAPE or key.physical_keycode == KEY_ESCAPE): return
			if key.pressed and not key.echo:
				_back()
		elif not _on_index and key.keycode in [KEY_UP, KEY_DOWN, KEY_PAGEUP, KEY_PAGEDOWN]:
			get_viewport().set_input_as_handled()
			if key.pressed:
				var distance := 28 if key.keycode in [KEY_UP, KEY_DOWN] else maxi(28, int(_scroll.size.y) - 24)
				_scroll.scroll_vertical += distance if key.keycode in [KEY_DOWN, KEY_PAGEDOWN] else -distance
