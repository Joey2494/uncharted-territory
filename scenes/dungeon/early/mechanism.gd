extends CanvasLayer
const Keys = preload("res://scripts/integration/game_controls.gd")
const DialKeys = preload("res://scenes/ui/dial_keys.gd")
## 同一金属工作台，三种不同的操作。面板只调整草稿，确认通过才提交给房间。

const FONT = preload("res://scenes/ui/dungeon_font.tres")
const PAPER = Color("f1e1b9")
const COPPER = Color("d19d5c")
const LIT = Color("85ead0")
const FAIL = Color("ff9a63")
const MISSING := [3,4,1]
# 线路端点按上右下左编码。左、中央、上方三个残片补齐从西口至东北端的导线。
const PORTS := [[0,1],[2,1],[3,1],[3,1],[3,0],[0,2],[0,3],[1,3],[1,2]]
const SEAL := "北门共设十二岗，每两岗配一盏巡逻提灯。\n钟响三声换一次班。今夜灯灭，一人离岗探信未归，余下弟兄全在庭院候令。\n若来者真是自己人，拨出巡逻提灯总数、未归人数、换班钟声。"
const LEDGER := "四车总计 60 吨。每 2 吨供圣灯亮 1 天。\n已运出　100 号 16 吨　　101 号 18 吨　　102 号 12 吨\n103 号　留库未发　□□ 吨（水渍模糊）。核准配重和供燃天数后放行。"
var kind := ""
var story: Node
var settings: Array = []
var accepted: Callable
var desk: Control
var hint: Label
var adjusters: Array[Button] = []
var selected := 0
var slider: HSlider
var pointer := 0.0
var failed := -1
var flicker := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 70
	hide()
	var shade := ColorRect.new()
	shade.color = Color(0.02,0.023,0.031,0.76)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	desk = Control.new()
	desk.theme = preload("res://scenes/ui/menu_theme.tres")
	desk.size = Vector2(602,492)
	shade.add_child(desk)
	desk.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	desk.draw.connect(_illustrate)
	shade.resized.connect(_fit.bind(shade))
	_fit(shade)

func _fit(shade: Control) -> void:
	desk.pivot_offset = desk.size/2
	desk.scale = Vector2.ONE*minf(1.0,minf(shade.size.x/616,shade.size.y/506))

func _label(at: Vector2, extent: Vector2, caption: String, px := 17) -> Label:
	var widget := Label.new()
	widget.position = at
	widget.size = extent
	widget.text = caption
	widget.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	widget.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	widget.add_theme_font_size_override("font_size",px)
	widget.add_theme_color_override("font_color",PAPER)
	desk.add_child(widget)
	return widget

func _button(at: Vector2, extent: Vector2, caption: String, press: Callable) -> Button:
	var widget := Button.new()
	widget.text = caption
	widget.position = at
	widget.custom_minimum_size = extent
	widget.pressed.connect(press)
	desk.add_child(widget)
	return widget

func open(mode: String, done: Callable, journal: Node = null) -> void:
	if visible or get_tree().paused: return
	story = journal
	if mode != kind:
		settings = {"lock":[0,0,0],"circuit":[1,3,2],"weight":[0,0]}[mode]
	for child in desk.get_children():
		desk.remove_child(child)
		child.queue_free()
	adjusters.clear()
	slider = null
	selected = 0
	kind = mode
	accepted = done
	failed = -1
	flicker = 0
	get_tree().paused = true
	show()
	var title := ""
	var intro := ""
	var submit := ""
	match kind:
		"lock":
			title = "近卫值房    /    教官封条"
			intro = SEAL
			if story: story.note("watch_seal","近卫值房 · 教官封条",SEAL)
			submit = "试开铁匣"
			for i in 3:
				var x := 143+i*158
				_label(Vector2(x-70,157),Vector2(140,34),["巡逻提灯","未归人数","换班钟声"][i])
				adjusters.append(_button(Vector2(x-43,195),Vector2(86,38),"＋",_turn.bind(i,1)))
				_button(Vector2(x-43,314),Vector2(86,38),"－",_turn.bind(i,-1))
		"circuit":
			title = "导能核心    /    拼接断路"
			intro = "旋转三块铜边残片，把电流从西口接到核心。"
			submit = "试通电"
			for i in 3:
				var cell: int = MISSING[i]
				var b := _button(_cell(cell)-Vector2(36,36),Vector2(72,72),"",_turn.bind(i,1))
				b.flat = true
				b.modulate = Color(1,1,1,0.29)
				b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				adjusters.append(b)
		"weight":
			title = "矿难后第九天    /    星煤末班出库总账"
			intro = LEDGER
			if story: story.note("cave_ledger","矿难后第九天 · 星煤末班出库总账",LEDGER)
			submit = "核准调度单"
			_label(Vector2(55,185),Vector2(247,32),"矿车配重")
			slider = HSlider.new()
			slider.max_value = 30
			slider.step = 1
			slider.tick_count = 16
			slider.value = settings[0]
			slider.value_changed.connect(func(n: float) -> void:
				selected = 0
				settings[0] = int(n)
				_changed())
			slider.position = Vector2(58,296)
			slider.size = Vector2(238,36)
			desk.add_child(slider)
			_label(Vector2(352,185),Vector2(180,32),"供燃阀")
			adjusters.append(_button(Vector2(334,251),Vector2(48,52),"－",_turn.bind(1,-1)))
			_button(Vector2(505,251),Vector2(48,52),"＋",_turn.bind(1,1))
	_label(Vector2(10,10),Vector2(454 if story else 582,42),title,22)
	if story: _button(Vector2(462,11),Vector2(123,39),"手记   " + Keys.key("open_journal"),_read_notes)
	_label(Vector2(10,60),Vector2(582,84 if kind != "circuit" else 34),intro,16)
	hint = _label(Vector2(10,365),Vector2(582,26),"",16)
	hint.add_theme_color_override("font_color",FAIL)
	var instructions := DialKeys.HELP
	if kind == "circuit": instructions = "← → 选残片    ↑ ↓ 或 + / - 旋转    Enter 试通电"
	if kind == "weight": instructions = "← → 选配重或供燃阀    ↑ ↓ 或 + / - 调整    Enter 核准"
	_label(Vector2(10,391),Vector2(582,24),instructions,15).add_theme_color_override("font_color",LIT)
	_button(Vector2(94,422),Vector2(186,46),"暂离    Esc",close)
	_button(Vector2(322,422),Vector2(186,46),submit,check)
	desk.queue_redraw()

func _turn(i: int, delta: int) -> void:
	selected = i
	if kind == "weight" and i == 0:
		# 配重有物理行程限制，沿用拖动滑轨时的 0 至 30 吨边界。
		slider.value += delta
		desk.queue_redraw()
		return
	settings[i] = wrapi(settings[i]+delta,0,{"circuit":4,"weight":16,"lock":10}[kind])
	_changed()

func _changed() -> void:
	failed = -1
	hint.text = ""
	desk.queue_redraw()

func check() -> void:
	if not visible: return
	if kind == "weight":
		if settings[0] != 14 or settings[1]*2 != settings[0]:
			failed = 0 if settings[0] != 14 else 1
			var residual: int = settings[0]-14 if failed == 0 else settings[1]*2-settings[0]
			pointer = signf(residual)*0.7
			hint.text = ("偏重" if residual > 0 else "偏轻")+"  ·  "+("四车总重应为 60 吨" if failed == 0 else "按每 2 吨一天核对")
	elif kind == "lock":
		for i in 3:
			if settings[i] == [6,1,3][i]: continue
			failed = i
			hint.text = ["两岗共用一盏巡逻提灯，沿墙的是固定岗灯。","回想熄灯的中庭。几个岗前没有骸骨？","最后一声铃响，才算换班。"][i]
			break
	else:
		for i in 3:
			if settings[i] == 0 or (i == 0 and settings[i] == 2): continue
			failed = i
			hint.text = "断路  ·  火花处的接头错位，再转动铜边残片。"
			break
	if failed >= 0:
		selected = failed
		flicker = 0.75
		desk.queue_redraw()
		return
	close()
	accepted.call()

func close() -> void:
	if not visible: return
	hide()
	get_tree().paused = false

func _read_notes() -> void:
	if visible and story and story.has_method("attach_journal"): story.attach_journal(self)

func _input(event: InputEvent) -> void:
	if not visible: return
	if story and Keys.pressed(event, "open_journal"):
		get_viewport().set_input_as_handled()
		if not event.is_echo(): _read_notes()
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
		return
	var key := DialKeys.read(event, kind == "lock")
	if key == KEY_NONE: return
	get_viewport().set_input_as_handled()
	if event.is_echo() and key not in [KEY_UP,KEY_DOWN]: return
	var focus := get_viewport().gui_get_focus_owner()
	if focus and desk.is_ancestor_of(focus): focus.release_focus()
	match key:
		KEY_LEFT, KEY_RIGHT:
			selected = posmod(selected + (1 if key == KEY_RIGHT else -1), settings.size())
			desk.queue_redraw()
		KEY_UP, KEY_DOWN: _turn(selected, 1 if key == KEY_UP else -1)
		KEY_ENTER: check()
		_:
			_turn(selected, key - KEY_0 - int(settings[selected]))
			selected = mini(selected + 1, settings.size() - 1)

func _process(delta: float) -> void:
	if visible and flicker > 0:
		flicker = maxf(0,flicker-delta)
		desk.queue_redraw()

func _cell(i: int) -> Vector2:
	return Vector2(301+(i%3-1)*86,231+(floori(i/3.0)-1)*86)

func _print(at: Vector2, caption: String, px: int, tint: Color) -> void:
	desk.draw_string(FONT,at-Vector2(55,0),caption,HORIZONTAL_ALIGNMENT_CENTER,110,px,tint)

func _illustrate() -> void:
	desk.draw_rect(Rect2(0,0,602,492),Color("1b2528"))
	desk.draw_rect(Rect2(3,3,596,486),COPPER,false,2)
	desk.draw_line(Vector2(22,55),Vector2(580,55),COPPER)
	for at in [Vector2(16,16),Vector2(586,16),Vector2(16,476),Vector2(586,476)]:
		desk.draw_circle(at,4,COPPER)
	match kind:
		"lock":
			for i in 3:
				var pos := Vector2(143+158*i,274)
				if i == failed: pos.x += sin(flicker*65)*flicker*6
				desk.draw_rect(Rect2(pos-Vector2(43,35),Vector2(86,70)),FAIL if i == failed else COPPER)
				desk.draw_rect(Rect2(pos-Vector2(39,30),Vector2(78,60)),Color("412c24"))
				if i == selected: desk.draw_rect(Rect2(pos-Vector2(48,39),Vector2(96,78)),LIT,false,2)
				_print(pos+Vector2(0,14),str(settings[i]),39,PAPER)
		"weight":
			var hub := Vector2(442,274)
			desk.draw_circle(hub,46,COPPER)
			desk.draw_circle(hub,40,Color("24333a"))
			for i in 16:
				var ray := Vector2.UP.rotated(TAU*i/16.0)
				desk.draw_line(hub+ray*33,hub+ray*39,LIT if settings[1] == i else COPPER,4)
			var marker := Vector2.UP.rotated(TAU*settings[1]/16.0)
			desk.draw_circle(hub+marker*34,5.2,LIT)
			_print(hub+Vector2(0,9),"%d 日"%settings[1],21,PAPER)
			_print(Vector2(176,266),"%d 吨"%settings[0],28,LIT)
			if selected == 0: desk.draw_rect(Rect2(49,225,254,113),LIT,false,2)
			else: desk.draw_arc(hub,50,0,TAU,64,LIT,2,true)
			var needle := Vector2(296,205)
			desk.draw_arc(needle,44,-2.4,-0.74,16,COPPER,3)
			desk.draw_line(needle,needle+Vector2.UP.rotated(pointer if failed >= 0 else 0)*42,PAPER,4)
		"circuit":
			_print(Vector2(91,236),"西口",18,LIT)
			_print(Vector2(517,152),"核心",18,COPPER)
			desk.draw_line(Vector2(119,231),Vector2(172,231),LIT,5)
			desk.draw_line(Vector2(430,145),Vector2(487,145),COPPER,5)
			for i in 9:
				var loc := _cell(i)
				var index := MISSING.find(i)
				var turns: int = settings[index] if index >= 0 else 0
				var outline := COPPER if index >= 0 else Color("43545c")
				desk.draw_rect(Rect2(loc-Vector2(38,38),Vector2(76,76)),outline,false,3)
				if index == selected: desk.draw_rect(Rect2(loc-Vector2(41,41),Vector2(82,82)),LIT,false,2)
				for port in PORTS[i]:
					var end := loc+Vector2.UP.rotated((port+turns)*PI/2)*43
					desk.draw_line(loc,end,LIT if index >= 0 or i == 2 else Color("62747d"),6)
				desk.draw_circle(loc,7,outline)
				if index >= 0 and index == failed:
					desk.draw_arc(loc,29,0,TAU,24,FAIL,2)
					for n in 9:
						var zap := Vector2.UP.rotated(n*TAU/9+flicker*4)
						desk.draw_line(loc+zap*8,loc+zap*(22+17*sin(n+flicker*23)),FAIL,3)
