extends "res://scenes/enemies/encounter_actor.gd"

signal furnace_stopped(at: Vector3)
const Catalog = preload("catalog.gd")
const Visual = preload("visual.gd")
const Fire = preload("black_fire.gd")
const Trail = preload("fire_trail.gd")
var _trail: Trail
var _stopped := false
var armored_roll := false
signal armor_cracked

func _init() -> void:
	enemy_id = "night_smith"
	_chapter = "l6"
	_catalog = Catalog
	_elite_id = "charred_knight"
	_boss_id = "night_furnace"
	_bar_offset = 0.68
	_visual = Visual.new()

func _ready() -> void:
	_starts_alert = enemy_id != "night_smith"
	super._ready()

func _pursue() -> void:
	var visible_target := clear_path(global_position, _target.global_position)
	if not _aggro:
		# A worker feeds the furnace in place until approached or hit.
		if not visible_target or global_position.distance_to(_target.global_position) > 5.2: return
		_aggro = true
	_aim()
	if visible_target and _cooldown <= 0 and perform_attack(): return
	if is_boss() or _distance < definition.radius + 0.95: return
	_steer(visible_target)

func _choose_move() -> String:
	match enemy_id:
		"night_smith":
			if _distance < 1.85: return "scoop"
			if _distance <= 5.2: return "lunge"
		"slag_beast":
			if _distance <= 8.6: return "roll"
		"charred_knight":
			if _distance <= 2.48: return "press"
			if _distance <= 5.1: return "ram"
		"night_furnace":
			if boss_phase == 2: return ["gaze", "reflux", "breath"][_cycle % 3]
			return ["breath", "reflux"][_cycle % 2]
	return ""

func _move_available(id: String) -> bool:
	return id != "gaze" or boss_phase == 2

func _launch() -> void:
	_stopped = false
	match _move:
		"roll":
			_trail = Trail.new()
			add_child(_trail)
			_trail.lay(global_position)
		"breath":
			for i in [-1,0,1]: _fire(i * 0.275)
		"reflux": _fire(0, true)
		"gaze": _fire(-0.66)

func _fire(angle: float, returning := false) -> void:
	var bolt := Fire.new()
	add_child(bolt)
	bolt.launch(_direction.rotated(Vector3.UP, angle), returning, _distance)

func _active_tick(before: float, after: float) -> void:
	match _move:
		"breath":
			if before==0. and after>0. and boss_phase==2:
				for i in [-2,2]: _fire(i * 0.275)
		"lunge", "roll", "ram":
			if _stopped: return
			var speed := 12.0 if _move == "lunge" else 10.8
			var contact := move_and_collide(_direction * speed * (after - before))
			if _move == "roll": _trail.lay(global_position)
			_stopped = contact != null
			if _stopped and armored_roll and contact.get_collider() is StaticBody3D:
				armored_roll = false
				armor_cracked.emit()
			_contact(definition.radius + 0.43, definition.radius * 0.74, 0)
		"scoop":
			if after >= 0.07 and before < 0.25: _contact(1.37, 0.36, 0)
		"press":
			for i in 2:
				var peak := 0.15 + i * 0.72
				if after >= peak - 0.065 and before < peak + 0.065:
					_contact(1.84, 0.41, i)
		"gaze":
			for i in range(1, 7):
				var beat := i * 0.17
				if before < beat and after >= beat: _fire(-0.66 + i * 0.22)

func _clear_attacks() -> void:
	for node in get_children():
		if node is Fire or node is Trail:
			node.set_physics_process(false)
			node.hide()
			node.queue_free()
	_trail = null

func _incoming_damage(amount: int) -> int:
	if armored_roll: return 0
	return amount * 2 if enemy_id == "charred_knight" and phase == Phase.RECOVERY else amount

func _enter_second_phase() -> void:
	_visual.crack()
	state_changed.emit("炉壳裂开")

func _boss_defeated() -> void:
	furnace_stopped.emit(global_position)
