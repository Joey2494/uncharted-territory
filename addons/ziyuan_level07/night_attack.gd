extends Node3D
## Curved flights are swept segment by segment so even fast echoes stop at stone.
const Art = preload("art.gd")
const Characters = preload("res://scenes/player/character_catalog.gd")
const Sweep = preload("res://scenes/skills/enemy_attack_collision.gd")
var _origin: Vector3
var _direction: Vector3
var _distance: float
var _curve: float
var _age := 0.0
var _shape := SphereShape3D.new()
var _echo: Node3D
var _casting := {}
var _speed := 8.6

func launch(dir: Vector3, curve: float, distance: float, stolen := false) -> void:
	top_level = true
	var source := get_parent()
	_origin = source.global_position + Vector3.UP * Sweep.PROJECTILE_HEIGHT
	_direction = dir
	_distance = maxf(1.0, distance)
	_curve = curve
	_shape.radius = 0.36 if stolen else 0.21
	global_position = _origin
	var art := Art.new()
	if stolen:
		add_to_group("l7_echoes")
		global_position += _direction * _distance
		_steal(source._target, art)
		_speed = 12.5
	else:
		add_to_group("l7_stars")
		Art.spark(self,Vector3.ZERO,0.29,art.lilac if curve else art.moon)
		for i in 3:
			var offset := Vector3((i-1)*0.095,0,0.08)
			Art.stroke(self,[offset,offset+Vector3(0,0.08,0.31),offset+Vector3(0,-0.06,0.86-i*0.11)],[0.071,0.051,0],art.iris if curve else art.frost,0.69)
	look_at(global_position + _direction)

func _steal(target: Node3D, art: RefCounted) -> void:
	var kind: String = target.get("character_id") if target.get("character_id") != null else "knight"
	_echo = Characters.create_model(kind)
	_echo.name = "TakenShadow"
	add_child(_echo)
	_echo.position.y = -Sweep.PROJECTILE_HEIGHT
	_echo.rotation.y = PI
	_echo.scale.y = 0.09
	for part in _echo.find_children("*","MeshInstance3D",true,false):
		part.material_override = art.dusk
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var model := target.get_node_or_null("Visuals/Model")
	if model:
		var source_rig := model.find_child("Skeleton3D",true,false) as Skeleton3D
		var echo_rig := _echo.find_child("Skeleton3D",true,false) as Skeleton3D
		if source_rig and echo_rig:
			for i in echo_rig.get_bone_count():
				var bone := source_rig.find_bone(echo_rig.get_bone_name(i))
				if bone >= 0: echo_rig.set_bone_pose(i,source_rig.get_bone_pose(bone))
		for part in model.find_children("*","MeshInstance3D",true,false):
			# 回音洞会在整场战斗中收走影子。最后一发借影销毁时只恢复自己改过的网格。
			if part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: continue
			_casting[part] = part.cast_shadow
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Art.spark(self,Vector3(0,0.87,-0.34),0.13,art.lilac)

func _exit_tree() -> void:
	for part: Variant in _casting:
		if is_instance_valid(part): part.cast_shadow = _casting[part]
	_casting.clear()

func _physics_process(delta: float) -> void:
	var source := get_parent()
	if not source.is_encounter_active() or not source.has_live_target():
		queue_free()
		return
	_age += delta
	var pulling := _echo != null and _age < 0.5
	var travel := _speed * _age
	if _echo != null:
		# 正式回音洞用技能还击时，保留摄取影子的前半段，不额外发射回程弹。
		if not pulling and source.skill_echo:
			queue_free()
			return
		_echo.scale.y = lerpf(0.09,1.0,smoothstep(0.0,0.46,_age))
		travel = _distance * (1.0 - smoothstep(0,0.5,_age)) if pulling else _speed * (_age - 0.5)
	if travel > 23.0 or _age > 3.3:
		queue_free()
		return
	var side := _direction.cross(Vector3.UP)
	var bend := sin(PI * minf(1,travel/_distance)) * _curve
	var next := _origin + _direction * travel + side * bend
	if pulling:
		if not source.clear_path(global_position - Vector3.UP * Sweep.PROJECTILE_HEIGHT, next - Vector3.UP * Sweep.PROJECTILE_HEIGHT):
			queue_free()
			return
	else:
		var hit := Sweep.sweep(self,global_position,next,_shape,[source.get_rid()])
		if not hit.is_empty():
			if hit.collider == source._target: source.strike()
			elif is_instance_valid(hit.collider) and hit.collider.is_in_group("breakable_cover") and hit.collider.has_method("take_damage"):
				hit.collider.take_damage(source.definition.damage)
			queue_free()
			return
		if next.distance_squared_to(global_position) > 0.00001: look_at(next)
	global_position = next
