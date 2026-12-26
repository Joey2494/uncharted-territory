extends Control
const Keys := preload("res://scripts/integration/game_controls.gd")
var actor: CharacterBody3D
var weapons: Node
var ability: Node
var status := ""
var duration := 0.0
var _key := ""
var _updating := true

func bind(player: CharacterBody3D) -> void:
	actor = player
	_key = Keys.key("reload_weapon")
	weapons = actor.get_node("WeaponLoadout")
	ability = actor.get_node("CharacterAbility")
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	weapons.reload_status.connect(_show_status)

func _show_status(reason: String) -> void:
	status = reason
	duration = 0.8
	queue_redraw()

func _process(delta: float) -> void:
	if not is_instance_valid(actor) or not is_visible_in_tree(): return
	if duration > 0: duration = maxf(0,duration - delta)
	var running: bool = duration > 0 or weapons.reload_remaining > 0 or weapons.charge_remaining > 0 or weapons.cast_lock > 0 or ability.is_focused()
	if running or _updating: queue_redraw()
	_updating = running

func _ring(point: Vector2, ratio: float, color: Color, caption: String) -> void:
	draw_circle(point,14,Color("151b23"))
	draw_arc(point,12,-PI/2,-PI/2+TAU*clampf(ratio,0.0,1.0),40,color,2.4,true)
	_label(point+Vector2(-5,5),_key,color)
	if not caption.is_empty(): _label(point + Vector2(19,5),caption,color)

func _label(at: Vector2, caption: String, tint: Color) -> void:
	var font := get_theme_default_font()
	draw_string_outline(font,at,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,15,5,Color.BLACK)
	draw_string(font,at,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,15,tint)

func _draw() -> void:
	if not is_instance_valid(actor) or actor.is_dead(): return
	if actor.character_id == "knight":
		var bar: Rect2 = get_parent().energy_bar.get_global_rect()
		var wait := maxf(weapons.charge_remaining,weapons.cast_lock)
		_ring(Vector2(bar.end.x-14,bar.end.y+16)-global_position,1.0-wait/12.0,Color("8bdcff"),str(ceili(wait)) if wait > 0.0 else "")
	if actor.character_id == "lan":
		if ability.is_focused():
			var origin := Vector2(size.x/2+182,18) if size.x >= 1200 else Vector2(size.x/2-100,158)
			draw_rect(Rect2(origin,Vector2(200,6)),Color("2c2519"))
			draw_rect(Rect2(origin,Vector2(200*ability.remaining/4,6)),Color("ffdb76"))
			_label(origin+Vector2(40,22),"专注 ×1.5    %.1f 秒" % ability.remaining,Color("ffdb76"))
		if weapons.reload_remaining > 0.0 or duration > 0:
			var camera := get_viewport().get_camera_3d()
			if not camera: return
			var point := camera.unproject_position(actor.global_position+Vector3.UP*1.8) + Vector2(30,0)
			var color := Color("ff8876") if status == "无法换弹" else (Color("b9bec5") if status == "已满" else Color("ffdb76"))
			_ring(point,1.0-weapons.reload_remaining/1.2,color,status if duration > 0 else "")
