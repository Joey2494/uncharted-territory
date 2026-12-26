extends CanvasLayer
const InputKeys = preload("res://scripts/integration/game_controls.gd")
## 暂停期间可核对本关手记。面板只返回本次操作，所有机关状态归关卡。
const FACE = preload("res://scenes/ui/hand_ledger_font.tres")
var answer: Callable
var introducing := false
var book: VBoxContainer
var controls: VBoxContainer
var scroll: ScrollContainer
var buttons: Array[Button] = []
var current := 0
var notes: Array = []
var index_button: Button

func label(parent: Control, line: String, size_px: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font",FACE)
	l.add_theme_font_size_override("font_size",size_px)
	l.add_theme_color_override("font_color",color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = InputKeys.text(line)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l

func box(bg:Color, tint:Color, margin:int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = tint
	b.set_border_width_all(1)
	b.set_corner_radius_all(4)
	b.set_content_margin_all(margin)
	return b

func show_options(title:String, body:String, options:Array, pages:Array, callback:Callable) -> void:
	layer = 108
	process_mode = Node.PROCESS_MODE_ALWAYS
	answer = callback
	notes = pages
	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color("090f14ae")
	add_child(veil)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = minf(650.0,get_viewport().get_visible_rect().size.x-36)
	panel.add_theme_stylebox_override("panel",box(Color("162422"),Color("bf995e"),20))
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",11)
	panel.add_child(col)
	var header := HBoxContainer.new()
	col.add_child(header)
	label(header,title,23,Color("ffd78a"))
	index_button = Button.new()
	index_button.text = "查阅手记  " + InputKeys.key("open_journal")
	index_button.pressed.connect(_switch)
	header.add_child(index_button)
	index_button.disabled = notes.is_empty()
	scroll = ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = minf(get_viewport().get_visible_rect().size.y*0.62,clampf(122.0 + 52*options.size()+18*body.count("\n"),236,450))
	col.add_child(scroll)
	controls = VBoxContainer.new()
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_theme_constant_override("separation",7)
	scroll.add_child(controls)
	var desc := label(controls,body,17,Color("f0e6cc"))
	desc.custom_minimum_size.y = 45
	desc.add_theme_constant_override("line_spacing",4)
	for i in options.size():
		var button := Button.new()
		button.text = ("  %d   " % (i+1) if i<9 else "        ") + str(options[i])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size.y = 42
		button.add_theme_stylebox_override("normal",box(Color("213432"),Color("46524a"),9))
		for k in ["hover","focus","pressed"]:
			button.add_theme_stylebox_override(k,box(Color("334b43"),Color("e5bc70"),9))
		button.add_theme_font_size_override("font_size",17)
		button.add_theme_color_override("font_color",Color("f6e7c5"))
		controls.add_child(button)
		button.pressed.connect(decide.bind(i))
		button.focus_entered.connect(func(): current = i)
		buttons.append(button)
	book = VBoxContainer.new()
	book.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(book)
	book.hide()
	for page: Dictionary in notes:
		if str(page.get("title","")).is_empty(): continue
		label(book,page.title,18,Color("e4bc78"))
		label(book,str(page.body)+"\n",16,Color("dedec7"))
	var footer := HBoxContainer.new()
	col.add_child(footer)
	label(footer,"↑ ↓ 选择    Enter 确认    数字键直选",14,Color("acc5b8"))
	var leave := Button.new()
	leave.text = "返回  Esc"
	leave.pressed.connect(decide.bind(-1))
	footer.add_child(leave)
	if not buttons.is_empty(): buttons[0].grab_focus()

func _switch() -> void:
	if notes.is_empty(): return
	book.visible = not book.visible
	controls.visible = not book.visible
	index_button.text = "返回机关  " + InputKeys.key("open_journal") if book.visible else "查阅手记  " + InputKeys.key("open_journal")
	scroll.scroll_vertical = 0
	if controls.visible and not buttons.is_empty(): buttons[current].grab_focus()

## 先让人物说完，留出观察场景的时间。战役继续保持暂停，面板销毁也会结束声音和计时。
func introduce(caption:String,clip:AudioStream) -> void:
	introducing=true
	var veil:Control=get_child(0)
	veil.hide()
	var bubble:=PanelContainer.new()
	bubble.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bubble.offset_left=-229
	bubble.offset_right=229
	bubble.offset_top=-161
	bubble.offset_bottom=-99
	bubble.add_theme_stylebox_override("panel",box(Color("101d23ef"),Color("cb9f61"),14))
	add_child(bubble)
	var line:=label(bubble,caption,18,Color("f1deb6"))
	line.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var voice:=AudioStreamPlayer.new()
	voice.stream=clip
	voice.bus="Voice" if AudioServer.get_bus_index("Voice")>=0 else "SFX"
	add_child(voice)
	voice.play()
	var tween:=create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_interval(clip.get_length()+.15)
	tween.tween_callback(func():
		introducing=false
		bubble.queue_free()
		veil.show()
		if not buttons.is_empty(): buttons[0].grab_focus())

func decide(index:int) -> void:
	if introducing or not answer.is_valid(): return
	var done := answer
	answer = Callable()
	hide()
	set_process_input(false)
	queue_free()
	done.call(index)

func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed: return
	if event.is_echo(): return
	var k: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	get_viewport().set_input_as_handled()
	if introducing: return
	if InputKeys.pressed(event,"open_journal") or k == KEY_TAB or (book.visible and k == KEY_ESCAPE): _switch()
	elif k == KEY_ESCAPE: decide(-1)
	elif book.visible:
		if k in [KEY_UP,KEY_DOWN]: scroll.scroll_vertical += 74 if k == KEY_DOWN else -74
	elif not buttons.is_empty():
		if k in [KEY_UP,KEY_DOWN,KEY_W,KEY_S,KEY_LEFT,KEY_RIGHT]:
			current = posmod(current + (1 if k in [KEY_DOWN,KEY_S,KEY_RIGHT] else -1),buttons.size())
			buttons[current].grab_focus()
		elif k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] or InputKeys.pressed(event,"interact"): decide(current)
		elif k >= KEY_1 and k <= KEY_9 and k-KEY_1 < buttons.size(): decide(k-KEY_1)
