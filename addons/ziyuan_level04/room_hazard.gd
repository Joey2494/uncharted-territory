extends Node3D
## 前摇由施法者提前标出，实体效果只在命中期生效。
const FX = preload("effects.gd")
const Collision = preload("res://scenes/skills/enemy_attack_collision.gd")
var _source: WeakRef
var _target: WeakRef
var kind := "heat"
var age := 0.0
var radius := 0.2
var hit := false
var visual: Node3D
var _blocked: Dictionary = {}
var _done := false
const SPOKES := 36
const REACH := 9.0
var _wave: MultiMesh
var _directions := PackedVector3Array()
var _limits: Array[Dictionary] = []
var _test_shape := SphereShape3D.new()
var _excluded: Array[RID] = []
func launch(source: Node3D, target: Node3D, mode: String, at: Vector3) -> void:
	_source = weakref(source)
	_target = weakref(target)
	kind = mode
	add_to_group("l4_hazards")
	global_position = at
	if not visual: prepare(mode)
	if source is CollisionObject3D: _excluded.append(source.get_rid())
	if target is CollisionObject3D: _excluded.append(target.get_rid())
	if kind == "heat":
		# 热浪发射后只查询每条射线的第一个掩体，玩家在波前的位置仍逐帧检测。
		for direction in _directions: _limits.append(_trace(direction,0.2))

func prepare(mode: String) -> void:
	kind = mode
	visual = Node3D.new()
	add_child(visual)
	if kind == "heat":
		_test_shape.radius = 0.18
		var shape := SphereMesh.new()
		shape.radius = 0.12
		shape.height = 0.45
		shape.radial_segments = 8
		shape.rings = 4
		shape.material = FX.mat(Color("ffac55"),true)
		_wave = MultiMesh.new()
		_wave.transform_format = MultiMesh.TRANSFORM_3D
		_wave.mesh = shape
		_wave.instance_count = SPOKES
		var particles := MultiMeshInstance3D.new()
		particles.multimesh = _wave
		particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.add_child(particles)
		for i in SPOKES:
			var a := i * TAU / SPOKES
			_directions.append(Vector3(sin(a),0,cos(a)))
			_wave.set_instance_transform(i,Transform3D(Basis.IDENTITY,_directions[i]*radius+Vector3.UP*0.35))
	else:
		_test_shape.radius = 0.65
		for i in 9:
			var dir := Vector3(sin(i * 2.4), 0, cos(i * 2.4))
			var thorn := FX.line(visual, dir * 0.3, dir * 0.8 + Vector3.UP * (0.8 + i % 3 * 0.2), FX.mat(Color("dbe1ba")), 0.12)
			(thorn.mesh as CylinderMesh).top_radius = 0
func _trace(direction: Vector3, start_radius: float) -> Dictionary:
	var origin := global_position + Vector3.UP*0.4
	var result := Collision.sweep(self,origin+direction*start_radius,origin+direction*REACH,_test_shape,_excluded)
	if not result.is_empty(): result.distance = origin.distance_to(result.position)
	return result

func _clear_path(point: Vector3) -> bool:
	var start := global_position + Vector3.UP*0.4
	var ray := PhysicsRayQueryParameters3D.create(start,Vector3(point.x,start.y,point.z),1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _physics_process(delta: float) -> void:
	if _done: return
	var source = _source.get_ref() if _source else null
	var target = _target.get_ref() if _target else null
	if not is_instance_valid(source) or not source.is_encounter_active() or not is_instance_valid(target) or target.is_dead():
		queue_free()
		return
	age += delta
	var offset: Vector3 = target.global_position - global_position
	offset.y = 0
	if kind == "heat":
		var previous := radius
		radius = minf(REACH,radius+delta*4.5)
		for i in SPOKES:
			if _blocked.has(i): continue
			var contact := _limits[i]
			if not contact.is_empty() and radius >= contact.distance:
				# 箱子可能在波前抵达前已被别的招式击碎，此时只重查该条射线。
				if not is_instance_valid(contact.collider) or (contact.collider is CollisionObject3D and (contact.collider.collision_layer & 1) == 0):
					contact = _trace(_directions[i],previous)
					_limits[i] = contact
				if not contact.is_empty() and radius >= contact.distance:
					_blocked[i] = true
					_wave.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO),Vector3.ZERO))
					if contact.collider is Node and contact.collider.is_in_group("breakable_cover"):
						contact.collider.take_damage(source.definition.damage)
						FX.burst(get_parent(),contact.position,Color("ffac55"),0.25)
					continue
			var at := _directions[i]*radius + Vector3.UP*(0.35 + sin(age*10+i)*0.12)
			_wave.set_instance_transform(i,Transform3D(Basis.IDENTITY,at))
		var distance := offset.length()
		if distance >= previous-0.4 and distance <= radius+0.4 and _clear_path(target.global_position):
			_damage(source,target)
			return
		if radius >= REACH: queue_free()
	else:
		if age <= delta:
			var at := global_position + Vector3.UP*0.8
			if not Collision.sweep(self,at,at,_test_shape,_excluded).is_empty():
				_done = true
				hide()
				queue_free()
				return
		visual.scale.y = minf(1, age / 0.16)
		if not hit and offset.length() <= 1.05 and _clear_path(target.global_position): _damage(source, target)
		if age >= 0.25: queue_free()
func _damage(source: Node3D, target: Node3D) -> void:
	hit = true
	_done = true
	if target.has_method("take_direct_damage"): target.take_direct_damage(source.definition.damage, global_position)
	else: target.take_damage(source.definition.damage)
	FX.burst(get_parent(), target.global_position + Vector3.UP * 0.5, Color("ffac55") if kind == "heat" else Color("dbe1ba"), 0.4)
	hide()
	queue_free()
