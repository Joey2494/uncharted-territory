extends "res://scenes/dungeon/level02/hub_guard.gd"
## 同一战斗房内的母蛛共享召唤窗口。计时跟随物理帧，暂停读手记不消耗冷却。
signal attack_resolved(kind: int, strike_index: int)
const Projectile = preload("res://scenes/skills/creature_projectile.gd")
const Warning = preload("res://scenes/enemies/attack_warning.gd")
const BROOD_RECOVERY := 3.0
const BROOD_INTERVAL := 8.0
const SILK_REACH := 0.85 + Projectile.SILK_SPEED * Projectile.SILK_LIFE
@export_enum("Silk", "Brood") var attack_kind := 0
var _charging := false
var _remaining := 0.0
var _cooldown := 1.0
var _direction := Vector3.FORWARD
var _warning: MeshInstance3D
var _holes: Array[MeshInstance3D] = []
var _offspring: Array[WeakRef] = []
var _recovering := 0.0
var _windup_total := 0.55
var _brood_lock := 0.0
# 刀刃逐次破壳，硬直窗口直接命中。短杖连续命中同一只母蛛后过载。
const SHELL_STRENGTH := 4
const OVERLOAD_HITS := 4
var _runes := 0
var _cracks := 0
@export_range(1, 2) var brood_wave_size := 2
@export_range(1, 4) var brood_alive_limit := 4

func _ready() -> void:
	var tuning := Balance.definition("silk_spider" if attack_kind == 0 else "brood_spider")
	max_hp = tuning.hp
	move_speed = tuning.speed
	gold_reward = tuning.gold
	hurt_duration = 0.1
	_cooldown = tuning.reaction
	super._ready()
	_attack.attack_enabled = false
	attack_distance = 0.0
	$HealthLabel.elite = attack_kind == 1
	set_meta("is_elite", attack_kind == 1)
	$HealthLabel.update_hp(hp, max_hp)
	_warning = Warning.make(self)
	_holes.append(_warning)
	_holes.append(Warning.make(self))

func _physics_process(delta: float) -> void:
	if attack_kind == 1:
		var status := "裂甲 %d/%d" % [_cracks,SHELL_STRENGTH]
		if _runes > 0: status = "过载" if _runes >= OVERLOAD_HITS else "蓄电 %d/%d" % [_runes,OVERLOAD_HITS]
		$HealthLabel.set_combat_status("破绽" if _recovering > 0 else status)
	_cooldown = maxf(0, _cooldown - delta)
	_brood_lock = maxf(0, _brood_lock - delta)
	if _recovering > 0 or _charging:
		velocity = Vector3.ZERO
		_hurt_remaining = maxf(0, _hurt_remaining - delta)
		_control_remaining = maxf(0, _control_remaining - delta)
		_weapon_slow_remaining = maxf(0, _weapon_slow_remaining - delta)
		_slow_remaining = maxf(0, _slow_remaining - delta)
		state = State.ATTACK
		if _recovering > 0:
			_recovering = maxf(0.0, _recovering - delta)
		elif not _has_live_target() or _control_remaining > 0:
			_cancel_special()
		else:
			_remaining -= delta
			if _remaining <= 0: _release()
		return
	super._physics_process(delta)

func _update_pursuit(delta: float) -> void:
	if _charging or _recovering > 0: return
	var offset := _target.global_position - global_position
	offset.y = 0
	if offset.length() <= detection_range and _can_see_target(): _aggro = true
	if _aggro and offset.length() <= (9.5 if attack_kind == 0 else 7.0) and _can_see_target():
		state = State.IDLE
		if _cooldown <= 0 and (attack_kind == 0 or _can_summon()):
			_charging = true
			_windup_total = 0.6 if attack_kind == 0 else 0.9
			_remaining = _windup_total
			_direction = offset.normalized() if not offset.is_zero_approx() else Vector3.FORWARD
			_visuals.rotation.y = atan2(-_direction.x, -_direction.z)
			if attack_kind == 0:
				var start := global_position + Vector3.UP * 0.85
				var obstruction := get_world_3d().direct_space_state.intersect_ray(
					PhysicsRayQueryParameters3D.create(start, start + _direction * SILK_REACH, 1))
				var length := SILK_REACH if obstruction.is_empty() else start.distance_to(obstruction.position)
				Warning.show_lane(_warning, global_position, _direction, length, 0.46)
			else:
				_preview_holes()
			state = State.ATTACK
		elif attack_kind == 1 and offset.length_squared() < 13.0:
			_keep_distance(offset)
		return
	super._update_pursuit(delta)

func _keep_distance(offset: Vector3) -> void:
	# 一只顺时针退，另一只逆时针退。近战可把它赶到岩壁，或等召唤后贴身。
	# 撤步也走真实碰撞，不位移跳跃，不在蓄力或硬直时移动。
	var radial := offset.normalized()
	var side := radial.rotated(Vector3.UP, PI * 0.5)
	if get_index() % 2 == 1: side = -side
	var away := (-radial + side * 0.68).normalized()
	var start := global_position + Vector3.UP * 0.45
	var space := get_world_3d().direct_space_state
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(start,start+away*1.4,1))
	if not wall.is_empty():
		var normal: Vector3 = wall.normal
		away = side.slide(normal).normalized()
		if away.is_zero_approx(): away = -side
	state = State.CHASE
	var speed := move_speed * 1.85 * weapon_speed_factor(0.7 if _slow_remaining > 0 else 1.0)
	velocity.x = away.x * speed
	velocity.z = away.z * speed
	_visuals.rotation.y = atan2(-radial.x,-radial.z)

func _wave_count() -> int:
	# 倒下一只母蛛后只留一个孵化点，给补蓝和进攻留出更多时间。
	return mini(_slots(),1 if _mothers().size() == 1 else brood_wave_size)

func _mothers() -> Array[Node]:
	var result: Array[Node] = []
	var key: String = get_meta("combat_room_key", "")
	for sibling in get_parent().get_children():
		if sibling.get_script() != get_script() or sibling.attack_kind != 1 or sibling.is_dead(): continue
		if sibling.get_meta("combat_room_key", "") == key: result.append(sibling)
	return result

func _slots() -> int:
	var free := mini(brood_alive_limit, 4)
	for mother in _mothers():
		mother._offspring = mother._offspring.filter(func(ref: WeakRef) -> bool:
			var child := ref.get_ref() as Node
			return is_instance_valid(child) and not child.is_queued_for_deletion())
		free -= mother._offspring.size()
	return maxi(0, free)

func _can_summon() -> bool:
	if _brood_lock > 0: return false
	for mother in _mothers():
		if mother != self and mother._charging: return false
	return _slots() > 0

func _preview_holes() -> void:
	var start := global_position + Vector3.UP * 0.3
	for i in _wave_count():
		var offset := _direction.rotated(Vector3.UP, -1.0 if i == 0 else 1.0) * 1.65
		var hit := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(start, start + offset, 1))
		if not hit.is_empty(): offset *= 0.18
		Warning.show_sector(_holes[i], global_position + offset, _direction, 0.46)

func _release() -> void:
	if is_dead() or not _has_live_target(): return
	if attack_kind == 1:
		if not _can_summon():
			_cancel_special()
			return
		if not _warning.visible: _preview_holes()
		# 本只比同伴多等一个蓄力时长，避免固定树顺序使一只母蛛包揽所有召唤。
		for mother in _mothers(): mother._brood_lock = BROOD_INTERVAL
		_cooldown = Balance.ENEMIES.brood_spider.cooldown + 1.0
		_recovering = BROOD_RECOVERY
		for i in _wave_count():
			var child := Projectile.new()
			get_parent().add_child(child)
			child.global_position = _holes[i].global_position + Vector3.UP * 0.13
			child.emergence_delay = i * 0.12
			child.setup(self, _target, _direction, 1, Balance.ENEMIES.broodling.damage)
			_offspring.append(weakref(child))
	else:
		_cooldown = Balance.ENEMIES.silk_spider.cooldown
		_recovering = 0.8
		var shot := Projectile.new()
		get_parent().add_child(shot)
		shot.global_position = global_position + _direction * 0.85 + Vector3.UP * 0.85
		shot.setup(self, _target, _direction, 0, Balance.ENEMIES.silk_spider.damage)
	_charging = false
	for hole in _holes: hole.hide()
	attack_resolved.emit(attack_kind, 1)

func _cancel_special() -> void:
	_charging = false
	for hole in _holes: hole.hide()
	_recovering = maxf(_recovering, 0.8 if attack_kind == 0 else 1.1)
	_cooldown = maxf(_cooldown, 0.8 if attack_kind == 0 else 1.1)

func apply_control(duration: float) -> void:
	super.apply_control(duration)
	_cancel_special()

func take_blade_damage(amount: int) -> bool:
	if not can_process() or is_dead() or amount <= 0: return false
	_runes = 0
	if attack_kind != 1 or _recovering > 0.0: return take_damage(amount)
	_cracks += amount
	if _cracks < SHELL_STRENGTH:
		_hit_flash.flash()
		return false
	var injury := floori(float(_cracks) / SHELL_STRENGTH)
	_cracks %= SHELL_STRENGTH
	return take_damage(injury)

func take_bolt_damage(amount: int, weapon_id: String) -> bool:
	if not can_process() or is_dead() or amount <= 0: return false
	if attack_kind == 1 and weapon_id == "rune":
		_runes += 1
		if _runes >= OVERLOAD_HITS: amount += 2
	return take_damage(amount)

func _stagger_on_hit() -> bool:
	return not _charging and _recovering <= 0.0 and super._stagger_on_hit()

func _die() -> void:
	cancel_combat()
	super._die()

func cancel_combat() -> void:
	_cancel_special()
	for w in _offspring:
		var child = w.get_ref()
		if is_instance_valid(child): child.queue_free()
	_offspring.clear()
