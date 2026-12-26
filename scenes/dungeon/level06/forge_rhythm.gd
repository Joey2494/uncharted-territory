extends CanvasLayer
const Keys = preload("res://scripts/integration/game_controls.gd")
## 三个音组以停顿分开，组内每一下都来自一次按放。只按节奏分组，不考绝对速度。
const HOLD := 0.48
const BREAK := 0.62
const BLUE := Color("83dfdd")
const GOLD := Color("f1c787")
var cycle: Node
var panel := PanelContainer.new()
var head := Label.new()
var hint := Label.new()
var time_bar := ProgressBar.new()
var down := false
var held := 0.0
var silence := 0.0
var strikes := 0
var digits := ""
var long_tone := false

func build(owner_cycle:Node) -> void:
	cycle=owner_cycle
	layer=4
	add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left=-231
	panel.offset_right=231
	panel.offset_top=-171
	panel.offset_bottom=-89
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var box:=StyleBoxFlat.new()
	box.bg_color=Color("101c24f5")
	box.border_color=Color("b49260")
	box.set_border_width_all(1)
	box.set_corner_radius_all(6)
	box.content_margin_left=12
	box.content_margin_right=12
	box.content_margin_top=7
	box.content_margin_bottom=7
	panel.add_theme_stylebox_override("panel",box)
	var body:=VBoxContainer.new()
	panel.add_child(body)
	for line in [head,hint]:
		body.add_child(line)
		line.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		line.add_theme_font_override("font",preload("res://scenes/ui/dungeon_font.tres"))
		line.add_theme_font_size_override("font_size",18 if line==head else 15)
		line.add_theme_color_override("font_color",GOLD if line==head else Color("eadfc7"))
	body.add_child(time_bar)
	time_bar.custom_minimum_size.y=6
	time_bar.show_percentage=false
	time_bar.max_value=1.0
	time_bar.step=.001
	for key in ["background","fill"]:
		var skin:=StyleBoxFlat.new()
		skin.bg_color=BLUE if key=="fill" else Color("394a51")
		time_bar.add_theme_stylebox_override(key,skin)
	hide()

func _ready_at_wall() -> bool:
	return cycle.w.current=="G" and cycle.w.here().distance_to(cycle.art.KNOCK)<2.0

func clear() -> void:
	digits=""
	_reset_group()
	hide()

func _reset_group() -> void:
	down=false
	held=0.0
	strikes=0
	long_tone=false
	silence=0.0
	time_bar.value=0

func _notification(what:int) -> void:
	if what==NOTIFICATION_PAUSED and down:
		# 暂停界面会吃掉松键事件，丢弃中断的一位，保留已完成的位。
		_reset_group()
		cycle.art.reset_lights()

func _input(event:InputEvent) -> void:
	if not visible or not cycle.heard or get_tree().paused or not _ready_at_wall(): return
	if event is InputEventKey and (event.physical_keycode==KEY_Q or event.keycode==KEY_Q):
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo: cycle.replay()
		return
	if not event.is_action("interact"): return
	get_viewport().set_input_as_handled()
	if event.is_echo(): return
	if event.is_pressed() and not down:
		down=true
		held=0
		silence=0
	elif not event.is_pressed() and down:
		down=false
		if long_tone and (strikes>0 or held<HOLD):
			cycle.replay("长鸣要单独成组，等进度条走满再敲下一组。")
			return
		if not long_tone:
			if strikes>=5:
				cycle.replay("一组最多五响。等进度条走满，才会换到下一位。")
				return
			strikes+=1
			cycle.art.return_note(digits.length(),strikes-1,false)

func advance(dt:float) -> void:
	if not _ready_at_wall():
		if visible or cycle.heard:
			clear()
			cycle.cancel_echo()
		return
	if cycle.art.play_segment>=0:
		show()
		head.text="炉壁来音     %d / 3     ·     留意停顿和铆钉微光" % (cycle.segment+1)
		hint.text="一声一点，长鸣为零。等三组响完，再按 " + Keys.key("interact") + " 敲回。"
		return
	if not cycle.heard:
		hide()
		return
	show()
	if down:
		held+=dt
		time_bar.value=held/HOLD
		if held>=HOLD and not long_tone:
			long_tone=true
			cycle.art.return_note(digits.length(),0,true)
	elif long_tone or strikes>0:
		silence+=dt
		time_bar.value=silence/BREAK
		if silence>=BREAK:
			digits+=str(0 if long_tone else strikes)
			_reset_group()
			if digits.length()==3:
				var reply:=digits
				clear()
				cycle.submit_echo(reply)
				return
	head.text="回敲  %d / 3    ·    第 %d 位     %s" % [cycle.segment+1,digits.length()+1,"长鸣" if long_tone else "● ".repeat(strikes)]
	hint.text="轻点 " + Keys.key("interact") + " 连敲    长按为零    停到满格换位    Q 重听"
