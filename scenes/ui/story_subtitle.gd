extends Label
## 角色自语与战斗对白共用。让 Label 按最终宽度自行排版，避免用初始窄宽度缓存整列文字的高度。
const FONT := preload("res://scenes/ui/hand_paper_font.tres")
const FONT_SIZE := 17
const PADDING := 12.0

func mount(hud: Control, id: String, tint := Color("fff2cf")) -> void:
	name = id
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_theme_font_override("font", FONT)
	add_theme_font_size_override("font_size", FONT_SIZE)
	add_theme_color_override("font_color", tint)
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color(0.06, 0.055, 0.05, 0.9)
	backing.set_corner_radius_all(5)
	backing.content_margin_left = PADDING
	backing.content_margin_right = PADDING
	backing.content_margin_top = 6
	backing.content_margin_bottom = 6
	add_theme_stylebox_override("normal", backing)
	hide()
	hud.add_child(self)
	hud.resized.connect(_place)
	for element in [hud.hotbar, hud.get_node("CooldownBar")]:
		element.item_rect_changed.connect(_place, CONNECT_DEFERRED)

func _place() -> void:
	if not text.is_empty() and is_inside_tree(): set_line(text)

func set_line(caption: String) -> void:
	var hud: Control = get_parent()
	# 窄窗会把技能栏抬到快捷栏上方。先收窄字幕，避免将对白推到主角脸上。
	var bottom := hud.size.y - 12.0
	if hud.hotbar.is_visible_in_tree(): bottom = hud.hotbar.get_global_rect().position.y - 10.0
	var left: float = hud.hint_dock.reserved_rect.end.x + 10.0
	var right := hud.size.x - 12.0
	var skills: Control = hud.get_node("CooldownBar")
	if skills.is_visible_in_tree() and skills.get_global_rect().position.y < bottom:
		right = skills.get_global_rect().position.x - 10.0
	if right - left < 190.0: left = 12.0
	var limit := minf(490.0, minf(hud.size.x * 0.66, right - left))
	var natural := FONT.get_multiline_string_size(caption, HORIZONTAL_ALIGNMENT_CENTER, -1, FONT_SIZE).x
	size.x = minf(limit, maxf(180.0, ceilf(natural) + 2 * PADDING + 2.0))
	text = caption
	update_minimum_size()
	size.y = get_combined_minimum_size().y
	position.x = clampf((hud.size.x - size.x) * 0.5, left, right - size.x)
	position.y = maxf(8.0, minf(hud.size.y * 0.73 - size.y * 0.5, bottom - size.y))
