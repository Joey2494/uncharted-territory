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
	if host._run_state != host.RunState.PLAYING or not controller.player.can_process() or controller.player.is_dead() or host._is_dungeon_modal_open() or hud.has_feedback_message() or not hud._nearby_prompt.is_empty():
		hide()
		return
	if not hud._tutorial_message.is_empty():
		hide()
		return
	if controller.items.in_combat() and step not in ["attack","dodge"]:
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
		"explore": target = hud.get_node_or_null("LevelObjective/%MapButton")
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
				location = controller.player.global_position+direction.normalized()*2.0+Vector3.UP*0.15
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
			var marker := Rect2(_point-Vector2(20,20),Vector2(40,40))
			if not hud.get_viewport_rect().grow(-12).encloses(marker):
				hide()
				return
			for obstacle: Rect2 in hud.hint_dock.obstacles():
				if obstacle.intersects(marker):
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

func _draw() -> void:
	if step.is_empty(): return
	var envelope := minf(1.0,_clock/0.25)*clampf((2.6-_clock)/0.4,0.0,1.0)
	var color := Color(0.89,0.75,0.46,envelope*(0.45+0.2*sin(_clock*TAU)))
	if _world:
		var r := 10.0+2.0*sin(_clock*PI)
		draw_arc(_point,r,0,TAU,32,color,1.5,true)
		if step == "move":
			draw_polyline(PackedVector2Array([_point+Vector2(-4,1),_point+Vector2(0,-4),_point+Vector2(4,1)]),color,1.5,true)
		else:
			draw_line(_point+Vector2(-4,0),_point+Vector2(4,0),color,1.5,true)
			draw_line(_point+Vector2(0,-4),_point+Vector2(0,4),color,1.5,true)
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
