extends CharacterBody3D

signal hp_changed(current: int, maximum: int)
signal damage_received(amount: int)
signal died

enum State { IDLE, CHASE, ATTACK, HURT, DEAD }
const Motion = preload("res://scenes/enemies/enemy_motion.gd")
const Balance = preload("res://data/enemy_balance.gd")

@export var target_path: NodePath = NodePath("../Player")
@export_range(1, 100, 1) var max_hp: int = Balance.ENEMIES.ruin_guard.hp
@export_range(0.1, 10.0, 0.1) var move_speed: float = Balance.ENEMIES.ruin_guard.speed
@export_range(0.1, 30.0, 0.1) var turn_speed: float = 14.0
@export_range(1.0, 20.0, 0.5) var detection_range: float = 7.0
@export_range(1.0, 30.0, 0.5) var lose_range: float = 10.0
@export_range(0.5, 4.0, 0.05) var attack_distance: float = 1.5
@export_range(0.0, 1.0, 0.01) var hurt_duration: float = 0.18
@export_range(0, 1000, 1) var gold_reward: int = Balance.ENEMIES.ruin_guard.gold

@onready var _visuals: Node3D = $Visuals
@onready var _attack: Node3D = $MeleeAttack
@onready var _hit_flash: Node = $HitFlash
@onready var _health_label: Label3D = $HealthLabel

var hp: int
var state: State = State.IDLE
var _target: Node3D
var _aggro: bool = false
var _control_remaining: float = 0.0
var _slow_remaining: float = 0.0

func apply_control(duration: float) -> void:
	_control_remaining = maxf(_control_remaining, duration)
	_attack.cancel_attack()

var _weapon_slow_remaining: float = 0.0
var _weapon_slow_factor: float = 1.0
func apply_weapon_slow(duration: float, factor: float) -> void:
	if is_in_group("bosses") or (has_method("is_boss") and call("is_boss")): return
	_weapon_slow_remaining = maxf(_weapon_slow_remaining,duration)
	_weapon_slow_factor = minf(_weapon_slow_factor,clampf(factor,0.6,1.0))
func weapon_speed_factor(base: float) -> float:
	return minf(base,_weapon_slow_factor) if _weapon_slow_remaining > 0 else base
func apply_slow(duration: float) -> void:
	_slow_remaining = maxf(_slow_remaining, duration)
var _dead: bool = false
var _hurt_remaining: float = 0.0


func _ready() -> void:
	_attack.show_range_preview = false
	_attack._range_preview.hide()
	Motion.setup(self, get_meta("chapter", _chapter()))
	hp = max_hp
	_attack.attack_damage = Balance.ENEMIES.ruin_guard.damage
	_attack.attack_cooldown = Balance.ENEMIES.ruin_guard.cooldown
	_target = get_node_or_null(target_path) as Node3D
	_health_label.bind_health_source(self, hp, max_hp)


func _physics_process(delta: float) -> void:
	_weapon_slow_remaining = maxf(0.0,_weapon_slow_remaining-delta)
	if _weapon_slow_remaining <= 0: _weapon_slow_factor = 1.0
	_control_remaining = maxf(0.0, _control_remaining - delta)
	_slow_remaining = maxf(0.0, _slow_remaining - delta)
	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity += get_gravity() * delta
	else:
		velocity.y = 0.0
	_hurt_remaining = maxf(0.0, _hurt_remaining - delta)
	if _hurt_remaining > 0.0 or _control_remaining > 0.0:
		state = State.HURT
	elif _attack.is_attacking():
		state = State.ATTACK
	elif _has_live_target():
		_update_pursuit(delta)
	else:
		state = State.IDLE
		_aggro = false
	if state == State.CHASE: Motion.steer(self, _target.global_position, delta)
	move_and_slide()

func reset_pursuit() -> void:
	_attack.cancel_attack()
	velocity = Vector3.ZERO
	_aggro = false
	state = State.IDLE
	_control_remaining = 0
	_hurt_remaining = 0
	if has_method("cancel_combat"): call("cancel_combat")

func _chapter() -> int:
	return 1

func _has_live_target() -> bool:
	return is_instance_valid(_target) and (not _target.has_method("is_dead") or not _target.is_dead())


func _update_pursuit(delta: float) -> void:
	var direction := _target.global_position - global_position
	direction.y = 0.0
	var distance := direction.length()
	if not _aggro and distance <= detection_range and _can_see_target():
		_aggro = true
	if distance > maxf(lose_range, detection_range):
		_aggro = false
	if not _aggro:
		state = State.IDLE
		return
	if distance <= attack_distance and _can_see_target():
		state = State.IDLE
		if _attack.get_cooldown_remaining() <= 0.0:
			_visuals.rotation.y = atan2(-direction.x, -direction.z)
			if _attack.try_attack():
				state = State.ATTACK
		return
	state = State.CHASE
	direction = direction.normalized()
	var speed_scale := weapon_speed_factor(0.7 if _slow_remaining > 0.0 else 1.0)
	velocity.x = direction.x * move_speed * speed_scale
	velocity.z = direction.z * move_speed * speed_scale
	_visuals.rotation.y = lerp_angle(
		_visuals.rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-turn_speed * delta)
	)


func _can_see_target() -> bool:
	var start := global_position + Vector3.UP
	var finish := Vector3(_target.global_position.x, start.y, _target.global_position.z)
	var ray := PhysicsRayQueryParameters3D.create(start, finish, 1, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## 仅已与玩家交战的单位参与战斗取景。
func is_camera_threat() -> bool:
	return _aggro and not is_dead()


func is_dead() -> bool:
	return _dead


func get_hurt_time_remaining() -> float:
	return _hurt_remaining


func take_damage(amount: int) -> bool:
	if not is_node_ready() or not can_process() or _dead or amount <= 0:
		return false
	var applied := mini(amount, hp)
	hp -= applied
	_dead = hp == 0
	_aggro = true
	var staggered := _stagger_on_hit()
	if staggered:
		_hurt_remaining = hurt_duration
		_attack.cancel_attack()
	_hit_flash.flash()
	hp_changed.emit(hp, max_hp)
	damage_received.emit(applied)
	if _dead:
		_die()
	elif staggered:
		state = State.HURT
	return true


func _stagger_on_hit() -> bool:
	# Ordinary hits cannot erase a committed swing or shorten its recovery.
	# Explicit apply_control still interrupts; damage and hit flash always apply.
	return not _attack.is_attacking() and _hurt_remaining <= 0.0


func _die() -> void:
	state = State.DEAD
	velocity = Vector3.ZERO
	set_physics_process(false)
	_attack.cancel_attack()
	_attack.process_mode = Node.PROCESS_MODE_DISABLED
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	$CollisionShape3D.set_deferred("disabled", true)
	preload("res://scenes/items/coin_pickup.gd").spawn(get_parent(), global_position, gold_reward, "enemy:" + str(get_path()))
	died.emit()
