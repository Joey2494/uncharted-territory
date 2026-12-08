extends PanelContainer
## A passive side card; no input capture, modal state or combat pause.
const Catalog = preload("res://data/enemy_codex.gd")
const VIEWER = preload("res://scenes/ui/bestiary_model_view.gd")
const FONT = preload("res://scenes/ui/dungeon_font.tres")
const DURATION := 4.0
var current_id := ""
var remaining := 0.0
var portrait: SubViewportContainer
var enemy_name: Label
var role: Label

func _ready() -> void:
	name = "EnemyCodexUnlockCard"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	add_theme_font_override("font", FONT)
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("191d20f2")
	frame.border_color = Color("c2a66c")
	frame.set_border_width_all(1)
	frame.border_width_left = 3
	frame.set_corner_radius_all(6)
	frame.set_content_margin_all(12)
	add_theme_stylebox_override("panel", frame)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	portrait = VIEWER.new()
	portrait.portrait = true
	portrait.custom_minimum_size = Vector2(72, 104)
	row.add_child(portrait)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation", 5)
	row.add_child(copy)
	_label(copy, "图鉴已解锁", 13, Color("c2a66c"))
	enemy_name = _label(copy, "", 21, Color("eee2c8"))
	role = _label(copy, "", 13, Color("b3b0a2"))
	_label(copy, "首次击败  ·  B 查看图鉴", 12, Color("c2a66c"))
	_ignore_input(self)
	get_viewport().size_changed.connect(_layout)
	_layout()
	hide()

func _label(parent: Node, value: String, font_size: int, ink: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	parent.add_child(label)
	return label

func _ignore_input(node: Node) -> void:
	if node is Control: node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children(): _ignore_input(child)

func _layout() -> void:
	var viewport_size := get_viewport_rect().size
	var width := minf(316, viewport_size.x - 24)
	position = Vector2(viewport_size.x - width - 12, viewport_size.y * 0.34)
	size = Vector2(width, 132)

func present(id: String) -> void:
	current_id = id
	remaining = DURATION
	modulate.a = 1.0
	var data := Catalog.entry(id)
	enemy_name.text = data.name
	role.text = "第%d关 · %s" % [data.level, data.role]
	show()
	portrait.show_model("campaign:" + id, false)
	_layout()

func advance(delta: float) -> void:
	if current_id.is_empty(): return
	remaining = maxf(0, remaining - delta)
	modulate.a = minf(1, remaining / 0.35)
	if remaining <= 0:
		current_id = ""
		hide()
