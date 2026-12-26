extends Node
## 只作用于第五关的现有首领栏，继续由 Main 管理复活、暂停、击破时的显隐。
const LAMPS := [&"king_left",&"king_right"]
var world: Node3D
var protection := 0.
var _layer: CanvasLayer
var _timers: Array[ProgressBar] = []
var _names: Array[Label] = []
var _halos: Array[TextureRect] = []
var _base_light := 0.
var _base_sun := 0.
var _on := false
var _age := 0.
var _header: Control
var _body_hp: ProgressBar

func begin() -> void:
	if not _layer: _build()
	_on = true
	_layer.show()
	var env: Environment = world.get_node("WorldEnvironment").environment
	_base_light = env.ambient_light_energy
	_base_sun = world.get_node("Sun").light_energy
	for i in 2:
		var lamp: Node3D = world.lamps[LAMPS[i]]
		if lamp.lifetime<=0.: lamp.start_timer(14.+i*2.)
	if world.throne_lamps_lit(): protect()
	if _header:
		_header.title_label.text = "日蚀王冠"
		_header.update_state("灯亮，冠才弱。只打金框内的王冠。")
	world.progression_feedback.emit("灯亮，冠才弱。只打王座前金框内的日蚀王冠。")
	advance(0.)

func protect() -> void: protection = 8.

func is_dark() -> bool:
	return not world.lamps.king_left.is_lit() and not world.lamps.king_right.is_lit()

func advance(delta: float) -> void:
	if not _on: return
	_age+=delta
	protection=maxf(0.,protection-delta)
	var lit:=0
	for i in 2:
		var lamp: Node3D=world.lamps[LAMPS[i]]
		lamp.tick(delta)
		if lamp.is_lit(): lit+=1
		var warn: bool=lamp.warning
		_halos[i].visible=warn
		if warn: _halos[i].modulate.a=.46+.29*sin(_age*8.)
		if _timers.is_empty(): continue
		_timers[i].value=lamp.charge
		_timers[i].self_modulate=Color("ff7855") if warn else Color("ffd57b")
		_names[i].text=("%s灯 %d秒" % ["西东"[i],ceili(lamp.time_left())]) if lamp.is_lit() else "%s灯 已熄" % "西东"[i]
		_names[i].modulate=Color("ff9062") if warn or not lamp.is_lit() else Color("ffdf9d")
	var env: Environment=world.get_node("WorldEnvironment").environment
	var blend:=1.-exp(-delta*5.)
	env.ambient_light_energy=lerpf(env.ambient_light_energy,_base_light*(.60+.34*lit),blend)
	var sun: DirectionalLight3D=world.get_node("Sun")
	sun.light_energy=lerpf(sun.light_energy,_base_sun*(.62+.30*lit),blend)
	var target: Node3D=world.combat.boss.crown_target
	var title: String=["王冠 · 减伤90%","攻击王冠","王冠 · 双倍伤害"][lit]
	if not world.ritual.faults.is_empty(): title="灯阵破损 · 修复地印"
	target.label.text=title

func finish() -> void:
	if not _on: return
	_on=false
	_layer.hide()
	var env: Environment=world.get_node("WorldEnvironment").environment
	env.ambient_light_energy=_base_light
	world.get_node("Sun").light_energy=_base_sun

func _bar(parent: Node, height: float) -> ProgressBar:
	var bar:=ProgressBar.new()
	bar.show_percentage=false
	bar.max_value=1.
	bar.step=.001
	bar.value=1.
	bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	bar.custom_minimum_size=Vector2(32,height)
	bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for role in ["background","fill"]:
		var style:=StyleBoxFlat.new()
		style.bg_color=Color("2a2c30") if role=="background" else Color.WHITE
		style.set_corner_radius_all(3)
		bar.add_theme_stylebox_override(role,style)
	parent.add_child(bar)
	return bar

func _caption(parent: Node,text:String) -> Label:
	var label:=Label.new()
	label.text=text
	label.add_theme_font_override("font",preload("res://scenes/ui/dungeon_font.tres"))
	label.add_theme_font_size_override("font_size",16)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _row(parent: Node, at:int) -> HBoxContainer:
	var row:=HBoxContainer.new()
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",8)
	parent.add_child(row)
	parent.move_child(row,at)
	return row

func _build() -> void:
	_layer=CanvasLayer.new()
	_layer.layer=3
	add_child(_layer)
	for i in 2:
		var halo:=TextureRect.new()
		var gradient:=GradientTexture2D.new()
		gradient.gradient=Gradient.new()
		gradient.gradient.colors=PackedColorArray([Color("ff9749"),Color("ff672200")])
		gradient.fill=GradientTexture2D.FILL_RADIAL
		gradient.fill_from=Vector2(float(i),.5)
		gradient.fill_to=Vector2(1.-i,.5)
		halo.texture=gradient
		halo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		halo.mouse_filter=Control.MOUSE_FILTER_IGNORE
		_layer.add_child(halo)
		halo.anchor_left=.91*i
		halo.anchor_right=.91*i+.09
		halo.anchor_bottom=1.
		halo.hide()
		_halos.append(halo)
	_header=world.get_node_or_null("../UILayer/BossHealthBar")
	if not _header: return
	var content:=_header.get_node("Padding/Content")
	var body:=_row(content,2)
	body.name="LightlessKingBody"
	_caption(body,"无光之王")
	_body_hp=_bar(body,7)
	_body_hp.self_modulate=Color("8994a2")
	_caption(body,"本体无效")
	var row:=_row(content,3)
	row.name="PalaceLampTimers"
	for i in 2:
		_names.append(_caption(row,""))
		_timers.append(_bar(row,7))
