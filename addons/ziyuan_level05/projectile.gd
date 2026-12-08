extends Node3D
const Art = preload("art.gd")
const Sweep = preload("res://scenes/skills/enemy_attack_collision.gd")
var _source: WeakRef
var _target: WeakRef
var _direction := Vector3.FORWARD
var _life := 3.0
var _done := false
var speed := 8.0
var damage := 1
var drain := 0.0
var kind := "wick"
var _shape: SphereShape3D
var _rig: Node3D

func launch(source: Node3D, target: Node3D, direction: Vector3, attack_kind: String, amount: int, energy_drain := 0.0) -> void:
	_source = weakref(source)
	_target = weakref(target)
	_direction = direction.normalized()
	kind = attack_kind
	damage = amount
	drain = energy_drain
	add_to_group("l5_projectiles")
	_shape = SphereShape3D.new()
	_shape.radius = 0.36 if kind == "crown" else 0.14
	var silver := Art.material(Color("b1b8ae"), true)
	var ruby := Art.material(Color("cd374c"), false, true)
	if kind == "crown":
		_rig = Art.crown(self, Vector3.ZERO, 0.68, silver, ruby)
		speed = 8.0
		_life = 1.15
	elif kind == "shard":
		_rig = Art.rod(self, Vector3(0, -0.15, 0), Vector3(0, 0.27, 0), 0.09, silver, 0)
		speed = 9.0
	else:
		_rig = Art.ellipsoid(self, Vector3.ZERO, Vector3(0.18, 0.42, 0.18), Art.material(Color("ffe3a3"), false, true))
		speed = 7.5 if kind == "wick" else 8.5

func _physics_process(delta: float) -> void:
	if _done or _shape == null: return
	var source: Node = _source.get_ref() if _source else null
	var target: Node = _target.get_ref() if _target else null
	if not is_instance_valid(source) or not source.is_encounter_active() or not is_instance_valid(target) or target.is_dead():
		queue_free()
		return
	_life -= delta
	if _life <= 0:
		queue_free()
		return
	var end := global_position + _direction * speed * delta
	var hit := Sweep.sweep(self, global_position, end, _shape, [source.get_rid()])
	if not hit.is_empty():
		_done = true
		var receiver: Node = hit.collider
		if receiver == target:
			var accepted: bool = target.take_direct_damage(damage, source.global_position) if target.has_method("take_direct_damage") else target.take_damage(damage)
			if accepted: source.drain_target_energy(drain)
		elif receiver != null and receiver.is_in_group("breakable_cover") and receiver.has_method("take_damage"):
			receiver.take_damage(damage)
		hide()
		queue_free()
		return
	global_position = end
	if _rig != null: _rig.rotation.y += delta * (5.0 if kind == "crown" else 2.0)
