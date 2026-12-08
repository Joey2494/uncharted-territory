extends RefCounted
## Presentation resources shared by the upgrade view and its cards.
const INK := Color("e4e2d6")
const MUTED := Color("9ba9ae")
const BRASS := Color("b39a68")
const EDGE := Color("e2c88e")
const COOL := Color("8cb8c4")
const FONT := preload("res://scenes/ui/dungeon_font.tres")

static func box(background: Color, border := Color("665d48"), padding := 16.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.set_content_margin_all(padding)
	return style

static func label(parent: Node, text: String, size := 16, ink := INK) -> Label:
	var view := Label.new()
	view.text = text
	view.add_theme_font_override("font",FONT)
	view.add_theme_font_size_override("font_size",size)
	view.set_meta("upgrade_font_size",size)
	view.add_theme_color_override("font_color",ink)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(view)
	return view

static func button(parent: Node, text: String, primary := false) -> Button:
	var view := Button.new()
	view.text = text
	view.custom_minimum_size.y = 44
	view.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	view.add_theme_font_override("font",FONT)
	view.add_theme_font_size_override("font_size",16)
	view.set_meta("upgrade_font_size",16)
	view.add_theme_color_override("font_color",Color("1b2428") if primary else INK)
	view.add_theme_color_override("font_hover_color",Color("1b2428") if primary else EDGE)
	view.add_theme_color_override("font_focus_color",Color("1b2428") if primary else EDGE)
	view.add_theme_color_override("font_pressed_color",Color("1b2428") if primary else INK)
	view.add_theme_stylebox_override("normal",box(Color("b39a68") if primary else Color("202c33"),BRASS,12))
	view.add_theme_stylebox_override("hover",box(Color("d1b77f") if primary else Color("2b3b44"),EDGE,12))
	view.add_theme_stylebox_override("pressed",box(Color("927b50") if primary else Color("111b22"),BRASS,12))
	view.add_theme_stylebox_override("disabled",box(Color("253037"),Color("4a5252"),12))
	view.add_theme_color_override("font_disabled_color",Color("7e898b"))
	var focus := box(Color(0,0,0,0),COOL,12)
	focus.set_border_width_all(2)
	view.add_theme_stylebox_override("focus",focus)
	parent.add_child(view)
	return view
