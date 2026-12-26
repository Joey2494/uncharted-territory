extends CanvasLayer
## 沙盘只演示当前潮位下的地形。闸门、守卫和手柄的附加条件另列，不改动正式机关。
const Keys = preload("res://scripts/integration/game_controls.gd")
const FONT = preload("res://scenes/ui/dungeon_font.tres")
const PLACES := {"A":Vector2(400,355),"B":Vector2(400,264),"C":Vector2(237,264),
	"D":Vector2(74,264),"E":Vector2(563,264),"F":Vector2(563,160),"H":Vector2(726,160),
	"I":Vector2(237,160),"G":Vector2(400,160),"J":Vector2(400,74)}
const TITLES := {"A":"入口检修台","B":"中央潮井","C":"沉沙库","D":"折流廊","E":"浮栈战区",
	"F":"蓄能工房","G":"中心闸庭","H":"溢流花园","I":"干涸维修井","J":"远航出口"}
const COPPER := Color("efbf80")
const JADE := Color("87e6d9")
const DIM := Color("93acb8")
var board := Control.new()
var controls := HBoxContainer.new()
var switch: Button
var devices: Node3D
var opened := false

func _ready() -> void:
	hide()
	layer = 34
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color("071015d9")
	shade.add_child(board)
	board.size = Vector2(800,526)
	board.draw.connect(_draw_map)
	board.add_child(controls)
	controls.position = Vector2(28,464)
	controls.size = Vector2(744,44)
	controls.add_theme_constant_override("separation",12)
	switch = _button("切换预览",toggle)
	_button("查阅手记  " + Keys.key("open_journal"),_journal)
	_button("收起沙盘  Esc",dismiss)
	shade.resized.connect(_place)
	_place()

func _place() -> void:
	var extent := get_viewport().get_visible_rect().size
	var factor := minf(1.2,minf((extent.x-28.0)/board.size.x,(extent.y-24.0)/board.size.y))
	board.scale = Vector2.ONE*factor
	board.position = (extent-board.size*factor)*0.5

func _button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	controls.add_child(button)
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_override("font",FONT)
	button.add_theme_font_size_override("font_size",17)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("233c40")
	style.border_color = Color("a58a5f")
	style.set_border_width_all(1)
	button.add_theme_stylebox_override("normal",style)
	button.pressed.connect(callback)
	return button

func present(parent: Node3D) -> void:
	devices = parent
	opened = true
	get_tree().paused = true
	show()
	_refresh()
	switch.grab_focus()

func dismiss() -> void:
	opened = false
	hide()
	get_tree().paused = false

func toggle() -> void:
	devices.turn_model()
	_refresh()

func _refresh() -> void:
	switch.text = "预览低潮" if devices._sample_high else "预览高潮"
	board.queue_redraw()

func _journal() -> void:
	devices.story.attach_journal(self)

func _input(event: InputEvent) -> void:
	if not opened or not event is InputEventKey or not event.pressed or event.echo: return
	if Keys.pressed(event, "open_journal"): _journal()
	elif event.keycode == KEY_ESCAPE: dismiss()
	elif Keys.pressed(event, "interact"): toggle()
	else: return
	get_viewport().set_input_as_handled()

func _line(a: String, b: String, tint: Color, bend := Vector2.ZERO) -> void:
	var points := PackedVector2Array([PLACES[a]])
	if bend != Vector2.ZERO: points.append(bend)
	points.append(PLACES[b])
	board.draw_polyline(points,tint,3,true)

func _text(value: String, at: Vector2, px: int, tint: Color, width := -1) -> void:
	board.draw_string(FONT,at,value,HORIZONTAL_ALIGNMENT_CENTER if width > 0 else HORIZONTAL_ALIGNMENT_LEFT,width,px,tint)

func _draw_map() -> void:
	if not opened: return
	var high: bool = devices._sample_high
	var dormant := Color("465e67")
	var west := dormant if high else COPPER
	var east := JADE if high else dormant
	board.draw_rect(Rect2(Vector2.ZERO,board.size),Color("13242c"))
	board.draw_rect(Rect2(Vector2.ZERO,board.size),COPPER,false,2)
	_text("检修沙盘    " + ("高潮" if high else "低潮"),Vector2(25,38),23,COPPER)
	_text("地形预览，不改变实际潮位",Vector2(550,35),17,DIM)
	for edge in ["AB","BG","GJ"]: _line(edge[0],edge[1],DIM)
	for edge in ["BC","CD","CI"]: _line(edge[0],edge[1],west)
	for edge in ["BE","EF","FH"]: _line(edge[0],edge[1],east)
	_line("D","I",west,Vector2(74,160))
	_line("F","B",DIM,Vector2(476,209))
	_text("手柄捷径",Vector2(41,141),15,west)
	_text("高架",Vector2(481,212),14,DIM)
	var status := {"A":"沙盘 · 遗书","B":"调节潮位","C":"地沟露出","D":"折流导向","I":"需拉 F 手柄",
		"E":"浮栈升起","F":"需清除 E 守卫","H":"回信匣","G":"需在 I 泄压","J":"灯机 · 坊主"}
	if high:
		for id in ["C","D","I"]: status[id] = "地沟淹没"
	else:
		status["E"] = "浮栈沉下"
		status["F"] = "高架可达 · 断电"
		status["H"] = "花园断路"
	for id: String in PLACES:
		var tint := (west if id in ["C","D","I"] else (east if id in ["E","F","H"] else DIM))
		var box := Rect2(PLACES[id]-Vector2(68,29),Vector2(136,58))
		board.draw_rect(box,Color("192c35") if tint == dormant else Color("254046"))
		board.draw_rect(box,tint,false,1.6)
		_text(id+"  "+TITLES[id],box.position+Vector2(0,22),16,DIM if tint == dormant else tint,136)
		_text(status[id],box.position+Vector2(0,46),14,Color("b7c6c8"),136)
	_text("三角接口送往东侧工房。西侧回流槽淹没。" if high else "沿西沟取铜、调向。维修井需接通西向回流。",Vector2(0,416),17,JADE if high else COPPER,800)
	_text("F 手柄开启两条路。返程高架不受潮位影响，C 到 I 只能走低潮地沟。",Vector2(0,445),16,DIM,800)
