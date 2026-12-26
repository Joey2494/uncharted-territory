extends CharacterBody3D
## Level-two prototype: deterministic telegraphs, committed strikes, recovery.

signal hp_changed(current: int, maximum: int)
signal damage_received(amount: int)
signal battle_started
signal state_changed(message: String)
signal attack_resolved(kind: int, strike_index: int)
signal died

enum State { DORMANT, CHASE, WINDUP, RECOVER, DEAD, STRIKE }
enum Attack { SHOCKWAVE, ENERGY, COMBO, PINCER }

const Motion = preload("res://scenes/enemies/enemy_motion.gd")
const Warning = preload("res://scenes/enemies/attack_warning.gd")
const Claw = preload("res://scenes/bosses/scorpion_claw.gd")
const PINCER_RADIUS := 1.25

const VOLLEY_COUNT := 5
const Projectile = preload("res://scenes/skills/creature_projectile.gd")
const FX = preload("res://scenes/enemies/creature_fx.gd")
const Coins = preload("res://scenes/items/coin_pickup.gd")
const Balance = preload("res://data/enemy_balance.gd")

@export var boss_name := "灾厄巨蝎"
@export var target_path := NodePath("../Player")
@export var max_hp: int = Balance.ENEMIES.scorpion.hp
@export var move_speed: float = Balance.ENEMIES.scorpion.speed
@export var detection_range: float = 13.0
@export var shock_radius: float = 5.5
@export var shock_damage: int = Balance.ENEMIES.scorpion.heavy_damage
@export var shock_windup: float = 0.85
@export var energy_windup: float = 0.65
@export var energy_damage: int = Balance.ENEMIES.scorpion.damage
@export var projectile_speed: float = 20.0
@export var projectile_range: float = 18.0
@export var combo_radius: float = 2.2
@export var combo_damage: int = Balance.ENEMIES.scorpion.damage
@export var combo_windup: float = 0.5
@export var combo_strikes: int = 2
@export var recovery_duration: float = 0.85
@export var gold_reward: int = Balance.ENEMIES.scorpion.gold

var hot_armor := false
# 生命值显示为整点，炽甲将未满一点的半伤留给下一击。
var _half_point := 0
var cracked := 0.0
var shell_status: Label3D
var hp: int
var state: State = State.DORMANT
var attack_kind: Attack = Attack.SHOCKWAVE
var _target: CharacterBody3D
var _active := false
var _remaining := 0.0
var _combo_index := 0
var _next_attack := 0
var _direction := Vector3.FORWARD
var _impact_point := Vector3.ZERO
var _visuals: Node3D
var _warning: Node3D
var _disc: MeshInstance3D
var _lanes: Array[MeshInstance3D] = []
var _strike_elapsed := 0.0
var _strike_hit := false
var _tail: Node3D
var _stinger: Node3D
var _tail_rest := Vector3.ZERO
var _strike_receivers: Dictionary = {}
var _sweep_direction := Vector3.FORWARD
var _claw_tenths := 9
var _claws: Array[Claw] = []
var _claw_zones: Array[MeshInstance3D] = []
var _claw_points: Array[Vector3] = []
var _venom_sent := 0
var _topple: Tween


func _ready() -> void:
	Motion.setup(self, 2, true)
	hp = max_hp
	_target = get_node_or_null(target_path) as CharacterBody3D
	_build_visuals()
	_tail = $Visuals/Model/Tail
	_tail_rest = _tail.rotation
	var tips := _tail.find_children("*Sting*", "Node3D", true, false)
	_stinger = tips[0] if not tips.is_empty() else _tail
	for socket in [$Visuals/Model/ClawL/Jaw, $Visuals/Model/ClawR/Jaw]:
		var claw := Claw.new()
		claw.attach(self, socket, _target)
		_claws.append(claw)
		_claw_zones.append(Warning.make(_warning))


func crack_shell() -> void:
	if not hot_armor or is_dead() or not can_process(): return
	_activate()
	cracked = 10.0
	_remaining = 2.2
	_warning.hide()
	_tail.rotation = _tail_rest
	_set_state(State.RECOVER,"外壳碎裂 · 十秒内伤害翻倍")
	_topple = create_tween()
	_topple.tween_property(_visuals,"rotation:z",1.23,0.21)
	_topple.tween_interval(1.3)
	_topple.tween_property(_visuals,"rotation:z",0.0,0.45)


func _physics_process(delta: float) -> void:
	if is_dead():
		return
	if hot_armor:
		if not shell_status: shell_status = preload("res://scenes/dungeon/early/fittings.gd").tag(self,Vector3(0,3.4,0),"")
		cracked = maxf(0,cracked-delta)
		shell_status.text = "裂甲 · 双倍伤害 %d 秒"%ceili(cracked) if cracked > 0 else "炽甲 · 减伤一半"
		shell_status.modulate = Color("8fe8c2") if cracked > 0 else Color("ff9d62")
	velocity.x = 0.0
	velocity.z = 0.0
	velocity.y = 0.0 if is_on_floor() else velocity.y + get_gravity().y * delta
	if not is_instance_valid(_target) or _target.is_dead():
		_warning.hide()
		_set_state(State.DORMANT, "尚未交战")
		move_and_slide()
		return
	if state == State.STRIKE:
		_tick_tail_strike(delta)
		move_and_slide()
		return
	if state == State.WINDUP:
		_tail.rotation.x = lerpf(_tail.rotation.x, _tail_rest.x - 0.65, minf(1, delta * 7))
		_remaining = maxf(0.0, _remaining - delta)
		if _remaining == 0.0:
			_strike_elapsed = 0
			_strike_hit = false
			_strike_receivers.clear()
			_set_state(State.STRIKE, "双钳夹击" if attack_kind == Attack.PINCER else "尾部出击")
	elif state == State.RECOVER:
		_remaining = maxf(0.0, _remaining - delta)
		if _remaining == 0.0:
			_set_state(State.CHASE, "巨蝎逼近")
	else:
		var offset := _target.global_position - global_position
		offset.y = 0.0
		var distance := offset.length()
		if not _active and distance <= detection_range and _has_line_of_sight(_target.global_position):
			_activate()
		if _active:
			var direction := offset.normalized()
			_visuals.rotation.y = atan2(-direction.x, -direction.z)
			var kind: Attack = _next_attack as Attack
			var reach := projectile_range - 1.0 if kind == Attack.ENERGY else (combo_radius + 1.8 if kind == Attack.COMBO else shock_radius + 0.3)
			if kind == Attack.PINCER:
				reach = global_position.distance_to(_claws[0].global_position) + PINCER_RADIUS * 0.75
			if distance <= reach and _has_line_of_sight(_target.global_position):
				begin_attack(kind)
				_next_attack = (_next_attack + 1) % Attack.size()
			else:
				velocity.x = direction.x * move_speed
				velocity.z = direction.z * move_speed
				Motion.steer(self, _target.global_position, delta)
				_set_state(State.CHASE, "巨蝎逼近")
	move_and_slide()


func begin_attack(kind: Attack) -> bool:
	if not is_node_ready() or not can_process() or is_dead() or state in [State.WINDUP, State.RECOVER, State.STRIKE]:
		return false
	if not is_instance_valid(_target) or _target.is_dead() or kind < Attack.SHOCKWAVE or kind > Attack.PINCER:
		return false
	_activate()
	attack_kind = kind
	_combo_index = 0
	_begin_windup()
	return true


func _begin_windup() -> void:
	_direction = _target.global_position - global_position
	_direction.y = 0.0
	_direction = _direction.normalized() if not _direction.is_zero_approx() else Vector3.FORWARD
	_visuals.rotation.y = atan2(-_direction.x, -_direction.z)
	_impact_point = global_position
	if attack_kind == Attack.COMBO:
		_impact_point += _direction * 2.0
	var durations := [shock_windup, energy_windup, combo_windup, 0.75]
	var messages := ["巨尾蓄力 · 侧移避开横扫", "毒刺蓄力 · 留意尾针朝向", "尾针连刺 %d/%d" % [_combo_index + 1, combo_strikes], "双钳夹击 · 离开钳下红圈"]
	_remaining = maxf(0.5, durations[attack_kind])
	_set_state(State.WINDUP, messages[attack_kind])
	_warning.show()
	_venom_sent = 0
	_disc.hide()
	for lane in _lanes: lane.hide()
	for zone in _claw_zones: zone.hide()
	if attack_kind == Attack.PINCER:
		# 让一侧钳掌对准起手时的目标，随后锁定两处预警，不追踪走位。
		var claw_axis := _claws[0].global_position - global_position
		claw_axis.y = 0.0
		_visuals.rotation.y += claw_axis.signed_angle_to(_direction, Vector3.UP)
		_claw_points.clear()
		for i in _claws.size():
			var point := _claws[i].global_position
			point.y = global_position.y
			_claw_points.append(point)
			Warning.show_sector(_claw_zones[i], point, _direction, PINCER_RADIUS)
	elif attack_kind != Attack.ENERGY:
		var sweep := attack_kind == Attack.SHOCKWAVE
		Warning.show_sector(_disc, _impact_point, _direction, shock_radius if sweep else combo_radius, 220.0 if sweep else 360.0)
	else:
		for i in _lanes.size():
			var direction := _venom_direction(i)
			var start := global_position + Vector3.UP * 0.85
			var hit := get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(start, start + direction * projectile_range, 1, [get_rid()]))
			var length := start.distance_to(hit.position) if not hit.is_empty() else projectile_range
			Warning.show_lane(_lanes[i], global_position, direction, length, 0.46)

func _venom_direction(index: int) -> Vector3:
	return _direction.rotated(Vector3.UP, (index - (VOLLEY_COUNT - 1) * 0.5) * 0.18)

func _venom_batch() -> void:
	# 与预警共用实际发射点，分两帧发射，首帧 3 枚、次帧 2 枚和一次口部闪光。
	var last := mini(_venom_sent + 3, VOLLEY_COUNT)
	for i in range(_venom_sent, last):
		var bolt := Projectile.new()
		get_parent().add_child(bolt)
		bolt.global_position = global_position + Vector3.UP * 0.85
		bolt.setup(self, _target, _venom_direction(i), 2, energy_damage, projectile_speed, projectile_range)
	_venom_sent = last
	if last == VOLLEY_COUNT: FX.burst(get_parent(), _stinger.global_position, Color("b6fa46"), 0.8)


func _tick_tail_strike(delta: float) -> void:
	_strike_elapsed += delta
	var t := clampf(_strike_elapsed / 0.42, 0, 1)
	if attack_kind == Attack.SHOCKWAVE:
		_tail.rotation = _tail_rest + Vector3(-0.4, lerpf(-1.92, 1.92, t), 0)
	else:
		_tail.rotation = _tail_rest + Vector3(lerpf(-0.65, 0.65, sin(t * PI)), 0, 0)
	if attack_kind == Attack.SHOCKWAVE and t >= 0.15 and t <= 0.9:
		_sweep_direction = _direction.rotated(Vector3.UP, lerpf(-1.92, 1.92, t))
		_apply_blast(shock_radius, shock_damage)
		FX.burst(get_parent(), global_position + _sweep_direction * shock_radius + Vector3.UP * 0.2, Color("e59c42"), 0.55)
	if attack_kind == Attack.ENERGY and t >= 0.5 and _venom_sent < VOLLEY_COUNT:
		_venom_batch()
	if not _strike_hit and t >= 0.5:
		_strike_hit = true
		_warning.hide()
		if attack_kind == Attack.PINCER:
			for point in _claw_points:
				_impact_point = point
				_apply_blast(PINCER_RADIUS, combo_damage)
				FX.burst(get_parent(), point + Vector3.UP * 0.2, Color("e59c42"), PINCER_RADIUS)
		elif attack_kind == Attack.COMBO:
			var lash := Node3D.new()
			get_parent().add_child(lash)
			lash.add_to_group("creature_hazards")
			var from: Vector3 = _stinger.global_transform * (_stinger.get_aabb().get_center() if _stinger is MeshInstance3D else Vector3.ZERO)
			FX.strand(lash, from, _impact_point + Vector3.UP * 0.3, Color("d8b457"), 0.12)
			var fade := lash.create_tween()
			fade.tween_interval(0.12)
			fade.tween_callback(lash.queue_free)
			_apply_blast(combo_radius, combo_damage)
			FX.burst(get_parent(), _impact_point + Vector3.UP * 0.15, Color("e59c42"), combo_radius)
	if t >= 1:
		_tail.rotation = _tail_rest
		_resolve_attack()

func _resolve_attack() -> void:
	_warning.hide()
	_combo_index += 1
	attack_resolved.emit(attack_kind, _combo_index)
	if is_dead(): return
	if attack_kind == Attack.COMBO and _combo_index < maxi(1, combo_strikes):
		_begin_windup()
	else:
		_remaining = maxf(0.6, recovery_duration)
		_set_state(State.RECOVER, "双钳落空 · 可以反击" if attack_kind == Attack.PINCER and _strike_receivers.is_empty() else "收招 · 可以反击")


func _apply_blast(radius: float, damage: int) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = 2.5
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, _impact_point + Vector3.UP * 1.25)
	query.collision_mask = 2
	query.exclude = [get_rid()]
	var receivers: Dictionary = {}
	for result in get_world_3d().direct_space_state.intersect_shape(query, 16):
		var body: Node3D = result.collider
		if not body.has_method("take_damage") or receivers.has(body.get_instance_id()):
			continue
		receivers[body.get_instance_id()] = true
		var offset := body.global_position - global_position
		offset.y = 0
		if attack_kind == Attack.SHOCKWAVE and offset.length() > 0.01 and _sweep_direction.dot(offset.normalized()) < cos(deg_to_rad(25.0)):
			continue
		if _strike_receivers.has(body.get_instance_id()): continue
		if _has_line_of_sight(body.global_position):
			_strike_receivers[body.get_instance_id()] = true
			body.take_direct_damage(damage, global_position)


func _has_line_of_sight(point: Vector3) -> bool:
	var start := global_position + Vector3.UP
	var finish := Vector3(point.x, start.y, point.z)
	return get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(start, finish, 1, [get_rid()])).is_empty()


func _activate() -> void:
	if not _active:
		_active = true
		battle_started.emit()


func _set_state(next_state: State, message: String) -> void:
	var changed := state != next_state or next_state == State.WINDUP
	state = next_state
	if changed:
		state_changed.emit(message)


## 仅已与玩家交战的单位参与战斗取景。
func is_camera_threat() -> bool:
	return _active and not is_dead()


func is_dead() -> bool:
	return state == State.DEAD


func transmit_claw_hit(amount: int) -> bool:
	if is_dead() or not can_process() or amount <= 0: return false
	# 独立钳甲把三成伤害传给本体，首次轻击即时反馈，之后按累计十分位扣血。
	var tenths := amount * 3 + _claw_tenths
	_claw_tenths = tenths % 10
	_activate()
	if tenths < 10:
		$HitFlash.flash()
		return true
	return _lose_health(floori(tenths / 10.0))

func take_damage(amount: int) -> bool:
	if not is_node_ready() or not can_process() or is_dead() or amount <= 0:
		return false
	_activate()
	if hot_armor:
		if cracked > 0:
			amount *= 2
		else:
			var incoming := amount + _half_point
			_half_point = incoming % 2
			amount = incoming >> 1
			if amount == 0:
				$HitFlash.flash()
				return true
	return _lose_health(amount)

func _lose_health(amount: int) -> bool:
	var applied := mini(amount, hp)
	hp -= applied
	# Reserve death before notifying listeners; callbacks cannot kill/drop twice.
	if hp == 0:
		state = State.DEAD
	$HitFlash.flash()
	hp_changed.emit(hp, max_hp)
	damage_received.emit(applied)
	if hp == 0:
		_warning.hide()
		state_changed.emit("已击败")
		velocity = Vector3.ZERO
		set_physics_process(false)
		set_deferred("collision_layer", 0)
		set_deferred("collision_mask", 0)
		$CollisionShape3D.set_deferred("disabled", true)
		for claw in _claws: claw.set_deferred("collision_layer", 0)
		Coins.spawn(get_parent(), global_position, gold_reward, "boss:" + str(get_path()))
		died.emit()
		var tween := create_tween()
		tween.tween_property(_visuals, "scale", Vector3.ONE * 0.05, 0.6)
		tween.tween_callback(queue_free)
	return true


func _build_visuals() -> void:
	_visuals = $Visuals
	_warning = Node3D.new()
	add_child(_warning)
	_disc = Warning.make(_warning)
	for i in range(VOLLEY_COUNT): _lanes.append(Warning.make(_warning))
	_warning.hide()

func reset_pursuit() -> void:
	cancel_combat()
	velocity = Vector3.ZERO
	_active = false
	_remaining = 0
	cracked = 0
	if _topple and _topple.is_valid(): _topple.kill()
	_visuals.rotation.z = 0
	_tail.rotation = _tail_rest
	_set_state(State.DORMANT, "尚未交战")

func cancel_combat() -> void:
	_warning.hide()
