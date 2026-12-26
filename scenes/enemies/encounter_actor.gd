extends CharacterBody3D

signal hp_changed(current: int, maximum: int)
signal damage_received(amount: int)
signal died
signal enemy_died(enemy: Node3D)
signal reward_requested(source_id: String, coins: int)
signal attack_telegraphed(enemy_id: String, move_id: String, duration: float)
signal attack_started(enemy_id: String, move_id: String)
signal attack_resolved(enemy_id: String, move_id: String)
signal state_changed(message: String)
signal battle_started
signal phase_changed(phase: int)
signal dialogue_requested(speaker: String, text: String)

const Sweep = preload("res://scenes/skills/enemy_attack_collision.gd")
const Motion = preload("res://scenes/enemies/enemy_motion.gd")
var telegraph := preload("res://scenes/dungeon/depths/strike_warning.gd").new()
enum Phase { IDLE, WINDUP, ACTIVE, RECOVERY }

@export var enemy_id: String
var _chapter: String
var _catalog: Script
var _elite_id: String
var _boss_id: String
var _starts_alert := true
var _bar_offset := 0.0
@export var target_path := NodePath("../Player")
@export var start_active := false
@export var reward_source_id := ""
@export var health_override := 0
@export var damage_override := 0
var definition: Dictionary
var boss_name: String:
	get: return definition.get("name", "")
var hp := 1
var max_hp := 1
var move_speed := 0.0
var phase := Phase.IDLE
var boss_phase := 1
var _aggro := false
var _enabled := false
var _introduced := false
var _target: Node3D
var _visual: Node3D
var _flash := preload("res://scenes/ui/hit_flash_3d.gd").new()
var _remaining := 0.0
var _cooldown := 0.0
var _control := 0.0
var _slow := 0.0
var _weapon_slow := 0.0
var _weapon_factor := 1.0
var _move := ""
var _timing: Dictionary
var _cycle := 0
var _direction := Vector3.FORWARD
var _distance := 0.0
var _hits := {}

func _ready() -> void:
	definition = _catalog.definition(enemy_id)
	if definition.is_empty():
		push_error("Unknown encounter enemy: " + enemy_id)
		queue_free()
		return
	if health_override > 0: definition.hp = health_override
	if damage_override > 0: definition.damage = damage_override
	max_hp = definition.hp
	hp = max_hp
	move_speed = definition.speed
	collision_layer = 4
	collision_mask = 3
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var capsule := CapsuleShape3D.new()
	capsule.radius = definition.radius
	capsule.height = definition.height
	shape.shape = capsule
	shape.position.y = capsule.height * 0.5
	add_child(shape)
	Motion.setup(self,6 if _chapter=="l6" else 7,is_boss())
	_visual.name = "Visuals"
	_visual.enemy_id = enemy_id
	add_child(_visual)
	_flash.visual_root = NodePath("../Visuals")
	add_child(_flash)
	var health := preload("res://scenes/ui/enemy_health_label_3d.tscn").instantiate()
	health.name = "HealthLabel"
	health.position.y = capsule.height + 0.68
	health.elite = is_boss() or enemy_id == _elite_id
	health.show_before_aggro = true
	health.minimum_width = 100 if health.elite else 82
	health.maximum_width = 154 if is_boss() else 116
	health.fill_height = 8
	add_child(health)
	health.bind_health_source(self, hp, max_hp)
	telegraph.setup(self)
	if is_boss(): health.position.y += _bar_offset
	if _target == null: bind_target(get_node_or_null(target_path))
	if reward_source_id.is_empty(): reward_source_id = _chapter + ":" + str(get_instance_id())
	add_to_group(_chapter + "_enemies")
	add_to_group("camera_targets")
	if enemy_id == _elite_id:
		add_to_group("elite_enemies")
		set_meta("is_elite", true)
	if is_boss():
		add_to_group("bosses")
		set_meta("preserves_corpse", true)
		set_meta("camera_radius", 1.8)
		set_meta("camera_height", 4.4)
	if has_live_target(): _aim()
	set_encounter_active(start_active)

func bind_target(target: Node3D) -> bool:
	if not is_instance_valid(target) or not target.has_method("is_dead") or not target.has_method("take_damage"): return false
	_target = target
	return true

func is_boss() -> bool: return enemy_id == _boss_id
func is_dead() -> bool: return hp <= 0
func is_required_enemy() -> bool: return true
func is_encounter_active() -> bool: return _enabled and not is_dead() and can_process()
func is_camera_threat() -> bool: return is_encounter_active()
func has_live_target() -> bool:
	return is_instance_valid(_target) and _target.is_inside_tree() and not _target.is_dead()

func set_encounter_active(active: bool) -> void:
	if is_dead(): return
	if not is_node_ready() and definition.is_empty():
		start_active = active
		return
	_enabled = active
	collision_layer=4 if active else 0
	_aggro = active and _starts_alert
	_control = 0
	_slow = 0
	_weapon_slow = 0
	_reset_attack()
	_visual.pose(0, 0, 0, 0)
	process_mode = PROCESS_MODE_INHERIT if active else PROCESS_MODE_DISABLED
	if active and is_boss() and not _introduced:
		_introduced = true
		battle_started.emit()
		dialogue_requested.emit(_catalog.DIALOGUE.speaker, _catalog.DIALOGUE.intro)

func _reset_attack() -> void:
	telegraph.clear()
	_clear_attacks()
	phase = Phase.IDLE
	_remaining = 0
	_move = ""
	_cooldown = definition.reaction
	velocity = Vector3.ZERO

func clear_path(from: Vector3, to: Vector3) -> bool:
	var offset := Vector3.UP * Sweep.PROJECTILE_HEIGHT
	var ray := PhysicsRayQueryParameters3D.create(from + offset, to + offset, 1, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _aim() -> void:
	_face(_target.global_position)

func _face(point: Vector3) -> void:
	var offset := (point - global_position) * Vector3(1, 0, 1)
	_distance = offset.length()
	if _distance > 0.001: _direction = offset.normalized()
	var yaw := atan2(-_direction.x, -_direction.z) - global_rotation.y
	if is_boss():
		_visual.body.rotation.y = yaw
	else:
		_visual.rotation.y = yaw

func _physics_process(delta: float) -> void:
	if not is_encounter_active(): return
	if not has_live_target():
		if phase != Phase.IDLE or not _move.is_empty(): _reset_attack()
		_visual.pose(0, 0, 0, delta)
		return
	if _target.has_meta("arrival_protection"): return
	_slow = maxf(0, _slow - delta)
	_weapon_slow = maxf(0, _weapon_slow - delta)
	velocity = Vector3.ZERO
	if _control > 0:
		_control = maxf(0, _control - delta)
	elif phase == Phase.IDLE:
		_cooldown = maxf(0, _cooldown - delta)
		_pursue()
	else:
		var before := _remaining
		_remaining = maxf(0, _remaining - delta)
		match phase:
			Phase.WINDUP:
				if not telegraph.update():
					phase=Phase.RECOVERY
					_remaining=_timing.recovery
					attack_resolved.emit(enemy_id,_move)
					state_changed.emit("丢失目标")
					return
				if _remaining <= 0: _release()
			Phase.ACTIVE:
				_active_tick(_timing.active - before, _timing.active - _remaining)
				if _remaining <= 0 and phase == Phase.ACTIVE and _enabled:
					phase = Phase.RECOVERY
					_remaining = _timing.recovery
					attack_resolved.emit(enemy_id, _move)
			Phase.RECOVERY:
				if _remaining <= 0:
					phase = Phase.IDLE
					_cooldown = definition.cooldown * (0.65 if boss_phase == 2 else 1.0)
	if not _enabled: return
	if not is_boss():
		if phase==Phase.IDLE:
			Motion.steer(self,global_position+_direction*_distance,delta)
		if not is_on_floor(): velocity.y = -4
		move_and_slide()
	var duration := 1.0
	match phase:
		Phase.WINDUP: duration = _timing.windup
		Phase.ACTIVE: duration = _timing.active
		Phase.RECOVERY: duration = _timing.recovery
	_visual.pose(phase, 1.0 - _remaining / duration, Vector2(velocity.x, velocity.z).length(), delta, _move)

func _steer(visible_target: bool) -> void:
	var desired:=_direction
	# 灯和玩家可能重合。网格只包含地形，近身还需绕开玩家本身。
	if not visible_target:
		for angle: float in [.75,-.75,1.4,-1.4]:
			if not test_move(global_transform,desired*.85): break
			desired=_direction.rotated(Vector3.UP,angle)
	velocity = desired * move_speed * weapon_speed_factor(0.7 if _slow > 0 else 1.0)

func perform_attack(move_id := "") -> bool:
	if not is_encounter_active() or not has_live_target() or phase != Phase.IDLE or _control > 0 or _cooldown > 0: return false
	_aim()
	if move_id.is_empty(): move_id = _choose_move()
	if not definition.moves.has(move_id) or not _move_available(move_id): return false
	_move = move_id
	_timing = definition.moves[_move]
	_cycle += 1
	_hits.clear()
	phase = Phase.WINDUP
	_remaining = _timing.windup
	velocity = Vector3.ZERO
	state_changed.emit(_timing.name)
	telegraph.begin(_target,_move,_direction,boss_phase==2)
	attack_telegraphed.emit(enemy_id, _move, _remaining)
	return true

func _release() -> void:
	telegraph.clear()
	phase = Phase.ACTIVE
	_remaining = _timing.active
	_launch()
	attack_started.emit(enemy_id, _move)

func _contact(reach: float, radius: float, index: int) -> void:
	if _hits.has(index) or not has_live_target(): return
	var shape := SphereShape3D.new()
	shape.radius = radius
	var start := global_position + Vector3.UP * Sweep.PROJECTILE_HEIGHT
	var hit := Sweep.sweep(self, start, start + _direction * reach, shape, [get_rid()])
	if hit.is_empty() or hit.collider != _target: return
	_hits[index] = true
	strike()

func strike(drain := 0.0) -> void:
	if not is_encounter_active() or not has_live_target(): return
	var accepted: bool = _target.take_direct_damage(definition.damage, global_position) if _target.has_method("take_direct_damage") else _target.take_damage(definition.damage)
	if accepted and drain > 0 and has_live_target() and _target.has_method("spend_energy") and _target.get("energy") != null:
		_target.spend_energy(minf(drain, maxf(0, _target.energy)))

func take_direct_damage(amount: int, _at: Vector3) -> bool: return take_damage(amount)

func take_damage(amount: int) -> bool:
	if not is_encounter_active() or amount <= 0: return false
	_aggro = true
	amount = _incoming_damage(amount)
	if amount <= 0: return false
	var applied := mini(hp, amount)
	hp -= applied
	_flash.flash()
	hp_changed.emit(hp, max_hp)
	damage_received.emit(applied)
	if is_dead():
		_die()
	elif is_boss() and boss_phase == 1 and hp * 2 <= max_hp:
		boss_phase = 2
		_cycle = 0
		_enter_second_phase()
		phase_changed.emit(2)
		dialogue_requested.emit(boss_name, _catalog.DIALOGUE.phase_two)
	return true

func apply_control(duration: float) -> void:
	if not is_encounter_active() or duration <= 0: return
	telegraph.clear()
	_control = maxf(_control, minf(duration, 0.3 if is_boss() else 2.0))
	_clear_attacks()
	velocity = Vector3.ZERO
	if phase in [Phase.WINDUP, Phase.ACTIVE]:
		phase = Phase.RECOVERY
		_remaining = _timing.recovery
		attack_resolved.emit(enemy_id, _move)

func apply_slow(duration: float) -> void:
	if is_encounter_active(): _slow = maxf(_slow, clampf(duration, 0, 4))

func apply_weapon_slow(duration: float, factor: float) -> void:
	if not is_encounter_active() or is_boss() or duration <= 0: return
	_weapon_factor = minf(weapon_speed_factor(1.0), clampf(factor, 0.6, 1))
	_weapon_slow = maxf(_weapon_slow, duration)

func weapon_speed_factor(base: float) -> float:
	return minf(base, _weapon_factor) if _weapon_slow > 0 else base

func _die() -> void:
	telegraph.clear()
	_enabled = false
	_aggro = false
	_clear_attacks()
	velocity = Vector3.ZERO
	set_physics_process(false)
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	_visual.fall()
	if is_boss(): _boss_defeated()
	reward_requested.emit(reward_source_id, definition.gold)
	died.emit()
	enemy_died.emit(self)
	if not is_boss():
		var tween := create_tween()
		tween.tween_interval(0.82)
		tween.tween_callback(queue_free)

# Chapter-specific decisions. Timing, collision, health and the reward lifecycle stay shared.
func _pursue() -> void: pass
func _choose_move() -> String: return ""
func _move_available(_id: String) -> bool: return true
func _launch() -> void: pass
func _active_tick(_before: float, _after: float) -> void: pass
func _clear_attacks() -> void: pass
func _incoming_damage(amount: int) -> int: return amount
func _enter_second_phase() -> void: pass
func _boss_defeated() -> void: pass
