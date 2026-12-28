extends Node
const Keys = preload("res://scripts/integration/game_controls.gd")
## UI-only projections of the inventory's existing interaction selection.
var dock: Node
var hud: Control
var host: Node
var target: Node3D
var feedback_visible := false
var interaction: PanelContainer
var action: PanelContainer
var map_tip: PanelContainer
var _last_target_id := 0
var _intro := 0.0

func _ready() -> void:
	dock = get_parent()
	hud = dock.hud
	host = dock.host
	process_priority = 30
	interaction = _bubble()
	action = _bubble()
	map_tip = _bubble()

func _bubble() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = 12
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025,0.03,0.023,0.94)
	style.border_color = Color("bc9b59")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel",style)
	hud.add_child(panel)
	panel.hide()
	return panel

static func has_keys(text: String) -> bool:
	var regex := RegEx.new()
	regex.compile("(?:按\\s*|\\[)(?:Space|SPACE|Enter|Esc|Tab|空格|[A-Z])")
	return regex.search(text) != null

func _copy(panel: PanelContainer, keys: Array, text: String) -> void:
	var scale_factor: float = dock._text_scale()
	var viewport_width := hud.get_viewport_rect().size.x
	var signature := str(keys)+text+str(scale_factor)+str(viewport_width)
	if panel.get_meta("copy","") == signature: return
	panel.set_meta("copy",signature)
	for child in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gap := roundi(5*scale_factor)
	row.add_theme_constant_override("separation",gap)
	panel.add_child(row)
	var frame := panel.get_theme_stylebox("panel") as StyleBoxFlat
	frame.set_content_margin_all(6*scale_factor)
	var key_width := 0.0
	for key in keys:
		var cap := PanelContainer.new()
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var style := StyleBoxFlat.new()
		style.bg_color = Color("28251d")
		style.border_color = Color("a58a50")
		style.set_border_width_all(1)
		style.set_corner_radius_all(4)
		style.content_margin_left = 5*scale_factor
		style.content_margin_right = 5*scale_factor
		style.content_margin_top = 2*scale_factor
		style.content_margin_bottom = 2*scale_factor
		cap.add_theme_stylebox_override("panel",style)
		var glyph := Label.new()
		glyph.text = key
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glyph.add_theme_font_size_override("font_size",roundi(14*scale_factor))
		glyph.add_theme_color_override("font_color",Color("f1dba2"))
		cap.add_child(glyph)
		row.add_child(cap)
		key_width += cap.get_combined_minimum_size().x+gap
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",roundi(14*scale_factor))
	label.add_theme_color_override("font_color",Color("f3ce78"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	var font := label.get_theme_font("font")
	var natural := font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x
	var max_width := minf(360*scale_factor,viewport_width*0.44)
	var text_width := minf(ceilf(natural)+1,maxf(48*scale_factor,max_width-key_width-12*scale_factor))
	label.custom_minimum_size.x = text_width
	label.size.x = text_width
	_measure(panel)

func _measure(panel: Control) -> Vector2:
	# Reset old long-content dimensions before measuring the new wrapped label.
	for i in 3:
		dock._sort_tree(panel)
		panel.size = panel.get_combined_minimum_size()
	return panel.size

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_node_ready(): _hide()

func _hide() -> void:
	for panel in [interaction,action,map_tip]: panel.hide()
	feedback_visible = false

func _process(delta: float) -> void:
	_hide()
	if not dock.is_running() or not is_instance_valid(host) or host.get("_items") == null: return
	var quest: Control = hud.get_node_or_null("LevelObjective")
	var items: Node = host._items
	target = items._get_nearest_interaction_target()
	if is_instance_valid(target):
		var text := "交互"
		if target.has_method("get_display_name"):
			text = "拾取 "+target.get_display_name()
			if "quantity" in target: text += " ×%d" % target.quantity
		elif target.has_method("get_interaction_prompt"):
			var prompt: String = target.get_interaction_prompt()
			# The key cap replaces only the marker; names, actions and restrictions
			# remain together, with the existing responsive label handling wrapping.
			var cap := "[" + Keys.key("interact") + "]"
			var lines := prompt.split("\n")
			for i in lines.size():
				lines[i] = lines[i].strip_edges().trim_prefix("[E]").trim_prefix(cap).strip_edges()
			text = "\n".join(lines).strip_edges()
		var special := target.is_in_group("combat_story_interaction")
		interaction.get_theme_stylebox("panel").border_color = Color("ffda55") if special else Color("98a699")
		if host.level_id == 1:
			var guide = host.get_node_or_null("RunBindings/TutorialController")
			var puzzle = host._dungeon.get_node_or_null("RunePuzzle")
			if guide != null and not guide._skipped and puzzle != null and not puzzle.is_solved() and puzzle.is_ancestor_of(target) and guide._idle >= guide.STALL and not hud.has_feedback_message():
				text = "对照交接簿"
			if target.get_instance_id() != _last_target_id:
				_last_target_id = target.get_instance_id()
				_intro = 0.0
			_intro = minf(1.0,_intro+delta*3.0)
			interaction.modulate.a = 0.65+0.35*_intro
		_copy(interaction,[Keys.key("interact")],Keys.text(text))
		var anchor: Vector3 = host._player.global_position+Vector3.UP*2.65 if items.in_combat() or host.level_id == 2 else target.global_position+Vector3.UP*1.5
		if target.has_meta(&"interaction_anchor"):
			anchor = target.to_global(target.get_meta(&"interaction_anchor"))
		interaction.visible = place_world(interaction,anchor)
	# 只有明确的闪避预警使用行动气泡。其余反馈保留原文，
	# 例如说明取样后可按 E 拾取补给，或路线里包含 Tab。
	var feedback: String = hud._feedback_active.get("text","")
	var dodge := Keys.key("dodge")
	if int(hud._feedback_active.get("priority",0)) >= 80 and (feedback.contains("按 "+dodge) or feedback.contains("按空格")):
		_copy(action,[Keys.key("dodge")],feedback.replace("按 "+dodge,"").replace("按空格",""))
		feedback_visible = place_world(action,host._player.global_position+Vector3.UP*2.2)
		action.visible = feedback_visible
	var button: Button = hud.get_node("LevelObjective/%MapButton")
	if (host.level_id != 1 or (not interaction.visible and not action.visible and hud._tutorial_message.is_empty())) and not button.disabled and (button.is_hovered() or button.has_focus()):
		_copy(map_tip,[Keys.key("open_map")],"打开地图")
		map_tip.visible = place_screen(map_tip,Vector2(quest.get_global_rect().end.x,button.get_global_rect().get_center().y),dock.obstacles())

func place_world(panel: Control, point: Vector3) -> bool:
	var camera: Camera3D = host._dungeon.get_node("Camera3D")
	if camera.is_position_behind(point): return false
	var screen := camera.unproject_position(point)
	if not hud.get_viewport_rect().has_point(screen): return false
	return place_screen(panel,screen,dock.obstacles())

func place_screen(panel: Control, point: Vector2, obstacles: Array) -> bool:
	obstacles.append_array(dock.visible_hints(panel))
	panel.scale = Vector2.ONE
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var size: Vector2
	if panel.has_meta("copy"):
		size = _measure(panel)
	else:
		# Existing tutorial/context cards retain their own content-based minima.
		if panel is Container:
			for i in 2: dock._sort_tree(panel)
		size = panel.get_combined_minimum_size()
	var bounds: Rect2 = hud.get_viewport_rect().grow(-8)
	var candidates := [point-Vector2(size.x*0.5,size.y+12),point+Vector2(18,-size.y*0.5),point-Vector2(size.x+18,size.y*0.5),point+Vector2(-size.x*0.5,20)]
	# A multiline prompt may fit beside the quest panel even when the four
	# centered placements collide. Slide along obstacle edges, keeping it local.
	var slides: Array[Vector2] = []
	for obstacle: Rect2 in obstacles:
		for y in [point.y-size.y-12, point.y+20]:
			for x in [obstacle.end.x+1, obstacle.position.x-size.x-1]:
				var position := Vector2(x,y)
				if (position+size*0.5).distance_to(point) < maxf(400,size.x): slides.append(position)
	slides.sort_custom(func(a: Vector2,b: Vector2) -> bool: return (a+size*0.5).distance_squared_to(point) < (b+size*0.5).distance_squared_to(point))
	candidates.append_array(slides)
	for position: Vector2 in candidates:
		var rect := Rect2(position,size)
		if not bounds.encloses(rect): continue
		var clear := true
		for obstacle: Rect2 in obstacles:
			if rect.intersects(obstacle): clear = false
		for other in [interaction,action,map_tip]:
			if other != panel and other.visible and rect.intersects(other.get_global_rect()): clear = false
		if clear:
			panel.position = position
			panel.size = size
			return true
	return false
