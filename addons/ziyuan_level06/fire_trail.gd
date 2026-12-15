extends Node3D
## A single damage timer serves every overlapping ember of this trail.
const Art = preload("art.gd")
const SPACING := 0.48
const LIFETIME := 3.0
const RADIUS := 0.61
var _embers: Array[Node3D] = []
var _expires: Array[float] = []
var _age := 0.0
var _next_hit := 0.0
var _coal := Art.material(Color("630e08"), false, true)
var _spark := Art.material(Color("bc320a"), false, true)

func _ready() -> void:
	_coal.emission_energy_multiplier = 0.55
	_spark.emission_energy_multiplier = 0.94
	top_level = true
	add_to_group("l6_trails")
	global_transform = Transform3D.IDENTITY

func lay(at: Vector3) -> void:
	if _embers.is_empty():
		_drop(at)
		return
	var previous := _embers.back() as Node3D
	var p := previous.position
	while p.distance_to(at) >= SPACING:
		p = p.move_toward(at, SPACING)
		_drop(p)

func _drop(at: Vector3) -> void:
	var ember := Art.joint(self, "Cinder", at)
	var angle := 2.4 * _embers.size()
	ember.rotation.y = angle
	Art.facet(ember, Vector3.UP * 0.045, Vector3(1.27, 0.12, 1.22), _coal)
	for i in 3:
		var p := Vector3(cos(i * 2.1) * 0.27, 0.055, sin(i * 2.1) * 0.27)
		Art.rod(ember, p, p + Vector3(0.08, 0.26 + 0.095 * sin(i + angle), 0.06), 0.106, _spark, 0.0)
	_embers.append(ember)
	_expires.append(_age + LIFETIME)

func _physics_process(delta: float) -> void:
	var source := get_parent()
	if not source.is_encounter_active() or not source.has_live_target():
		queue_free()
		return
	_age += delta
	while not _expires.is_empty() and _expires.front() <= _age:
		_expires.pop_front()
		_embers.pop_front().queue_free()
	if _embers.is_empty():
		queue_free()
		return
	var target: Node3D = source._target
	for i in _embers.size():
		var ember := _embers[i]
		var size := clampf((_expires[i] - _age) * 3, 0.01, 1)
		ember.scale = Vector3(1, 0.9 + 0.25 * sin(_age * 13 + i), 1) * size
		if _age < _next_hit or target.global_position.distance_to(ember.position) > RADIUS * size: continue
		if not source.clear_path(ember.position, target.global_position): continue
		_next_hit = _age + 0.8
		target.take_damage(source.definition.trail_damage)
		return
