extends Control
## A single noninteractive pulse. No world nodes, materials or game state are changed.
var controller: Node
var step := ""
var _clock := 0.0
var _focus := Rect2()
var _point := Vector2.ZERO
var _world := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_priority = 40
	z_index = 9
	hide()

func present(value: String) -> void:
	if step == value: return
	step = value
	_clock = 0.0
	show()

func clear() -> void:
	step = ""
	hide()
	queue_redraw()

func _process(delta: float) -> void:
	if not is_instance_valid(controller):
		queue_free()
		return
	if step.is_empty(): return
	var host = controller.host
	var hud = controller.hud
	if host._run_state != host.RunState.PLAYING or not controller.player.can_process() or controller.player.is_dead() or host._is_dungeon_modal_open():
		hide()
		return
	if not hud.get_node("%TutorialPrompt").is_visible_in_tree():
		hide()
		return
	if controller.items.in_combat() and step not in ["attack","dodge","skill"]:
		hide()
		return
	_clock += delta
	if _clock >= controller.MIN_READ:
		hide()
		return
	_world = false
	var target: Control
	match step:
		"attack": target = hud.melee_cooldown
		"dodge": target = hud.dodge_cooldown
		"spell": target = hud.switch_cooldown
		"skill": target = hud.get_node("%CharacterCooldown")
		"heal": target = hud.hotbar.get_node_or_null("Slots/Slot1")
		"rune": target = hud.hotbar.get_node_or_null("Slots/Slot2")
		"explore":
			if "map" not in controller.completed:
				target = hud.get_node_or_null("LevelObjective/%MapButton")
		"move", "puzzle":
			var world = host.get_node("DungeonTest")
			var anchor = world.get_node_or_null("Doorways/CourtyardEntrance") if step == "move" else world.get_node_or_null("RunePuzzle")
			if anchor == null:
				hide()
				return
			var camera: Camera3D = world.get_node("Camera3D")
			var location: Vector3 = anchor.global_position+Vector3.UP
			var excluded: Array[RID] = [controller.player.get_rid()]
			if step == "move":
				var direction: Vector3 = anchor.global_position-controller.player.global_position
				direction.y = 0.0
				# 出生点向前两米仍落在玩家的投影内，往灯路方向多留出一个身位。
				location = controller.player.global_position+direction.normalized()*3.6+Vector3.UP*0.15
			if step == "puzzle":
				for name in ["MoonRune","SunRune","StarRune"]:
					var rune = anchor.get_node_or_null(name)
					if rune != null and rune.can_interact(controller.player):
						location = rune.global_position+Vector3.UP*1.4
						if rune is CollisionObject3D: excluded.append(rune.get_rid())
						break
			var start: Vector3 = controller.player.global_position+Vector3.UP*0.8
			var end := Vector3(location.x,start.y,location.z)
			if camera.is_position_behind(location) or not world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start,end,1,excluded)).is_empty():
				hide()
				return
			_point = camera.unproject_position(location)
			if not _fit_marker(hud):
				hide()
				return
			_world = true
	if not _world:
		if not is_instance_valid(target) or not target.is_visible_in_tree():
			hide()
			return
		_focus = target.get_global_rect().grow(3)
	show()
	queue_redraw()

func _fit_marker(hud: Control) -> bool:
	var bounds := hud.get_viewport_rect().grow(-12)
	var blocked: Array = hud.hint_dock.obstacles() + hud.hint_dock.visible_hints()
	# 方形窗口下灯路紧贴任务栏。只允许方向标记小幅左右偏移，符文标记仍对准实物。
	for dx in ([0, 16, -16] if step == "move" else [0]):
		var candidate := _point + Vector2(dx,0)
		var marker := Rect2(candidate-Vector2(15,15),Vector2(30,30))
		if not bounds.encloses(marker): continue
		if blocked.any(func(rect: Rect2): return rect.intersects(marker)): continue
		_point = candidate
		return true
	return false

func _draw() -> void:
	if step.is_empty(): return
	var envelope := minf(1.0,_clock/0.25)*clampf((controller.MIN_READ-_clock)/0.4,0.0,1.0)
	var color := Color(0.89,0.75,0.46,envelope*(0.45+0.2*sin(_clock*TAU)))
	if _world:
		var r := 10.0+2.0*sin(_clock*PI)
		if step == "move":
			draw_circle(_point,r,Color(0.035,0.062,0.064,envelope*0.8))
			color = Color(0.60,0.96,0.90,envelope)
			draw_polyline(PackedVector2Array([_point+Vector2(-5,2),_point+Vector2(0,-3),_point+Vector2(5,2)]),color,2.0,true)
		else:
			draw_line(_point+Vector2(-4,0),_point+Vector2(4,0),color,1.5,true)
			draw_line(_point+Vector2(0,-4),_point+Vector2(0,4),color,1.5,true)
		draw_arc(_point,r,0,TAU,32,color,1.5,true)
	elif step in ["attack","dodge","spell","skill"]:
		draw_arc(_focus.get_center(),minf(_focus.size.x,_focus.size.y)*0.5,-PI*0.5,TAU-PI*0.5,64,color,1.5,true)
	else:
		draw_style_box(_border(color),_focus)

func _border(color: Color) -> StyleBoxFlat:
	var border := StyleBoxFlat.new()
	border.bg_color = Color.TRANSPARENT
	border.border_color = color
	border.set_border_width_all(2)
	border.set_corner_radius_all(7)
	return border
