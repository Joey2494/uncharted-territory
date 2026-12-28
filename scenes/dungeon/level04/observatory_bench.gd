extends CanvasLayer
## 观测台共用的近景读片面板。方向键与 Enter 操作按钮，手记键可临时对照本关记录。
const Keys = preload("res://scripts/integration/game_controls.gd")
const DialKeys = preload("res://scenes/ui/dial_keys.gd")
const FONT := preload("res://scenes/ui/dungeon_font.tres")
const GOLD := Color("#e3bc80")
const PAPER := Color("#eee7d6")
const TEAL := Color("#9bd2c7")
const FRAME := Color("#69654f")
const PLATES := ["欠曝", "长曝", "侧光"]
const CUTS := ["Ⅰ", "Ⅱ", "Ⅲ"]
const FILM_COLORS := [Color("#e8ad68"), Color("#8ad8cb"), Color("#c3a3e8")]
var instrument
var shade := ColorRect.new()
var title := Label.new()
var note := Label.new()
var line := Label.new()
var art := Control.new()
var actions := VBoxContainer.new()
var first_button: Button
var _digit_buttons: Array[Button] = []
var _selected := 0
var rails: Array[HSlider] = []
var rail_labels: Array[Label] = []
var undo_button: Button
var journal_button := Button.new()
var slide := [0.0,0.0,0.0]
var slides: Array[Tween] = [null,null,null]

func _ready() -> void:
	layer = 35
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color("#061014dd")
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 610
	panel.add_theme_stylebox_override("panel", _box(Color("#16232a"), FRAME, 18, 1))
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var heading := HBoxContainer.new()
	column.add_child(heading)
	_label(heading, title, 26, GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(journal_button)
	journal_button.add_theme_font_override("font", FONT)
	journal_button.add_theme_font_size_override("font_size", 16)
	journal_button.add_theme_stylebox_override("normal",_box(Color("#233742"),FRAME,10,1))
	journal_button.text = "手记  " + Keys.key("open_journal")
	journal_button.pressed.connect(_journal)
	_label(column, note, 16, PAPER)
	art.custom_minimum_size.y = 195
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(art)
	art.draw.connect(_draw_art)
	_label(column, line, 16, TEAL)
	column.add_child(actions)
	actions.add_theme_constant_override("separation", 6)
	shade.hide()

func _box(bg: Color, border: Color, padding: int, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(3)
	box.content_margin_left = padding
	box.content_margin_right = padding
	box.content_margin_top = padding/2.0
	box.content_margin_bottom = padding/2.0
	return box

func _label(parent: Control, widget: Label, pixels: int, tint: Color) -> void:
	parent.add_child(widget)
	widget.add_theme_font_override("font", FONT)
	widget.add_theme_color_override("font_color", tint)
	widget.add_theme_font_size_override("font_size", pixels)
	widget.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func present() -> void:
	journal_button.visible = instrument.story != null
	_selected = 0
	shade.show()
	refresh()
	if first_button: first_button.grab_focus()

func dismiss() -> void:
	shade.hide()

func _journal() -> void:
	if instrument.story != null and shade.visible:
		instrument.story.attach_journal(self)

func _input(event: InputEvent) -> void:
	if not shade.visible: return
	if Keys.pressed(event, "open_journal") and instrument.story != null:
		get_viewport().set_input_as_handled()
		_journal()
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		if instrument.plate_zoom >= 0:
			instrument.operate(&"zoom", -1)
		else:
			instrument.operate(&"close")
		get_viewport().set_input_as_handled()
		return
	if not _digit_buttons.is_empty(): _dial_input(event)

func _dial_input(event: InputEvent) -> void:
	var key := DialKeys.read(event)
	if key == KEY_NONE: return
	var focus := get_viewport().gui_get_focus_owner()
	# Tab 切到叠片夹、提示或手记时，仍由原按钮接收方向键和回车。
	if focus is Button and not focus.has_meta("digit") and key in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_ENTER]:
		return
	get_viewport().set_input_as_handled()
	if event.is_echo() and key not in [KEY_UP, KEY_DOWN]: return
	var index := _selected
	match key:
		KEY_LEFT, KEY_RIGHT:
			index = posmod(index + (1 if key == KEY_RIGHT else -1), _digit_buttons.size())
		KEY_UP, KEY_DOWN:
			instrument.operate(&"digit", index, 1 if key == KEY_UP else -1)
		KEY_ENTER:
			instrument.operate(&"submit")
			return
		_:
			var values: Array = instrument.digits if instrument.display == &"p_safe" else instrument.years
			instrument.operate(&"digit", index, key - KEY_0 - int(values[index]))
			index = mini(index + 1, _digit_buttons.size() - 1)
	# operate 会重建按钮，焦点要放回新控件。
	_digit_buttons[index].grab_focus()

func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	actions.add_child(row)
	return row

func _button(row: HBoxContainer, label: String, action: StringName, index := 0, delta := 1) -> Button:
	var button := Button.new()
	button.set_meta("key", "%s/%d/%d" % [action,index,delta])
	button.text = label
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_stylebox_override("normal", _box(Color("#22343c"), Color("#486069"), 9, 1))
	button.add_theme_stylebox_override("hover", _box(Color("#314b52"), TEAL, 9, 1))
	button.add_theme_stylebox_override("pressed", _box(Color("#40565b"), GOLD, 9, 1))
	var focus := _box(Color.TRANSPARENT, GOLD, 9, 2)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 34
	row.add_child(button)
	if action == &"digit":
		if delta == 1: _digit_buttons.append(button)
		button.set_meta("digit", index)
		button.focus_entered.connect(func():
			_selected = index
			art.queue_redraw())
	button.pressed.connect(func(): instrument.operate(action,index,delta))
	if first_button == null: first_button = button
	return button

func refresh() -> void:
	var owner := get_viewport().gui_get_focus_owner()
	var key: String = str(owner.get_meta("key", "")) if owner else ""
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	first_button = null
	_digit_buttons.clear()
	rails.clear()
	rail_labels.clear()
	undo_button = null
	var state = instrument
	art.visible = state.display != &"p_cabinet"
	match state.display:
		&"p_dial":
			if state.reader_page == &"stack": _stack_controls()
			else: _reader_controls()
		&"p_safe":
			title.text = "三班追星  /  校准柜"
			if state.reader_page == &"stack":
				_stack_controls()
			elif state.reader_page == &"sample":
				_sample_controls()
			else:
				note.text = "打开叠片夹，比对晨午、午暮、暮晨三组交接星，再依次拨入格号。"
				var hints := ["九格从左至右、从上至下编号。", "留意两班同时看见的点。", "第三班也有的亮点来自镜面。", "先比较晨午，再拿暮片核掉划痕。"]
				line.text = state.status if state.status != "" else hints[state.hint_depth]
				for step in [1, -1]:
					var row := _row()
					for i in 3:
						_button(row, ("＋ " if step == 1 else "－ ") + state.HANDOVERS[i], &"digit", i, step)
				var bottom := _row()
				_button(bottom, "叠片夹", &"stack")
				_button(bottom, "试开柜门", &"submit")
				_button(bottom, "看小样", &"sample_view")
				_button(bottom, "提示 %d/3" % state.hint_depth, &"hint").disabled = state.hint_depth == 3
				_button(bottom, "离台", &"close")
		&"p_ledger":
			title.text = "白鸦的账本  /  旧镜室支线" if not state.ledger_open else "百年封火手记"
			note.text = state.LEDGER
			if state.ledger_open:
				line.text = state.LI_NOTES
				_button(_row(),"收起手记，前往旧镜室",&"close")
			else:
				line.text = state.LEDGER_CLUE if state.status == "" else state.status
				for step in [1,-1]:
					var row := _row()
					for i in 4:
						_button(row, ("＋ " if step == 1 else "－ ") + ["失联十位","失联个位","铺轨十位","铺轨个位"][i], &"digit", i, step)
				var bottom := _row()
				_button(bottom,"试开暗格",&"submit")
				_button(bottom,"离台",&"close")
		&"p_cabinet": state.cabinet.build_view(self)
		&"p_negative":
			title.text = "夜班档案  /  冲洗员的暗记"
			note.text = "这里保留着值班照的原片记录。中央灯台已装好试片，可直接去显影。"
			line.text = "拍人要压暗，看镜子要多等，找袖口就让光从侧窗进来。" if state.cabinet.found else "档案柜里还有一份冲洗笔记。听他们的交班记录，或许能找出它。"
			var row := _row()
			if not state.cabinet.found: _button(row, "查找冲洗笔记（可选）", &"cabinet")
			_button(row, "收起档案", &"close")
		&"p_chart":
			title.text = "旧镜室  /  南壁镜文"
			note.text = state.mirror_text()
			line.text = "强化符文与守护符文已领取，可随时回星图架重读。" if state.mirror_claimed else "背包已满，符文留在星图架上，可稍后再来。"
			_button(_row(), "收起星图", &"close")
		&"p_lightbox":
			title.text = "夜班冲洗灯台"
			note.text = "先透过放大镜观察三张试片，再移动遮片。试片与灯台边缘有成组的定位缺口。"
			if not state.film_developed:
				note.text += "\n本轮剩余显影 %d 次。观察和移动遮片不消耗试剂。" % state.film_attempts
			if state.plate_zoom >= 0:
				line.text = ["Ⅰ  欠曝片  ·  三张脸在暗处留下清晰轮廓。", "Ⅱ  长曝片  ·  人脸过曝，铜镜里浮出相机。", "Ⅲ  侧光片  ·  握着快门线的手露了出来。"][state.plate_zoom]
			elif state.film_developed:
				line.text = "握着快门线的手上露出守灯人的袍纹。丁就是黎。穹顶侧门已开。"
			else:
				line.text = state.status if not state.status.is_empty() else "拖动滑轨或按左右键，接好快门线后确认显影。"
			var zoom_row := _row()
			for i in 3: _button(zoom_row, CUTS[i] + "  放大" + PLATES[i] + "片", &"zoom", i)
			if not state.film_developed and state.film_attempts > 0:
				var track := _row()
				for i in 3: _add_rail(track, i)
			var bottom := _row()
			if not state.film_developed and state.film_attempts > 0:
				undo_button = _button(bottom, "撤销上次移动", &"undo")
				undo_button.disabled = state.previous_plates.is_empty()
				_button(bottom, "确认显影", &"film_submit")
			elif not state.film_developed:
				_button(bottom, "复位灯台", &"film_reset")
			_button(bottom, "离台取片" if state.film_developed and not state.film_claimed else "离台", &"close")
		_:
			var final_print: bool = state.display == &"p_window" and state.film_claimed
			title.text = "档案窗" if state.display == &"p_window" else "熄灯之夜 · 值班合影"
			note.text = "值班表写了四个人。晨班甲，午班乙，暮班丙，夜班丁。"
			line.text = "黎：「原来你们连我也洗出来了。这张值班照，终于能把我们四个人一起留下了。」" if final_print else "镜外三个人，镜内一片暗。谁替他们按下快门？去夜班底片室看看。"
			_button(_row(), "放回档案", &"close")
	if not _digit_buttons.is_empty():
		note.text += "\n" + DialKeys.HELP + "   Tab 切换"
	art.queue_redraw()
	if key != "":
		for row in actions.get_children():
			for button in row.get_children():
				if button is Button and button.get_meta("key") == key and not button.disabled:
					button.grab_focus()
					return
		if first_button: first_button.grab_focus()

func _reader_controls() -> void:
	var state = instrument
	var phase: String = state.PHASES[state.exposure]
	title.text = "三班追星  /  曝光轮"
	note.text = "甲、乙、丙各拍一班星空。打开叠片夹，让两班交接星重合。三班都亮的那个点，是玻璃上的伤。"
	if state.reader_page == &"sample":
		_sample_controls()
		return
	var row := _row()
	match state.reader_page:
		&"paper":
			line.text = "纸样逐页保存已钉的亮孔。可返回灯箱补钉。"
			_button(row, "上一页", &"paper_turn", 0, -1)
			_button(row, "下一页", &"paper_turn")
		&"pair":
			line.text = "双灯并排照出两班的底片。转到单片灯箱可核对第三班或翻正暮片。"
			_button(row, "上一交接", &"pair_turn", 0, -1)
			_button(row, "下一交接", &"pair_turn")
		_:
			var aligned: bool = state.exposure != 2 or state.dusk_aligned
			line.text = "左上缺角已卡住。可以将亮格钉在纸样上。" if aligned else "暮片的缺角在右上。将底片翻面，对准灯箱左上缺口。"
			_button(row, "◀ 转轮", &"turn", 0, -1)
			_button(row, "转轮 ▶", &"turn")
			_button(row, "翻面", &"flip").disabled = state.exposure != 2
			_button(row, phase + ("片已钉" if state.exposure in state.pinned else "片钉样"), &"pin").disabled = not aligned or state.exposure in state.pinned
	var pages := _row()
	_button(pages, "叠片夹", &"stack")
	_button(pages, "灯箱", &"plate_view").disabled = state.reader_page == &"plate"
	_button(pages, "纸样 %d/3" % state.pinned.size(), &"paper_view").disabled = state.reader_page == &"paper"
	_button(pages, "双灯" if state.comparison_powered else "双灯未供电", &"pair_view").disabled = not state.comparison_powered or state.reader_page == &"pair"
	_button(pages, "小样", &"sample_view")
	_button(pages, "离台", &"close")

func _stack_controls() -> void:
	var state = instrument
	title.text = "三班追星  /  叠片夹"
	note.text = "把三张底片按左上缺角叠在一起。只取两班重合的星，剔除三班都有的划痕。"
	line.text = "交接顺序　晨交午 → 午交暮 → 暮交晨。可抽出任一张，核对是哪两班重合。"
	if state.layered[2] and not state.dusk_aligned:
		line.text = "暮片的缺角落在右上。先翻正暮片，让三张缺角对准。"
	var row := _row()
	for i in 3:
		_button(row, ("抽出" if state.layered[i] else "叠上") + state.PHASES[i] + "片", &"layer",i)
	_button(row, "翻转暮片", &"turn_dusk").disabled = not state.layered[2]
	var bottom := _row()
	_button(bottom, "返回柜锁" if state.display == &"p_safe" else "返回灯箱", &"plate_view")
	_button(bottom, "离台", &"close")

func slide_film(index: int, entering: bool) -> void:
	if slides[index] != null: slides[index].kill()
	slide[index] = 1.0 if entering else 0.0
	art.queue_redraw()
	if entering:
		slides[index] = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		slides[index].tween_method(func(progress: float):
			slide[index] = progress
			art.queue_redraw(),1.0,0.0,0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _sample_controls() -> void:
	note.text = "柜侧的小样用了两张练习片。格号始终从左上向右读。"
	line.text = "甲片和乙片都在第 6 格透光。叠读时比较格子的位置。"
	var row := _row()
	_button(row, "返回柜锁" if instrument.display == &"p_safe" else "返回灯箱", &"plate_view")
	_button(row, "离台", &"close")

func _add_rail(row: HBoxContainer, index: int) -> void:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	var label := Label.new()
	_label(column, label, 16, PAPER)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rail_labels.append(label)
	var rail := HSlider.new()
	rail.min_value = 0
	rail.max_value = 2
	rail.step = 1
	rail.tick_count = 3
	rail.ticks_on_borders = true
	rail.scrollable = false
	rail.custom_minimum_size.y = 24
	column.add_child(rail)
	rail.set_meta("key", "rail/%d" % index)
	rails.append(rail)
	_sync_rail(index)
	rail.value_changed.connect(func(value: float):
		instrument.operate(&"plate", index, int(value) - int(instrument.plates[index])))

func _sync_rail(index: int) -> void:
	var selected: int = instrument.plates[index]
	rail_labels[index].text = ["人像", "镜面", "侧光窗"][index] + "  /  " + PLATES[selected]
	rails[index].set_value_no_signal(selected)

## 不重建正在拖动的滑块，保留鼠标捕获与键盘焦点。
func update_rails() -> void:
	if rails.size() != 3 or instrument.film_developed:
		refresh()
		return
	for i in 3: _sync_rail(i)
	line.text = "拖动滑轨或按左右键，接好快门线后确认显影。"
	undo_button.disabled = instrument.previous_plates.is_empty()
	art.queue_redraw()

func _draw_art() -> void:
	var size := art.size
	art.draw_rect(Rect2(Vector2.ZERO, size), Color("#09151c"))
	art.draw_rect(Rect2(Vector2.ZERO, size), FRAME, false, 1)
	if instrument.reader_page == &"stack" and instrument.display in [&"p_dial",&"p_safe"]:
		_draw_stack(size)
		return
	match instrument.display:
		&"p_chart":
			var center := Vector2(size.x/2, 78)
			for cell: int in instrument.STAR_CELLS[0]:
				var star := Vector2((cell-1)%3-1, (cell-1)/3-1)
				art.draw_circle(center + star*24, 5, GOLD, true, -1, true)
			var seals := [GOLD, TEAL, Color("#d48e85"), Color("#bb9ce1")]
			for i in 4:
				var pos := Vector2(size.x/2+(i-1.5)*54, 152)
				art.draw_rect(Rect2(pos-Vector2(13,13),Vector2(26,26)),seals[i],false,2)
				art.draw_circle(pos,5,seals[i],true,-1,true)
		&"p_dial":
			match instrument.reader_page:
				&"sample": _draw_sample()
				&"pair":
					var pair: Array[int] = instrument.comparison_phases()
					for i in pair.size():
						_draw_plate(Vector2(size.x * (0.30 + 0.40 * i), 19), pair[i])
				&"paper":
					var phase: int = instrument.paper_phase
					var saved: bool = phase in instrument.pinned
					_draw_grid(Vector2(size.x / 2, 19), instrument.STAR_CELLS[phase] if saved else [], instrument.PHASES[phase] + ("片纸样" if saved else "片 · 尚未钉样"), false)
				_: _draw_plate(Vector2(size.x / 2, 19), instrument.exposure)
		&"p_ledger":
			for i in 4:
				var at := Vector2(size.x * (0.20 + 0.18 * i + (0.06 if i > 1 else 0.0)), size.y * 0.5)
				art.draw_rect(Rect2(at-Vector2(38,48),Vector2(76,96)), Color("#25343a"))
				var selected: bool = not instrument.ledger_open and i == _selected
				art.draw_rect(Rect2(at-Vector2(38,48),Vector2(76,96)), GOLD if selected else (TEAL if instrument.ledger_open else FRAME),false,3 if selected else 2)
				_text(str(instrument.years[i]), at + Vector2(-15,19), 49, PAPER)
				if i%2 == 0:
					_text("失联至今" if i == 0 else "铺轨至今", at + Vector2(8,-60),19,GOLD)
			_text("已打开暗格" if instrument.ledger_open else "共等了多少年？",Vector2(size.x*0.5-48,178),16,TEAL)
		&"p_safe":
			if instrument.reader_page == &"sample":
				_draw_sample()
				return
			for i in 3:
				var center := Vector2(size.x*(i+1)/4, size.y/2)
				art.draw_rect(Rect2(center-Vector2(44,66),Vector2(88,132)),Color("#1d3036"))
				art.draw_rect(Rect2(center-Vector2(44,66),Vector2(88,132)),GOLD if i == _selected else FRAME,false,3 if i == _selected else 1)
				_text(instrument.HANDOVERS[i],center+Vector2(-30,-37),20,GOLD)
				_text(str(instrument.digits[i]),center+Vector2(-17,39),60,PAPER)
		_:
			_draw_photo_view()

func _draw_stack(size: Vector2) -> void:
	var origin := size * 0.5 - Vector2(81,81)
	var bounds := Rect2(origin, Vector2(162,162))
	art.draw_rect(bounds.grow(6),Color("#0b1820"))
	for cell in 9:
		var at := origin + Vector2(cell%3, floori(cell/3.0))*54
		art.draw_rect(Rect2(at,Vector2(54,54)),FRAME,false,1)
		_text(str(cell+1),at + Vector2(4,16),14,PAPER)
		var p := at + Vector2(30,29)
		art.draw_arc(p,6,0,TAU,24,FRAME,1.0,true)
		for i in instrument.layers_at(cell+1):
			var point := p + _film_offset(i)
			var tint: Color = FILM_COLORS[i]
			art.draw_circle(point,13,Color(tint,0.13),true,-1,true)
			art.draw_circle(point,5,Color(tint,0.7),true,-1,true)
			# 每班映出一段弧。即使分辨不出颜色也能数出哪些班次在同一格重叠。
			var a: float = -PI*0.5 + i*TAU/3
			art.draw_arc(point,12,a+0.09,a+TAU/3-0.09,16,tint,4,true)
	for i in 3:
		var color: Color = FILM_COLORS[i]
		var tag := Vector2(29,47+i*49)
		var angle := -PI*0.5 + i*TAU/3
		art.draw_arc(tag,11,angle+0.09,angle+TAU/3-0.09,16,color,4,true)
		_text(["甲 · 晨","乙 · 午","丙 · 暮"][i],tag+Vector2(20,6),16,color)
		_text("已叠入" if instrument.layered[i] else "待叠入",tag+Vector2(84,6),15,color if instrument.layered[i] else FRAME)
		_text(instrument.HANDOVERS[i],Vector2(size.x-117,tag.y+6),16,PAPER)
		if not instrument.layered[i]: continue
		var film := Rect2(bounds.position + _film_offset(i),bounds.size).grow(i*1.4)
		art.draw_rect(film, Color(color,0.043))
		art.draw_rect(film,color,false,1.0,true)
		var reversed: bool = i == 2 and not instrument.dusk_aligned
		var corner := film.position + Vector2(film.size.x if reversed else 0.0,0)
		art.draw_colored_polygon(PackedVector2Array([corner,corner+Vector2(-13 if reversed else 13,0),corner+Vector2(0,13)]),color)

func _film_offset(index: int) -> Vector2:
	return Vector2((index-1)*135,-12)*slide[index]

func _draw_plate(origin: Vector2, phase: int) -> void:
	var mirrored: bool = phase == 2 and not instrument.dusk_aligned
	_draw_grid(origin, instrument.STAR_CELLS[phase], instrument.PHASES[phase] + ("片 · 背面" if mirrored else "片 · 已对齐"), mirrored)

func _draw_sample() -> void:
	_draw_grid(Vector2(art.size.x * 0.30, 19), [1, 6], "练习甲片", false)
	_draw_grid(Vector2(art.size.x * 0.70, 19), [4, 6], "练习乙片", false)

## 每格一直显示数字。亮孔有实心菱形，暗孔是细空心圆；反面连同缺角一起镜像。
func _draw_grid(origin: Vector2, holes: Array, caption: String, mirrored: bool) -> void:
	var top_left := origin - Vector2(66, 0)
	var tint := FRAME if mirrored else TEAL
	var notch_x := 132 if mirrored else 0
	var notch_dir := -1 if mirrored else 1
	var corner := top_left + Vector2(notch_x, 0)
	art.draw_rect(Rect2(top_left, Vector2(132,132)).grow(3), tint, false, 2)
	for i in 9:
		var col := i % 3
		var row := floori(i / 3.0)
		var cell: int = instrument.mirror_cell(i + 1) if mirrored else i + 1
		var at := top_left + Vector2(col, row) * 44
		art.draw_rect(Rect2(at, Vector2(44,44)), FRAME, false, 1)
		_text(str(i + 1), at + Vector2(4,16), 14, PAPER)
		var point := at + Vector2(27,26)
		if cell in holes:
			art.draw_colored_polygon(PackedVector2Array([point+Vector2.UP*9,point+Vector2.RIGHT*7,point+Vector2.DOWN*9,point+Vector2.LEFT*7]), GOLD)
		else:
			art.draw_arc(point, 4, 0, TAU, 16, FRAME, 1, true)
	art.draw_colored_polygon(PackedVector2Array([corner, corner + Vector2(notch_dir*13, 0), corner + Vector2(0,13)]), PAPER)
	art.draw_line(top_left + Vector2(-8,8), top_left + Vector2(8,-8), GOLD, 3)
	_text(caption, origin + Vector2(-FONT.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x / 2, 165), 17, GOLD)

func _text(content: String, pos: Vector2, px: int, tint: Color) -> void:
	art.draw_string(FONT, pos, content, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)

func _region(frame: int, x: float, width: float, dest: Rect2) -> void:
	var source := Rect2(frame*440+x,0,width,206)
	art.draw_texture_rect_region(instrument.PHOTO,dest,source)

func _draw_photo_view() -> void:
	var area := Rect2((art.size.x-365)/2, 9, 365, 171)
	var state = instrument
	var composite: bool = state.display == &"p_lightbox" and not state.film_developed and state.plate_zoom < 0
	if composite:
		var cuts := [0.0, 273.0, 373.0, 440.0]
		for i in 3:
			var w: float = cuts[i+1]-cuts[i]
			var dest := Rect2(area.position+Vector2(area.size.x*cuts[i]/440.0,0),Vector2(area.size.x*w/440.0,area.size.y))
			_region(state.plates[i], cuts[i], w, dest)
			# 相同数量的缺口冲印在试片与灯台边缘；位置正确时重合。
			for j in i+1:
				var notch := Vector2(dest.position.x+4+j*4,area.end.y+5)
				art.draw_line(notch,notch+Vector2(0,6),GOLD,2)
			for j in state.plates[i]+1:
				var notch := Vector2(dest.position.x+4+j*4,area.end.y-4)
				art.draw_line(notch,notch+Vector2(0,5),TEAL,2)
	else:
		var frame := 0
		if state.display == &"p_lightbox":
			frame = state.plate_zoom if state.plate_zoom >= 0 else 3
		elif state.display == &"p_window" and state.film_claimed: frame = 3
		if state.display == &"p_lightbox" and state.plate_zoom >= 0:
			# 放大该片最有辨识力的部位，核对局部的人像、铜镜与快门线。
			var crops := [Rect2(15,42,231,108), Rect2(259,38,180,84), Rect2(311,78,125,59)]
			var src: Rect2 = crops[frame]
			src.position.x += frame*440
			art.draw_texture_rect_region(instrument.PHOTO, area, src)
		else:
			_region(frame, 0, 440, area)
		if state.display == &"p_lightbox" and state.plate_zoom >= 0:
			for j in frame+1:
				var notch := area.position + Vector2(6+j*4,area.size.y-5)
				art.draw_line(notch,notch+Vector2(0,5),TEAL,2)
	art.draw_rect(area.grow(1), Color("#c8bb98"),false,1)
