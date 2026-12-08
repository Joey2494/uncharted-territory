extends Button
## Ink markings share the native Button input and focus behavior.
var completed := false
var exploration := 1.0

func _ready() -> void:
	flat = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_theme_color_override("font_color", Color("3e2c1c"))
	add_theme_color_override("font_hover_color", Color("7c3525"))
	add_theme_color_override("font_focus_color", Color("7c3525"))
	add_theme_color_override("font_pressed_color", Color("281b12"))
	add_theme_color_override("font_disabled_color", Color("79634a"))
	add_theme_font_override("font", preload("res://scenes/ui/hand_paper_font.tres"))
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)

func _draw() -> void:
	var point := Vector2(size.x * 0.5, 9)
	var ink := Color("7b3925") if is_hovered() or has_focus() else Color("513a24")
	ink = Color("b3a17f").lerp(ink, exploration)
	draw_arc(point, 6, 0.14, TAU-0.12, 21, ink, 1.2, true)
	draw_line(point + Vector2(-11,0), point + Vector2(11,0), ink, 1, true)
	draw_line(point + Vector2(0,-10), point + Vector2(0,10), ink, 1, true)
	if completed and exploration > .9:
		draw_line(point + Vector2(12,-6), point + Vector2(12,5), ink, 1.3, true)
		draw_colored_polygon(PackedVector2Array([point+Vector2(12,-6), point+Vector2(21,-3), point+Vector2(12,0)]),ink)
	if is_hovered() or has_focus():
		draw_line(Vector2(12,size.y-2),Vector2(size.x-12,size.y-2),ink,1,true)
