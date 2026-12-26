extends CanvasLayer
const Keys = preload("res://scripts/integration/game_controls.gd")
## 勘验台保留上一次排布。纸样只呈现控制器计算的纹路与试接结果，不在界面复制解法。
signal closed

const TRAY = preload("res://scenes/puzzles/energy_relay/survey_core_tray.gd")
const FONT = preload("res://scenes/ui/dungeon_font.tres")
const INK := Color("#f0e7d2")
const MUTED := Color("#cabfa7")
const COPPER := Color("#edcb91")
const SLOT_NAMES := ["浅段","中段","深段"]
const DRAWERS := ["浅孔样","中孔样","深孔样"]

var button_nodes: Dictionary = {}
var selected_slot := 0
var _puzzle: Node
var _veil := ColorRect.new()
var _panel := PanelContainer.new()
var _scroll := ScrollContainer.new()
var _stage := VBoxContainer.new()
var _drawing := TRAY.new()
var _reading: Label
var _drawer_row := HBoxContainer.new()
var _drawer_question: Label
var _op_row := GridContainer.new()
var _previous_focus: WeakRef
var _owns_pause := false
var _story: Node

func _ready() -> void:
	layer = 66
	process_mode = Node.PROCESS_MODE_ALWAYS
	_puzzle = get_parent()
	add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.color = Color("#111511df")
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_veil.add_child(_panel)
	_panel.add_theme_stylebox_override("panel",_style(Color("#302f29"),Color("#9d8054"),16))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",9)
	_panel.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := _label(header,"断层岩芯勘验台",25,COPPER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(header,"Close","收起 · Esc",close_board)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_scroll)
	_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage.add_theme_constant_override("separation",8)
	_scroll.add_child(_stage)
	_label(_stage,"将三段岩芯装回原位。两端留在井壁上，不能转动。",17,INK)
	_label(_stage,"金色实线是矿脉，青色断线是水沟。沿井口到井底检查两条纹路。",14,MUTED)
	_drawing.custom_minimum_size.y = 162
	_drawing.slot_picked.connect(_select)
	_stage.add_child(_drawing)
	var slots := HBoxContainer.new()
	_stage.add_child(slots)
	var slot_group := ButtonGroup.new()
	for i in 3:
		var slot := _button(slots,"Slot%d"%i,SLOT_NAMES[i],_select.bind(i))
		slot.toggle_mode = true
		slot.button_group = slot_group
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage.add_child(_op_row)
	_op_row.add_theme_constant_override("h_separation",7)
	_op_row.add_theme_constant_override("v_separation",5)
	_button(_op_row,"SwapLeft","向浅处换位",_move.bind(-1))
	_button(_op_row,"Flip","旋转半圈",_flip)
	_button(_op_row,"SwapRight","向深处换位",_move.bind(1))
	_button(_op_row,"TestFit","压合试接",_test)
	for child: Button in _op_row.get_children(): child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reading = _label(_stage,"",16,COPPER)
	_stage.add_child(HSeparator.new())
	_drawer_question = _label(_stage,"取样：有骨纹的岩芯取自井中哪一段？",17,INK)
	_stage.add_child(_drawer_row)
	for i in 3:
		var drawer := _button(_drawer_row,"Drawer%d"%i,DRAWERS[i],_take.bind(i))
		drawer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	get_viewport().size_changed.connect(_layout)
	_panel.minimum_size_changed.connect(_fit_panel)
	_veil.hide()

# 独立试验场不绑定战役手记，标题栏只保留收起按钮。
func bind_journal(story: Node) -> void:
	_story = story
	if button_nodes.has("Journal"): return
	var header: Control = button_nodes.Close.get_parent()
	var journal := _button(header,"Journal","手记 · " + Keys.key("open_journal"),_journal)
	header.move_child(journal,button_nodes.Close.get_index())

func _journal() -> void:
	if is_open() and visible and is_instance_valid(_story):
		_story.attach_journal(self)

func _style(fill: Color, outline: Color, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = margin*0.70
	style.content_margin_bottom = margin*0.70
	return style

func _label(parent: Control, caption: String, pixels: int, color: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_override("font",FONT)
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func _button(parent: Control, id: String, caption: String, handler: Callable) -> Button:
	var button := Button.new()
	button.name = id
	button.text = caption
	button.add_theme_font_override("font",FONT)
	button.add_theme_font_size_override("font_size",16)
	button.add_theme_color_override("font_color",INK)
	button.add_theme_color_override("font_disabled_color",Color("#9c998e"))
	button.add_theme_stylebox_override("normal",_style(Color("#414039"),Color("#766751"),9))
	button.add_theme_stylebox_override("hover",_style(Color("#565346"),COPPER,9))
	button.add_theme_stylebox_override("pressed",_style(Color("#615139"),COPPER,9))
	var focus := _style(Color.TRANSPARENT,LIGHT_FOCUS,9)
	focus.draw_center = false
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus",focus)
	button.pressed.connect(handler)
	parent.add_child(button)
	button_nodes[id] = button
	return button

const LIGHT_FOCUS := Color("#fbdf9f")

func _layout() -> void:
	var screen := get_viewport().get_visible_rect().size
	var width := minf(800,screen.x-20)
	_op_row.columns = 4 if width>=510 else 2
	_drawing.custom_minimum_size.y = 162 if width>=480 else 135
	_fit_panel()

## 窄窗换为两列后，容器还要一帧才能算出新的最小宽度；再次对齐消除旧四列宽度。
func _fit_panel() -> void:
	var screen := get_viewport().get_visible_rect().size
	_panel.size = Vector2(minf(800,screen.x-20),minf(465,screen.y-20))
	_panel.position = (screen-_panel.size)*0.5

func is_open() -> bool:
	return is_instance_valid(_veil) and _veil.visible

func open_board() -> void:
	if is_open(): return
	var current := get_viewport().gui_get_focus_owner()
	_previous_focus = weakref(current) if current != null else null
	_owns_pause = not get_tree().paused
	get_tree().paused = true
	_veil.show()
	_layout()
	refresh()
	_scroll.scroll_vertical = 0
	button_nodes["Slot%d"%selected_slot].grab_focus()

func close_board() -> void:
	if not is_open(): return
	_veil.hide()
	_release_owned_pause()
	if _previous_focus != null:
		var prior: Control = _previous_focus.get_ref() as Control
		if is_instance_valid(prior) and prior.is_visible_in_tree(): prior.grab_focus()
	_previous_focus = null
	closed.emit()

# 场景直接销毁也可能发生在读板期间；此时原来的焦点控件正在一起卸载。
func _exit_tree() -> void:
	_release_owned_pause()
	_previous_focus = null

func _release_owned_pause() -> void:
	if _owns_pause:
		_owns_pause = false
		get_tree().paused = false

func refresh() -> void:
	if not is_open(): return
	var survey: Dictionary = _puzzle.get_survey_status()
	_drawing.display(survey,selected_slot)
	for i in 3:
		button_nodes["Slot%d"%i].set_pressed_no_signal(i == selected_slot)
	var archived: bool = survey.opened
	button_nodes.Flip.disabled = archived
	button_nodes.TestFit.disabled = archived
	button_nodes.SwapLeft.disabled = archived or selected_slot == 0
	button_nodes.SwapRight.disabled = archived or selected_slot == 2
	for i in 3: button_nodes["Drawer%d"%i].disabled = archived or not survey.aligned
	_reading.text = survey.get("message","")
	if _reading.text.is_empty():
		_reading.text = "点选岩芯或下方的浅、中、深段，再换位或转动。"
	_drawer_question.text = "取样：有骨纹的岩芯取自井中哪一段？" if survey.aligned else "样本抽屉封存中，需先接通两条纹路。"
	if archived:
		_reading.text = "取样已归档，岩芯留在原位供查阅。"
		_drawer_question.text = "已取留样 · "+DRAWERS[survey.selected]

func _select(slot: int) -> void:
	selected_slot = slot
	refresh()

func _move(direction: int) -> void:
	var next := selected_slot+direction
	if next < 0 or next > 2: return
	_puzzle.swap_cores(selected_slot,next)
	_select(next)

func _flip() -> void:
	_puzzle.flip_core(selected_slot)
	refresh()

func _test() -> void:
	_puzzle.test_fit()
	refresh()

func _take(index: int) -> void:
	_puzzle.choose_drawer(index)
	refresh()

func _input(event: InputEvent) -> void:
	if not is_open() or not visible: return
	if _story and Keys.pressed(event, "open_journal"):
		get_viewport().set_input_as_handled()
		if not event.is_echo(): _journal()
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_board()
