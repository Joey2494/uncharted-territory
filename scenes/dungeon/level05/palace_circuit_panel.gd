extends CanvasLayer
## 在原有黑金菜单主题中绘制配灯盘。试流提供反馈，确认时才给实体门供光。

const Circuit = preload("res://scenes/dungeon/level05/palace_circuit.gd")
const THEME = preload("res://scenes/ui/menu_theme.tres")
const FONT = preload("res://scenes/ui/dungeon_font.tres")
const POINTS: Array[Vector2] = [
	Vector2(0.10, 0.50), Vector2(0.30, 0.27), Vector2(0.30, 0.76),
	Vector2(0.56, 0.50), Vector2(0.58, 0.13), Vector2(0.89, 0.25), Vector2(0.89, 0.79),
]

var circuit: Circuit
var valves: Array[Button] = []
var confirm_button: Button
var _root: Control
var _card: PanelContainer
var _graph: Control
var _result: Label
var _sample := -1
var _valve_marks: Dictionary[int, Vector2] = {}

func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.theme = THEME
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color("#110d0bdc")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	_card = PanelContainer.new()
	_root.add_child(_card)
	var padding := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		padding.add_theme_constant_override("margin_" + side, 14)
	_card.add_child(padding)
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	padding.add_child(scroll)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 6)
	scroll.add_child(stack)
	_label(stack, "配灯盘", 25)
	_label(stack, "用两枚止回夹截断王冠来光，同时保住救援灯和检修灯。分压井若仍有光，还能打开储烬间。", 17)
	_graph = Control.new()
	_graph.custom_minimum_size.y = 175
	_graph.mouse_filter = Control.MOUSE_FILTER_STOP
	stack.add_child(_graph)
	_graph.draw.connect(_draw_graph)
	_graph.gui_input.connect(_on_graph_input)
	_label(stack, "点编号放置或取回止回夹。无编号的管路不能夹断。", 14)
	var grid := HFlowContainer.new()
	stack.add_child(grid)
	for index in Circuit.VALVE_NAMES.size():
		var valve := _button(grid, "", _toggle.bind(index))
		valve.toggle_mode = true
		valves.append(valve)
	_result = _label(stack, "", 16)
	var actions := HFlowContainer.new()
	stack.add_child(actions)
	_button(actions, "试流", _probe)
	confirm_button = _button(actions, "确认定线", _commit)
	_button(actions, "离台", close)
	get_viewport().size_changed.connect(_fit_card)
	_fit_card()
	_root.hide()

func _fit_card() -> void:
	var viewport := get_viewport().get_visible_rect().size
	var extent := Vector2(minf(viewport.x - 32.0, 860.0), minf(viewport.y - 36.0, 492.0))
	_card.position = (viewport - extent) * 0.5
	_card.size = extent

func is_open() -> bool:
	return _root != null and _root.visible

func open() -> bool:
	if is_open() or get_tree().paused:
		return false
	_root.show()
	get_tree().paused = true
	_sample = -1
	_refresh("已使用 %d / 2 枚止回夹。可反复试流。" % circuit.clamp_count())
	valves[0].grab_focus()
	return true

func close() -> void:
	if not is_open(): return
	_root.hide()
	get_tree().paused = false

func _toggle(index: int) -> void:
	if not is_open(): return
	var changed := circuit.toggle(index)
	if changed: _sample = -1
	_refresh("已使用 %d / 2 枚止回夹。" % circuit.clamp_count() if changed else "两枚止回夹都用了。先取回一枚。")

func _probe() -> void:
	if not is_open(): return
	_sample = circuit.flow(circuit.clamps)
	var outputs: Array[String] = []
	for node in [Circuit.NodeId.RESCUE, Circuit.NodeId.SERVICE, Circuit.NodeId.CROWN, Circuit.NodeId.WELL]:
		outputs.append(Circuit.NAMES[node] + ("有光" if circuit.is_lit(_sample, node) else "无光"))
	_refresh(" · ".join(outputs))

func _commit() -> void:
	if not is_open(): return
	_probe()
	var result := _result.text
	if circuit.commit():
		_refresh(result + ("\n定线成功。主路和储烬间都已供光。" if circuit.store_lit else "\n定线成功。祭灯所主路已供光。"))
	else:
		_refresh(result + "\n定线失败。请检查两盏灯和王冠，再调整止回夹。")

func _refresh(message: String) -> void:
	for index in valves.size():
		var clamped := circuit.is_clamped(index)
		valves[index].text = "%d %s · %s" % [index + 1, Circuit.VALVE_NAMES[index], "已夹断" if clamped else "通"]
		valves[index].set_pressed_no_signal(clamped)
	_result.text = message
	_graph.queue_redraw()

func _draw_graph() -> void:
	var size := _graph.size
	_graph.draw_rect(Rect2(Vector2.ZERO, size), Color("#1f1b17"))
	_valve_marks.clear()
	for link: Vector3i in Circuit.LINKS:
		var path := PackedVector2Array([POINTS[link.x] * size])
		if link.z == 5:
			# 这条检修支管从图框外侧绕过分压井，不与中间回管相接。
			path.append(Vector2(0.42, 0.94) * size)
			path.append(Vector2(0.97, 0.94) * size)
			path.append(Vector2(0.97, 0.25) * size)
		path.append(POINTS[link.y] * size)
		var direction := (path[-1] - path[-2]).normalized()
		path[0] += (path[1] - path[0]).normalized() * 25.0
		path[-1] -= direction * 29.0
		var severed := circuit.is_clamped(link.z)
		var color := Color("#b25040") if severed else (Color("#f1bc65") if _sample >= 0 and circuit.is_lit(_sample, link.x) else Color("#908378"))
		_graph.draw_polyline(path, color, 2.0, true)
		var arrow := path[-1]
		_graph.draw_line(arrow, arrow - direction.rotated(-0.52) * 9.0, color, 2.0, true)
		_graph.draw_line(arrow, arrow - direction.rotated(0.52) * 9.0, color, 2.0, true)
		if link.z >= 0:
			var middle := path[1].lerp(path[2], 0.54) if path.size() > 2 else path[0].lerp(path[1], 0.51)
			_valve_marks[link.z] = middle
			_graph.draw_circle(middle, 10.0, Color("#29201a"))
			_graph.draw_string(FONT, middle + Vector2(-10, 5), "%d×" % (link.z + 1) if severed else str(link.z + 1), HORIZONTAL_ALIGNMENT_CENTER, 20, 13, color)
	for index in POINTS.size():
		var at: Vector2 = POINTS[index] * size
		var lit := _sample >= 0 and circuit.is_lit(_sample, index)
		var box := Rect2(at - Vector2(29, 11), Vector2(58, 22))
		_graph.draw_rect(box, Color("#423220") if lit else Color("#322923"))
		_graph.draw_rect(box, Color("#edc080") if lit else Color("#796f60"), false, 1)
		_graph.draw_string(FONT, at + Vector2(-29, 5), Circuit.NAMES[index], HORIZONTAL_ALIGNMENT_CENTER, 58, 14, Color("#e9dec2"))

func _on_graph_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		for index: int in _valve_marks:
			if event.position.distance_squared_to(_valve_marks[index]) <= 14.0 * 14.0:
				_toggle(index)
				_graph.accept_event()
				return

func _button(parent: Container, caption: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 31
	button.add_theme_font_size_override("font_size", 15)
	parent.add_child(button)
	button.pressed.connect(pressed)
	return button

func _label(parent: Container, caption: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = caption
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label

func _input(event: InputEvent) -> void:
	if is_open() and not event.is_echo() and (event.is_action_pressed("pause") or event.is_action_pressed("interact")):
		get_viewport().set_input_as_handled()
		close()
