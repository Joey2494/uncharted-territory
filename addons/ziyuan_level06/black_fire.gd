extends Node3D
## Owned by the furnace, but travels independently of the rotating mouth.
const Art = preload("art.gd")
const Sweep = preload("res://scenes/skills/enemy_attack_collision.gd")
var _shape := SphereShape3D.new()
var _speed := 8.5
var _age := 0.0
var _returns := false
var _direction: Vector3
var _turn_at := 0.0
var _flare: Node3D

func launch(direction: Vector3, returning: bool, distance: float) -> void:
	add_to_group("l6_projectiles")
	top_level = true
	global_position = get_parent().global_position + Vector3.UP * Sweep.PROJECTILE_HEIGHT
	_returns = returning
	_turn_at = clampf(distance + 1.45, 4.0, 10.5) / _speed
	_direction = direction
	_shape.radius = 0.35 if returning else 0.19
	_flare = Art.joint(self, "Flame", Vector3.ZERO)
	var ink := Art.material(Color("090614"))
	var rim := Art.material(Color("be4afd" if returning else "ff5423"), false, true)
	var r := _shape.radius
	Art.ellipsoid(_flare, Vector3.ZERO, Vector3(2, 2, 2.6) * r, ink)
	for i in 5:
		var offset := Vector3(cos(i * TAU / 5), sin(i * TAU / 5), 0) * r
		Art.rod(_flare, offset, offset * 0.55 + Vector3.BACK * r * 3.7, r * 0.32, rim, 0.0)
	look_at(global_position + direction)

func _physics_process(delta: float) -> void:
	var source := get_parent()
	if not source.is_encounter_active() or not source.has_live_target():
		queue_free()
		return
	_age += delta
	if _age > 3.0:
		queue_free()
		return
	var step := _direction * _speed * delta
	if _returns and _age >= _turn_at:
		var home: Vector3 = source.global_position + Vector3.UP * Sweep.PROJECTILE_HEIGHT - global_position
		if home.length() <= step.length():
			queue_free()
			return
		step = home.normalized() * step.length()
		look_at(global_position + step)
	_flare.rotation.z += delta * 9
	var hit := Sweep.sweep(self, global_position, global_position + step, _shape, [source.get_rid()])
	if hit.is_empty():
		global_position += step
		return
	if is_instance_valid(hit.collider):
		if hit.collider == source._target:
			source.strike(8.0 if _returns else 0.0)
		elif hit.collider.is_in_group("breakable_cover") and hit.collider.has_method("take_damage"):
			hit.collider.take_damage(source.definition.damage)
	queue_free()
