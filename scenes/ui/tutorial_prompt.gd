extends PanelContainer
signal skip_requested
const REFERENCE = preload("res://scenes/tutorial/control_reference.gd")
const SHORT := {"move":"沿灯路前行","interact":"交互","attack":"攻击","spell":"切换后攻击","dodge":"闪避","heal":"恢复生命","rune":"强化攻击","rune_pickup":"拾取","skill":"使用技能","explore":"地图 · 手记","puzzle":"对照交接簿","combat":"观察巡守起手"}
const ICONS := {"move":"room","interact":"supply_cache","attack":"weapon_equipped","spell":"switch_weapon","dodge":"dodge","heal":"potion","rune":"attack_rune","rune_pickup":"attack_rune","skill":"energy","explore":"quest_target","puzzle":"quest_target","combat":"guard_rune"}
var _symbol: TextureRect
var _animation := 0.0
var _lesson := ""
var _keys: HBoxContainer
var _title: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 5
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035,0.062,0.064,0.92)
	style.border_color = Color("82c8bd")
	style.set_border_width_all(1)
	style.border_width_left = 3
	style.set_corner_radius_all(5)
	style.set_content_margin_all(6)
	add_theme_stylebox_override("panel",style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_symbol = TextureRect.new()
	_symbol.custom_minimum_size = Vector2(20,20)
	_symbol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_symbol.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_symbol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_symbol)
	_keys = HBoxContainer.new()
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keys.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_keys.add_theme_constant_override("separation",3)
	row.add_child(_keys)
	_title = Label.new()
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_title.add_theme_font_size_override("font_size",13)
	_title.add_theme_color_override("font_color",Color("e7f5ef"))
	row.add_child(_title)
	hide()

func set_dock_compact(_compact: bool, text_scale: float = 1.0) -> void:
	_title.add_theme_font_size_override("font_size",roundi(14*text_scale))
	for cap in _keys.get_children():
		cap.get_child(0).add_theme_font_size_override("font_size",roundi(13*text_scale))

func set_lesson(value: String, _directions: Array[String] = []) -> void:
	if value == _lesson: return
	_lesson = value
	for child in _keys.get_children():
		_keys.remove_child(child)
		child.queue_free()
	if not SHORT.has(value):
		hide()
		return
	_title.text = SHORT[value]
	_symbol.texture = load("res://assets/ui/%s.svg" % ICONS[value])
	_animation = 0.0
	for token in REFERENCE.LESSONS[value].keys:
		var cap := REFERENCE.keycap(token,12)
		cap.custom_minimum_size = Vector2(23,24)
		var style := cap.get_theme_stylebox("panel") as StyleBoxFlat
		style.content_margin_left = 6
		style.content_margin_right = 6
		_keys.add_child(cap)
	show()

func _process(delta: float) -> void:
	if not is_visible_in_tree() or get_tree().paused: return
	_animation = minf(2.6, _animation+delta)
	var amount := 0.82+0.18*sin(minf(_animation,1.0)*PI)
	_symbol.modulate.a = amount
