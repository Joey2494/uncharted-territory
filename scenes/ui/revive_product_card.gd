extends "res://scenes/ui/shop_product_card.gd"
## Visual variant only; purchase intent still uses the existing card contract.
func _init() -> void:
	super()
	custom_minimum_size.y = 208
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("201d14")
	frame.border_color = Color("b29355")
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(3)
	add_theme_stylebox_override("panel",frame)
	_icon.custom_minimum_size = Vector2(72,96)
	_name_label.add_theme_font_size_override("font_size",23)
	_name_label.add_theme_color_override("font_color",Color("e4c888"))
	_category.add_theme_color_override("font_color",Color("bca16e"))
	_summary.max_lines_visible = 3
	_summary.custom_minimum_size.y = 38
	_price.add_theme_color_override("font_color",Color("e4c888"))
	_buy.custom_minimum_size = Vector2(94,38)

func update_product(data: Dictionary) -> void:
	super.update_product(data)
	# Retain the accepted card artwork after each authoritative commerce refresh.
	_icon.custom_minimum_size = Vector2(72,96)
