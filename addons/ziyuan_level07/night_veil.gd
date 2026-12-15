extends StaticBody3D
## The seal on the third lamp can be struck by normal weapons. It is not a species or a reward.
signal dispelled
const Art = preload("art.gd")
var hp := 4
var max_hp := 4
var _target: Node3D
var _aggro := true
var _clock := 0.0
var _cage := Node3D.new()

func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	add_to_group("l7_veils")
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.78
	shape.shape = sphere
	shape.position.y = 1.03
	add_child(shape)
	_cage.name = "Visuals"
	add_child(_cage)
	var art := Art.new()
	Art.drop(_cage,Vector3.UP*1.12,Vector3(1.43,1.95,1.43),art.abyss)
	for i in 7:
		var root := Art.joint(_cage,"Knot",Vector3.ZERO)
		root.rotation.y = i*TAU/7
		Art.stroke(root,[Vector3(0,0.04,0),Vector3(0.44,0.72,-0.67),Vector3(-0.34,1.2,-0.76),Vector3(0.08,1.77,-0.51),Vector3(0.31,2.41,0)], [0.02,0.17,0.105,0.18,0],art.iris,0.53)
		Art.spark(root,Vector3(0,1.42,-0.78),0.128,art.lilac)
	var health := preload("res://scenes/ui/enemy_health_label_3d.tscn").instantiate()
	health.name = "HealthLabel"
	health.minimum_width = 74
	health.fill_height = 7
	add_child(health)
	health.bind_health_source(self,hp,max_hp)

signal hp_changed(current: int, maximum: int)

func _process(delta: float) -> void:
	_clock += delta
	_cage.rotation.y = _clock*1.7

func is_dead() -> bool: return hp <= 0
func is_required_enemy() -> bool: return false
func is_encounter_active() -> bool: return can_process() and not is_dead() and not is_queued_for_deletion()

func take_direct_damage(amount: int, _at: Vector3) -> bool: return take_damage(amount)

func take_damage(amount: int) -> bool:
	if not is_encounter_active() or amount <= 0 or not is_instance_valid(_target) or _target.is_dead(): return false
	hp = maxi(0,hp-amount)
	hp_changed.emit(hp,max_hp)
	if hp == 0:
		set_deferred("collision_layer", 0)
		dispelled.emit()
		queue_free()
	return true
