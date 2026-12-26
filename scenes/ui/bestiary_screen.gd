extends Control
## Collection and detail presentation only. External systems own records, unlocks and persistence.
signal back_requested
signal entry_selected(entry_id: String)
signal refresh_requested
signal discovery_state_changed(entry_id: String, state: int)

const DATA := preload("res://scenes/ui/bestiary_data.gd")
const CARD := preload("res://scenes/ui/bestiary_card.gd")
const ORNAMENT := preload("res://scenes/ui/bestiary_ornament.gd")
const VIEWER := preload("res://scenes/ui/bestiary_model_view.gd")
const FONT := preload("res://scenes/ui/dungeon_font.tres")
const GOLD := Color("c2a66c")
const INK := Color("ddd2b6")
const MUTED := Color("918675")
const STATES := ["未发现", "已发现", "已击败"]
var entries: Array[Dictionary] = DATA.mock_entries()
var selected_id := ""
var selected_category := "全部"
var _provider := Callable()
var _built := false
var _visible_ids: Array[String] = []
var _category_buttons: Array[Button] = []
var cards: Dictionary = {}
var categories: GridContainer
var card_grid: GridContainer
var collection_scroll: ScrollContainer
var empty_label: Label
var model_view: SubViewportContainer
var back_button: Button
var detail_overlay: Control
var detail_back: Button
var detail_scroll: ScrollContainer
var detail_grid: GridContainer
var detail_panels: Array[PanelContainer] = []
var detail_name: Label
var detail_lore: Label
var detail_attributes: Label
var detail_attacks: Label
var detail_weakness: Label
var state_label: Label
var model_caption: Label
var folio: Label
var summary: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 16
	var background := ColorRect.new()
	background.color = Color("101113")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var engraving := ORNAMENT.new()
	add_child(engraving)
	engraving.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var page := _page(self,24)
	var header := HBoxContainer.new()
	page.add_child(header)
	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	_label(heading,"B E S T I A R Y   /   古 堡 异 闻 录",12,GOLD)
	_label(heading,"怪物图鉴 · 藏卡册",30,INK)
	back_button = _button(header,"返回整备  ·  Esc")
	back_button.pressed.connect(func() -> void: back_requested.emit())
	categories = GridContainer.new()
	categories.add_theme_constant_override("h_separation",10)
	page.add_child(categories)
	collection_scroll = ScrollContainer.new()
	collection_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	collection_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	collection_scroll.follow_focus = true
	page.add_child(collection_scroll)
	var shelf := VBoxContainer.new()
	shelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	collection_scroll.add_child(shelf)
	card_grid = GridContainer.new()
	card_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_grid.add_theme_constant_override("h_separation",14)
	card_grid.add_theme_constant_override("v_separation",14)
	shelf.add_child(card_grid)
	empty_label = _label(shelf,"暂无可展示的卡牌",22,MUTED)
	empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var footer := HBoxContainer.new()
	page.add_child(footer)
	summary = _label(footer,"",12,MUTED)
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hint := _label(footer,"点击卡牌查看详情",12,GOLD)
	hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	_build_detail()
	_built = true
	resized.connect(_layout)
	collection_scroll.resized.connect(_layout)
	visibility_changed.connect(_visibility)
	_rebuild_categories()
	_layout()

func _page(parent: Control, padding: int) -> VBoxContainer:
	var margin := MarginContainer.new()
	parent.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,padding)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation",12)
	margin.add_child(page)
	return page

func _build_detail() -> void:
	detail_overlay = Control.new()
	detail_overlay.name = "CardDetails"
	add_child(detail_overlay)
	detail_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.025,0.03,0.035,0.97)
	detail_overlay.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var page := _page(detail_overlay,28)
	var header := HBoxContainer.new()
	page.add_child(header)
	var title := _label(header,"卡牌档案",28,GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_back = _button(header,"返回卡册  ·  Esc")
	detail_back.pressed.connect(close_details)
	detail_scroll = ScrollContainer.new()
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.follow_focus = true
	page.add_child(detail_scroll)
	detail_grid = GridContainer.new()
	detail_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_grid.add_theme_constant_override("h_separation",20)
	detail_grid.add_theme_constant_override("v_separation",16)
	detail_scroll.add_child(detail_grid)
	var study := _detail_panel("形态研究")
	folio = _label(study,"",12,MUTED)
	var stage := Control.new()
	stage.custom_minimum_size.y = 340
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	study.add_child(stage)
	var plate := ORNAMENT.new()
	plate.study_plate = true
	stage.add_child(plate)
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	model_view = VIEWER.new()
	stage.add_child(model_view)
	model_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	model_caption = _label(study,"",24,GOLD)
	model_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(study,"拖动旋转 · 滚轮缩放",12,MUTED)
	var info := _detail_panel("考据与战斗记录")
	state_label = _label(info,"",13,GOLD)
	detail_name = _label(info,"",28,INK)
	_label(info,"背景记述",13,GOLD)
	detail_lore = _label(info,"",16,INK)
	_label(info,"观测属性",13,GOLD)
	detail_attributes = _label(info,"",15,INK)
	_label(info,"攻击方式",13,GOLD)
	detail_attacks = _label(info,"",16,INK)
	_label(info,"弱点与应对",13,GOLD)
	detail_weakness = _label(info,"",16,INK)
	detail_overlay.hide()

func _box(fill: Color, border: Color, padding: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_content_margin_all(padding)
	return style

func _label(parent: Node, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _button(parent: Node, text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 38
	button.add_theme_font_size_override("font_size",14)
	button.add_theme_color_override("font_color",INK)
	button.add_theme_color_override("font_hover_color",Color("f3dfad"))
	button.add_theme_stylebox_override("normal",_box(Color("24231f"),Color("625437"),10))
	button.add_theme_stylebox_override("hover",_box(Color("3b3325"),GOLD,10))
	button.add_theme_stylebox_override("pressed",_box(Color("161714"),GOLD,10))
	button.add_theme_stylebox_override("focus",_box(Color(0,0,0,0),Color("e0c88e"),10))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(button)
	return button

func _detail_panel(title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",_box(Color("1d1c18"),Color("655537"),16))
	detail_grid.add_child(panel)
	detail_panels.append(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	panel.add_child(column)
	_label(column,title,13,GOLD)
	column.add_child(HSeparator.new())
	return column

func _layout() -> void:
	if not _built: return
	card_grid.columns = maxi(1,int((collection_scroll.size.x-14) / 224.0))
	categories.columns = 4
	var narrow := size.x < 850
	detail_grid.columns = 1 if narrow else 2
	for panel in detail_panels: panel.custom_minimum_size.x = 0 if narrow else 350

func _visibility() -> void:
	if not _built or is_visible_in_tree(): return
	_set_details_visible(false)
	var owner := get_viewport().gui_get_focus_owner()
	if owner != null and is_ancestor_of(owner): owner.release_focus()

func show_bestiary() -> void:
	refresh()
	_set_details_visible(false)
	show()
	back_button.grab_focus.call_deferred()
	collection_scroll.set_deferred("scroll_vertical",0)

func _focus_card() -> void:
	if not is_visible_in_tree() or detail_overlay.visible: return
	if cards.has(selected_id) and not cards[selected_id].disabled: cards[selected_id].grab_focus()
	else: back_button.grab_focus()

func close_details() -> void:
	_set_details_visible(false)
	_focus_card.call_deferred()

func _focus_details() -> void:
	if is_visible_in_tree() and detail_overlay.visible: detail_back.grab_focus()

func _set_details_visible(open: bool) -> void:
	detail_overlay.visible = open
	# Covered collection buttons must not receive arrow-key or Tab focus through the sheet.
	var mode := Control.FOCUS_NONE if open else Control.FOCUS_ALL
	back_button.focus_mode = mode
	for button in _category_buttons: button.focus_mode = mode
	for card: Button in cards.values(): card.focus_mode = Control.FOCUS_NONE if card.disabled else mode

## provider() -> {entries: Array[Dictionary], states: Dictionary[id, int]}.
func set_data_provider(provider: Callable) -> void:
	_provider = provider
	if _built: refresh()

func refresh() -> void:
	refresh_requested.emit()
	if not _provider.is_valid(): return
	var snapshot: Variant = _provider.call()
	if not snapshot is Dictionary: return
	if snapshot.get("entries") is Array: set_entries(snapshot.entries)
	if snapshot.get("states") is Dictionary: apply_unlock_snapshot(snapshot.states)

func set_entries(records: Array) -> void:
	var normalized: Array[Dictionary] = []
	var seen := {}
	for value: Variant in records:
		if not value is Dictionary: continue
		var id := str(value.get("id",""))
		if id.is_empty() or seen.has(id): continue
		var record: Dictionary = value.duplicate(true)
		record["id"] = id
		record["category"] = DATA.category_for(record)
		record["state"] = clampi(int(record.get("state",0)),0,2)
		if not record.get("attributes",{}) is Dictionary: record["attributes"] = {}
		if bool(record.get("reserved",false)):
			record = {"id":id,"reserved":true,"model_key":str(record.get("model_key","")),"category":"预留卡位","state":0}
		normalized.append(record)
		seen[id] = true
	entries = normalized
	if _built: _rebuild_categories()

func apply_unlock_snapshot(states: Dictionary) -> void:
	for record in entries:
		if record.get("reserved",false): continue
		if states.has(record.id):
			var state := clampi(int(states[record.id]),0,2)
			if record.state != state:
				record.state = state
				discovery_state_changed.emit(record.id,state)
	if _built: _rebuild_categories()

func set_discovery_state(id: String, state: int) -> bool:
	if not entries.any(func(record: Dictionary) -> bool: return record.id == id and not record.get("reserved",false)): return false
	apply_unlock_snapshot({id:state})
	return true

func _rebuild_categories() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	var was_card := focused != null and cards.values().has(focused)
	for child in categories.get_children():
		categories.remove_child(child)
		child.queue_free()
	_category_buttons.clear()
	var names: Array[String] = DATA.FILTERS
	if not selected_category in names: selected_category = names[0]
	for category in names:
		var count := entries.filter(func(record): return DATA.matches_filter(record,category)).size()
		var button := _button(categories,category)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 44
		button.tooltip_text = "显示 %d 张卡牌" % count
		button.add_theme_color_override("font_color",Color("ad905d"))
		button.add_theme_color_override("font_pressed_color",Color("f0d7a1"))
		button.add_theme_color_override("font_focus_color",Color("f0d7a1"))
		for style in ["normal","hover","pressed"]:
			var box := _box(Color("493922") if style == "pressed" else Color("292218" if style == "hover" else "1d1b17"),GOLD if style == "pressed" else Color("685333"),12)
			box.set_border_width_all(0)
			box.border_width_bottom = 3 if style == "pressed" else 1
			button.add_theme_stylebox_override(style,box)
		button.toggle_mode = true
		button.button_pressed = category == selected_category
		button.pressed.connect(select_category.bind(category))
		_category_buttons.append(button)
	_rebuild_cards()
	_layout()
	if was_card: _focus_card.call_deferred()

func select_category(category: String) -> void:
	if not category in DATA.FILTERS: return
	close_details()
	selected_category = category
	for button in _category_buttons: button.button_pressed = button.text == category
	_rebuild_cards()
	collection_scroll.scroll_vertical = 0
	_focus_category.call_deferred()

func _focus_category() -> void:
	if not is_inside_tree() or not is_visible_in_tree() or detail_overlay.visible: return
	for button in _category_buttons:
		if button.button_pressed: button.grab_focus()

func _rebuild_cards() -> void:
	for child in card_grid.get_children():
		card_grid.remove_child(child)
		child.queue_free()
	cards.clear()
	_visible_ids.clear()
	var discovered := 0
	var defeated := 0
	var real_count := 0
	var reserved_count := 0
	for i in entries.size():
		var record := entries[i]
		if record.get("reserved",false):
			reserved_count += 1
		else:
			real_count += 1
			if record.state > 0: discovered += 1
			if record.state == 2: defeated += 1
		if not DATA.matches_filter(record,selected_category): continue
		_visible_ids.append(record.id)
		var card := CARD.new()
		card.record = record.duplicate(true)
		card.number = i+1
		card_grid.add_child(card)
		card.pressed.connect(select_entry.bind(record.id))
		cards[record.id] = card
	summary.text = "已收集 %02d / %02d   ·   已击败 %02d   ·   预留卡位 %02d   /   模拟资料" % [discovered,real_count,defeated,reserved_count]
	empty_label.visible = cards.is_empty()
	if _visible_ids.is_empty():
		selected_id = ""
		_set_details_visible(false)
		_show_record({})
		return
	if not selected_id in _visible_ids:
		selected_id = _visible_ids[0]
		_set_details_visible(false)
	if detail_overlay.visible:
		_set_details_visible(true)
		for record in entries:
			if record.id == selected_id: _show_record(record)

## Select a visible card and open its detail sheet. No unlock or combat side effects.
func select_entry(id: String) -> bool:
	if not id in _visible_ids: return false
	selected_id = id
	for record in entries:
		if record.id == id:
			if record.get("reserved",false): return false
			_show_record(record)
			detail_scroll.scroll_vertical = 0
			_set_details_visible(true)
			_focus_details.call_deferred()
			entry_selected.emit(id)
			return true
	return false

func _show_record(record: Dictionary) -> void:
	var state := int(record.get("state",0))
	var known := state > 0 and not record.is_empty()
	state_label.text = ["? ","◇ ","◆ "][state]+STATES[state]
	detail_name.text = str(record.get("name","无名生物")) if known else "尚未辨明"
	model_caption.text = detail_name.text if known else "未知的轮廓"
	folio.text = "藏卡 %03d   /   %s" % [entries.find(record)+1,str(record.get("category",""))] if not record.is_empty() else "空白卷宗"
	detail_lore.text = str(record.get("lore","尚无记述。")) if known else "这张卡牌尚未解锁。发现该生物后，将解封它的名称、背景与战斗记录。"
	detail_attributes.text = "尚无可用观测记录。"
	if known:
		var lines: PackedStringArray = ["栖息地    "+str(record.get("habitat","未知"))]
		for key in record.get("attributes",{}): lines.append(str(key)+"    "+str(record.attributes[key]))
		detail_attributes.text = "\n".join(lines)
	detail_attacks.text = str(record.get("attacks","尚无记述。")) if known else "发现后解封。"
	detail_weakness.text = str(record.get("weakness","尚无记述。")) if state == 2 else ("击败后补全应对记录。" if known else "击败后解封。")
	var has_model: bool = model_view.show_model(str(record.get("model_key","")),not known)
	if not has_model: model_caption.text = "暂无形态记录"
	if record.is_empty():
		state_label.text = "等待资料"
		detail_name.text = "暂无卷宗"
		detail_lore.text = "当前没有可展示的怪物记录。"
		detail_attributes.text = "—"
		detail_attacks.text = "—"
		detail_weakness.text = "—"

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event.is_action("ui_cancel"):
		get_viewport().set_input_as_handled()
		if event.is_action_pressed("ui_cancel") and not event.is_echo():
			if detail_overlay.visible: close_details()
			else: back_requested.emit()
