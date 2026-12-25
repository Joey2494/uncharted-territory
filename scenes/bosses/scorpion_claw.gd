extends AnimatableBody3D
## 两钳随模型关节移动，只参与受击查询。普通挥剑按 Boss 去重，钳命中有单独的传导比例。
const IMPACT = preload("res://assets/audio/sfx/universfield-combat-impact-352458.mp3")
const FX = preload("res://scenes/enemies/creature_fx.gd")
var _actor: CharacterBody3D
var _impact: AudioStreamPlayer3D
var _number: Label3D
var _float: Tween

func attach(actor: CharacterBody3D, socket: Node3D, target: CharacterBody3D) -> void:
	_actor = actor
	name = "PincerTarget"
	collision_layer = 4
	collision_mask = 0
	sync_to_physics = false
	socket.add_child(self)
	# 以钳掌、固定指和活动指的模型包围盒为基准，避开中央躯干的物理胶囊。
	var bounds := AABB()
	var first := true
	for piece in socket.get_parent().find_children("*", "MeshInstance3D", true, false):
		if not String(piece.name).begins_with("Palm") and not String(piece.name).contains("Pincer"): continue
		var local: Transform3D = socket.global_transform.affine_inverse() * piece.global_transform
		var box: AABB = local * piece.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	position = bounds.get_center()
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = bounds.size
	shape.shape = box_shape
	add_child(shape)
	if target:
		add_collision_exception_with(target)
		target.add_collision_exception_with(self)
	_impact = AudioStreamPlayer3D.new()
	_impact.stream = IMPACT
	_impact.bus = "SFX"
	_impact.unit_size = 18
	_impact.volume_db = -8
	add_child(_impact)
	_number = preload("res://scenes/dungeon/early/fittings.gd").tag(self, Vector3.UP, "")
	_number.name = "ClawDamage"
	_number.no_depth_test = true
	_number.modulate = Color("ffca6e")
	_number.hide()

func get_combat_actor() -> Node3D:
	return _actor

func take_hit_at(amount: int, from: Vector3) -> bool:
	if not _actor.can_process() or _actor.is_dead() or amount <= 0: return false
	var origin := Vector3(from.x, global_position.y, from.z)
	var ray := PhysicsRayQueryParameters3D.create(origin, global_position, 1)
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return false
	if not _actor.transmit_claw_hit(amount): return false
	FX.burst(_actor.get_parent(), global_position, Color("ffc964"), 0.75)
	_impact.play()
	if _float and _float.is_valid(): _float.kill()
	_number.text = "−%.1f" % (amount * 0.3)
	_number.position.y = 0.55
	_number.show()
	_float = create_tween()
	_float.tween_property(_number, "position:y", 1.5, 0.55)
	_float.tween_callback(_number.hide)
	return true
