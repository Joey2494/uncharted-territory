extends Button
## Always shows the card's face. Its portrait is rendered once, without actor logic or rotation.
const VIEWER := preload("res://scenes/ui/bestiary_model_view.gd")
const ORNAMENT := preload("res://scenes/ui/bestiary_ornament.gd")
const GOLD := Color("c2a66c")
var record: Dictionary = {}
var number := 0
var entry_id := ""
var viewer: SubViewportContainer
var title_label: Label
var question: Label
var state_label: Label

func _ready() -> void:
	entry_id = str(record.get("id",""))
	var state := int(record.get("state",0))
	var reserved := bool(record.get("reserved",false))
	var known := state > 0 and not reserved
	disabled = reserved
	if reserved: focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(210,286)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = true
	for style in ["normal","hover","pressed","focus","disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0,0,0,0) if style == "focus" else Color("25251f" if style == "hover" else "1b1c19")
		box.border_color = Color("e5ca8a") if style != "normal" else (GOLD if known else Color("545044"))
		box.set_border_width_all(2 if style in ["hover","focus"] else 1)
		box.set_content_margin_all(0)
		add_theme_stylebox_override(style,box)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,12)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation",7)
	margin.add_child(column)
	var heading := HBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(heading)
	var folio := _label(heading,"Nº  %03d" % number,11,Color("948363"))
	folio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(heading,str(record.get("category","未分类")),11,Color("948363"))
	var image := Control.new()
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.custom_minimum_size.y = 174
	image.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(image)
	var plate := ORNAMENT.new()
	plate.study_plate = true
	image.add_child(plate)
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewer = VIEWER.new()
	viewer.portrait = true
	image.add_child(viewer)
	viewer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var available: bool = viewer.show_model(str(record.get("model_key","")),not known)
	question = _label(image,"?" if not known else ("—" if not available else ""),56,Color("c7b589"))
	question.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	question.add_theme_color_override("font_shadow_color",Color.BLACK)
	question.add_theme_constant_override("shadow_offset_x",2)
	question.add_theme_constant_override("shadow_offset_y",3)
	var separator := HSeparator.new()
	separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(separator)
	title_label = _label(column,str(record.get("name","无名生物")) if known else "未解锁",20,GOLD if known else Color("938b7a"))
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	state_label = _label(column,["?  未发现","◇  已发现","◆  已击败"][state],12,Color("948c76"))
	state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tooltip_text = "预留卡位" if reserved else title_label.text+" · 查看详情"

func _label(parent: Node, value: String, font_size: int, ink: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",ink)
	parent.add_child(label)
	return label
