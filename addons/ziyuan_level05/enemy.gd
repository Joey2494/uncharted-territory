extends CharacterBody3D
signal hp_changed(current: int, maximum: int)
signal state_changed(message: String)
signal battle_started
signal damage_received(amount: int)
signal died
signal enemy_died(enemy: Node3D)
signal reward_requested(source_id: String, coins: int)
signal attack_telegraphed(enemy_id: String, move_id: String, duration: float)
signal attack_started(enemy_id: String, move_id: String)
signal attack_resolved(enemy_id: String, move_id: String)
signal phase_changed(phase: int)
signal dialogue_requested(speaker: String, text: String)
signal light_siphon_requested(source: Node3D, amount: float)
signal crown_shattered(at: Vector3)
const Catalog = preload("catalog.gd")
const Visual = preload("visual.gd")
const Projectile = preload("projectile.gd")
const Sweep = preload("res://scenes/skills/enemy_attack_collision.gd")
const Motion = preload("res://scenes/enemies/enemy_motion.gd")
var telegraph := preload("res://scenes/dungeon/depths/strike_warning.gd").new()
enum Phase { IDLE, WINDUP, ACTIVE, RECOVERY }
@export_enum("palace_maid", "headless_guard", "crown_shadow", "lightless_king") var enemy_id := "palace_maid"
@export var target_path := NodePath("../Player")
@export var start_active := false
@export var reward_source_id := ""
@export var health_override := 0
@export var damage_override := 0
var crown_target: CharacterBody3D
var dark_damage := 0
var ritual: Node
var definition: Dictionary
var boss_name: String:
	get: return str(definition.get("name", ""))
var hp := 1
var max_hp := 1
var move_speed := 0.0
var phase := Phase.IDLE
var boss_phase := 1
var _enabled := false
var _aggro := false
var _dead := false
var _target: Node3D
var _visual: Node3D
var _flash: Node
var _health: Node3D
var _remaining := 0.0
var _cooldown := 0.0
var _control := 0.0
var _slow := 0.0
var _weapon_slow := 0.0
var _weapon_factor := 1.0
var _move: Dictionary = {}
var _cycle := 0
var _direction := Vector3.FORWARD
var _locked_point := Vector3.ZERO
var _active_age := 0.0
var _hits: Dictionary = {}
var _owned: Array[WeakRef] = []
var _lit_exposure := 0.0
var _throne_facing := 0.0
var _throne_set := false

func _ready() -> void:
	definition = Catalog.definition(enemy_id)
	if definition.is_empty():
		push_error("Unknown palace enemy: " + enemy_id)
		queue_free()
		return
	if health_override > 0: definition.hp = health_override
	if damage_override > 0: definition.damage = damage_override
	hp = definition.hp
	max_hp = hp
	move_speed = definition.speed
	collision_layer = 4
	collision_mask = 3
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.73 if is_boss() else (0.62 if enemy_id == "crown_shadow" else 0.4)
	capsule.height = 2.8 if is_boss() else (1.3 if enemy_id == "crown_shadow" else 2.1)
	shape.shape = capsule
	shape.position.y = capsule.height * 0.5
	add_child(shape)
	Motion.setup(self,5,is_boss())
	_visual = Visual.new()
	_visual.name = "Visuals"
	_visual.enemy_id = enemy_id
	add_child(_visual)
	_flash = preload("res://scenes/ui/hit_flash_3d.gd").new()
	_flash.visual_root = NodePath("../Visuals")
	add_child(_flash)
	_health = preload("res://scenes/ui/enemy_health_label_3d.tscn").instantiate()
	_health.position.y = 3.6 if is_boss() else 2.85
	_health.name = "HealthLabel"
	_health.elite = is_boss() or enemy_id == "crown_shadow"
	add_child(_health)
	_health.bind_health_source(self, hp, max_hp)
	telegraph.setup(self)
	if _target == null: _target = get_node_or_null(target_path)
	if _live_target(): _aim()
	if reward_source_id.is_empty(): reward_source_id = "l5:" + str(get_instance_id())
	add_to_group("l5_enemies")
	add_to_group("camera_targets")
	if is_boss():
		add_to_group("bosses")
		set_meta("preserves_corpse", true)
		set_meta("camera_radius", 1.1)
		set_meta("camera_height", 3.7)
	set_encounter_active(start_active)

func is_boss() -> bool: return enemy_id == "lightless_king"
func is_dead() -> bool: return _dead
func is_required_enemy() -> bool: return true
func is_encounter_active() -> bool: return _enabled and not _dead and can_process()
func is_camera_threat() -> bool: return is_encounter_active()
func bind_target(target: Node3D) -> bool:
	if not is_instance_valid(target) or not target.has_method("is_dead") or not target.has_method("take_damage"): return false
	_target = target
	return true

func set_encounter_active(active: bool) -> void:
	if _dead: return
	var waking := active and not _enabled
	_enabled = active
	collision_layer = 4 if active else 0
	_aggro = active
	phase = Phase.IDLE
	_remaining = 0
	_control = 0
	velocity = Vector3.ZERO
	_clear_owned()
	if not definition.is_empty(): _cooldown = definition.reaction
	if _visual != null:
		_visual.pose(0, 0, 0, 0)
		if _visual.crown != null: _visual.crown.visible = true
	process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	if waking and is_boss():
		battle_started.emit()
		dialogue_requested.emit("无光之王", Catalog.DIALOGUE.intro)

func _live_target() -> bool:
	return is_instance_valid(_target) and not _target.is_dead() and _target.is_inside_tree()

func can_see(point: Vector3) -> bool:
	var start := global_position + Vector3.UP
	var finish := Vector3(point.x, start.y, point.z)
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start, finish, 1, [get_rid()])).is_empty()

func _physics_process(delta: float) -> void:
	if not is_encounter_active(): return
	if not _live_target():
		_clear_owned()
		phase = Phase.IDLE
		_move.clear()
		velocity = Vector3.ZERO
		_visual.pose(0, 0, 0, delta)
		return
	if _target.has_meta("arrival_protection"): return
	_slow = maxf(0, _slow - delta)
	_weapon_slow = maxf(0, _weapon_slow - delta)
	if _weapon_slow <= 0: _weapon_factor = 1
	velocity = Vector3.ZERO
	if _control > 0:
		_control = maxf(0, _control - delta)
	elif phase == Phase.IDLE:
		_cooldown = maxf(0, _cooldown - delta)
		_pursue(delta)
		if _cooldown <= 0 and can_see(_target.global_position): perform_attack()
	elif phase == Phase.WINDUP:
		_remaining = maxf(0, _remaining - delta)
		if not telegraph.update():
			phase=Phase.RECOVERY
			_remaining=_move.recovery
			attack_resolved.emit(enemy_id,_move.id)
			state_changed.emit("丢失目标")
		elif _remaining <= 0: _release()
	elif phase == Phase.ACTIVE:
		var previous := _active_age
		_active_age = minf(float(_move.active), _active_age + delta)
		_active_tick(previous, _active_age)
		_remaining = maxf(0, _remaining - delta)
		if _remaining <= 0:
			phase = Phase.RECOVERY
			_remaining = _move.recovery
			attack_resolved.emit(enemy_id, _move.id)
	elif phase == Phase.RECOVERY:
		_remaining = maxf(0, _remaining - delta)
		if _remaining <= 0:
			phase = Phase.IDLE
			_cooldown = _move.get("pause",float(definition.cooldown) * (0.62 if boss_phase == 2 else 1.0))
	if phase==Phase.IDLE and not is_boss(): Motion.steer(self,_target.global_position,delta)
	if not is_on_floor(): velocity.y = -4.0
	move_and_slide()
	_pose(delta)

func _pose(delta: float) -> void:
	var duration := 1.0
	if not _move.is_empty():
		duration = float(_move.windup) if phase == Phase.WINDUP else (float(_move.active) if phase == Phase.ACTIVE else float(_move.recovery))
	var progress := clampf(1.0 - _remaining / maxf(duration, 0.001), 0, 1)
	_visual.pose(phase, progress, Vector2(velocity.x, velocity.z).length(), delta, _move.get("id", ""))

func _pursue(delta: float) -> void:
	var offset := (_target.global_position - global_position) * Vector3(1, 0, 1)
	var direction := offset.normalized()
	var desired := direction
	var distance := offset.length()
	if is_boss(): return
	if enemy_id == "palace_maid":
		if distance < 1.45: desired = -direction
		elif distance < 4: desired = direction.rotated(Vector3.UP, 0.8)
	elif enemy_id == "crown_shadow":
		var flee := _light_escape()
		if flee.length_squared() > 0.01:
			desired = (flee + direction * 0.3).normalized()
			_lit_exposure += delta
		else:
			desired = direction.rotated(Vector3.UP, 0.9) if distance < 3.5 else direction
			_lit_exposure = 0
	elif enemy_id == "headless_guard":
		# Nearby guards close rank on the same axis before making their own committed attacks.
		for actor in get_tree().get_nodes_in_group("l5_enemies"):
			if actor == self or actor.enemy_id != enemy_id or not actor.is_encounter_active(): continue
			var gap: Vector3 = (global_position - actor.global_position) * Vector3(1, 0, 1)
			if gap.length() < 1.4:
				desired = (direction + gap.normalized() * 0.55).normalized()
		if distance < 1.8: desired = Vector3.ZERO
	var speed := move_speed * weapon_speed_factor(0.7 if _slow > 0 else 1.0)
	velocity = desired * speed
	if direction.length_squared() > 0.01:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-18.0 * delta))

func _light_escape() -> Vector3:
	var escape := Vector3.ZERO
	for light in get_tree().get_nodes_in_group("l5_lights"):
		if not light.has_method("is_lit") or not light.is_lit(): continue
		var gap: Vector3 = (global_position - light.global_position) * Vector3(1, 0, 1)
		if gap.length() < 3.5 and can_see(light.global_position):
			escape += gap.normalized() * (3.5 - gap.length())
	return escape.normalized()

func _aim() -> void:
	_locked_point = _target.global_position
	var offset := (_locked_point - global_position) * Vector3(1, 0, 1)
	if offset.length_squared() > 0.001: _direction = offset.normalized()
	_visual.rotation.y = atan2(-_direction.x, -_direction.z)
	if is_boss() and _visual.chair != null:
		if not _throne_set:
			_throne_facing = _visual.rotation.y
			_throne_set = true
		_visual.chair.rotation.y = _throne_facing - _visual.rotation.y

func perform_attack(move_id := "") -> bool:
	if not is_encounter_active() or not _live_target() or phase != Phase.IDLE or _control > 0 or _cooldown > 0: return false
	var moves: Array = definition.moves
	if move_id.is_empty():
		var distance := global_position.distance_to(_target.global_position)
		if enemy_id == "palace_maid": move_id = "snuff" if distance < 2.4 else "wick"
		elif enemy_id == "headless_guard":
			if distance > 4.5: return false
			move_id = "sabre" if distance < 2.9 else "thrust"
		elif enemy_id == "crown_shadow":
			move_id = "shards" if _lit_exposure > 0.25 or _cycle % 3 == 2 else "pounce"
		else:
			move_id = ["decree", "eclipse", "tribute"][_cycle % 3]
			if distance < 3.0 and _cycle % 2 == 1: move_id = "sceptre"
	var selected: Dictionary = {}
	for move in moves:
		if move.id == move_id: selected = move.duplicate()
	if selected.is_empty(): return false
	_move = selected
	if is_instance_valid(ritual):
		# 黑暗把整个出招周期压至 2/3，保留完整判定时长与 0.6 秒收招。
		var dark:bool=ritual.world.throne.is_dark()
		var pause:=.72 if boss_phase==2 else .92
		var period:float=_move.windup+_move.active+_move.recovery+pause
		if dark:
			_move.windup=maxf(.5,_move.windup/1.5)
			_move.recovery=maxf(.6,_move.recovery/1.5)
			period/=1.5
		_move.pause=maxf(0.,period-_move.windup-_move.active-_move.recovery)
	_cycle += 1
	_aim()
	phase = Phase.WINDUP
	_remaining = _move.windup
	_hits.clear()
	velocity = Vector3.ZERO
	_pose(0)
	telegraph.begin(_target,_move.id,_direction,boss_phase==2)
	if is_boss(): state_changed.emit(_move.name)
	attack_telegraphed.emit(enemy_id, _move.id, _remaining)
	return true

func _release() -> void:
	telegraph.clear()
	phase = Phase.ACTIVE
	_remaining = _move.active
	_active_age = 0
	match _move.id:
		"wick": _fire("wick", _direction, 6.0)
		"shards":
			for i in 3: _fire("shard", _direction.rotated(Vector3.UP, (i - 1) * 0.24))
		"decree":
			for i in [-1,0,1]: _fire("decree", _direction.rotated(Vector3.UP, i*.21), 3.0)
		"eclipse": _fire("crown", _direction, 8.0)
		"tribute": _siphon_lamps()
	attack_started.emit(enemy_id, _move.id)

func _fire(kind: String, direction: Vector3, drain := 0.0) -> void:
	var projectile := Projectile.new()
	get_parent().add_child(projectile)
	# 从发射者的胶囊内部扫掠，贴墙时同样从墙的这一侧起步。
	projectile.global_position = global_position + Vector3.UP * Sweep.PROJECTILE_HEIGHT
	projectile.launch(self, _target, direction, kind, definition.damage, drain)
	_track(projectile)

func _active_tick(before: float, after: float) -> void:
	match _move.id:
		"decree":
			# 外侧两道延至下一物理帧，仍共用起手时的方向。
			if before==0. and after>0. and boss_phase==2:
				for i in [-2,2]: _fire("decree", _direction.rotated(Vector3.UP, i*.21), 3.0)
		"snuff":
			_weapon_contact(_direction, 1.55, 0.3, "lamp", 8.0)
		"sabre":
			for strike in 2:
				var begin := strike * 0.74
				var end := begin + 0.24
				if after < begin or before > end: continue
				var a := clampf((before - begin) / 0.24, 0, 1)
				var b := clampf((after - begin) / 0.24, 0, 1)
				# Sweep multiple blade poses between physics ticks, not just a distance check.
				var samples := maxi(1, int(ceil((b - a) * 14)))
				for sample in samples + 1:
					var t := lerpf(a, b, float(sample) / samples)
					var angle := lerpf(-1.25, 1.25, t) * (1 if strike == 0 else -1)
					_weapon_contact(_direction.rotated(Vector3.UP, angle), 2.05, 0.16, str(strike))
		"thrust", "sceptre":
			if _move.id == "thrust": velocity = _direction * 5.5
			_weapon_contact(_direction, 2.35 if _move.id == "sceptre" else 2.1, 0.18, "thrust")
		"pounce":
			velocity = _direction * 11.0
			_weapon_contact(_direction, 0.9, 0.4, "pounce")
		"tribute":
			if boss_phase == 2 and before < 0.15 and after >= 0.15:
				_fire("decree", _direction.rotated(Vector3.UP, -0.12), 3)
				_fire("decree", _direction.rotated(Vector3.UP, 0.12), 3)

func _weapon_contact(direction: Vector3, length: float, radius: float, hit_id: String, drain := 0.0) -> void:
	if _hits.has(hit_id) or not _live_target(): return
	var shape := SphereShape3D.new()
	shape.radius = radius
	var start := global_position + Vector3.UP * (0.8 if enemy_id == "crown_shadow" else 1.05) + direction * 0.35
	var end := start + direction * length
	var hit := Sweep.sweep(self, start, end, shape, [get_rid()])
	if hit.is_empty() or hit.collider != _target: return
	var accepted: bool = _target.take_direct_damage(definition.damage, global_position) if _target.has_method("take_direct_damage") else _target.take_damage(definition.damage)
	if accepted:
		_hits[hit_id] = true
		drain_target_energy(drain)

func drain_target_energy(amount: float) -> float:
	if amount <= 0 or not _live_target() or not _target.has_method("spend_energy"): return 0
	var available = _target.get("energy")
	if available == null: return 0
	var drained := minf(amount, maxf(0, float(available)))
	return drained if drained > 0 and _target.spend_energy(drained) else 0.0

func _siphon_lamps() -> void:
	if is_instance_valid(ritual) and (ritual.grace > 0 or ritual.world.throne.protection>0): return
	light_siphon_requested.emit(self, 0.65 if boss_phase == 2 else 0.4)
	for lamp in get_tree().get_nodes_in_group("l5_lights"):
		if is_instance_valid(ritual) and lamp.lifetime <= 0.: continue
		if not lamp.has_method("is_lit") or not lamp.is_lit() or not lamp.has_method("drain_light"): continue
		if can_see(lamp.global_position):
			lamp.drain_light(0.65 if boss_phase == 2 else 0.4)
			# Actual travelling light after the cast, never a ground warning or aiming line.
			var mote := Node3D.new()
			get_parent().add_child(mote)
			mote.global_position = lamp.global_position + Vector3.UP * 1.8
			var material := preload("art.gd").material(Color("ffe3a3"), false, true)
			preload("art.gd").ellipsoid(mote, Vector3.ZERO, Vector3.ONE * 0.07, material)
			var tween := mote.create_tween()
			tween.tween_property(mote, "global_position", global_position + Vector3.UP * 2.5, 0.5)
			tween.tween_callback(mote.queue_free)
			_track(mote)

func _track(node: Node) -> void:
	_owned = _owned.filter(func(reference: WeakRef) -> bool:
		var owned: Node = reference.get_ref()
		return is_instance_valid(owned) and not owned.is_queued_for_deletion())
	_owned.append(weakref(node))

func take_direct_damage(amount: int, _at: Vector3) -> bool: return take_damage(amount)
func take_damage(amount: int) -> bool:
	if not is_encounter_active() or amount <= 0: return false
	if is_instance_valid(crown_target):
		crown_target.reject_body_hit()
		return false
	return _accept_damage(amount)

func hit_crown(amount: int) -> bool:
	if not is_encounter_active() or amount<=0 or not is_instance_valid(ritual): return false
	if not ritual.faults.is_empty(): return false
	if ritual.world.throne_lamps_lit(): amount *= 2
	elif ritual.world.throne.is_dark():
		# 累积十分之一伤害，避免小伤害取整后完全免疫或变成全伤。
		dark_damage += amount
		amount = floori(dark_damage/10.)
		dark_damage %= 10
		if amount==0: return false
	return _accept_damage(amount)

func _accept_damage(amount: int) -> bool:
	if is_instance_valid(ritual):
		if boss_phase == 1: amount = mini(amount, hp - floori(max_hp * 0.5))
		elif not ritual.faults.is_empty(): return false
	var applied := mini(hp, amount)
	hp -= applied
	hp_changed.emit(hp, max_hp)
	damage_received.emit(applied)
	_flash.flash()
	if hp <= 0:
		_die()
	elif is_boss() and boss_phase == 1 and hp * 2 <= max_hp:
		boss_phase = 2
		_visual.set_crown_broken(true)
		state_changed.emit("王冠开裂 · 朝贡增强")
		phase_changed.emit(2)
		dialogue_requested.emit("无光之王 / 冠中之声", Catalog.DIALOGUE.phase_two)
	return true

func apply_control(duration: float) -> void:
	if not is_encounter_active() or duration <= 0: return
	_control = maxf(_control, minf(duration, 0.3 if is_boss() else 2.0))
	_clear_owned()
	if phase != Phase.IDLE:
		phase = Phase.RECOVERY
		_remaining = _move.get("recovery", 0.7)
	velocity = Vector3.ZERO
	_pose(0)

func apply_slow(duration: float) -> void:
	if is_encounter_active(): _slow = maxf(_slow, clampf(duration, 0, 4))

func apply_weapon_slow(duration: float, factor: float) -> void:
	if not is_encounter_active() or is_boss() or duration <= 0: return
	_weapon_slow = maxf(_weapon_slow, duration)
	_weapon_factor = minf(_weapon_factor, clampf(factor, 0.6, 1))

func weapon_speed_factor(base: float) -> float:
	return minf(base, _weapon_factor) if _weapon_slow > 0 else base

func _clear_owned() -> void:
	telegraph.clear()
	for reference in _owned:
		var projectile: Node = reference.get_ref()
		if is_instance_valid(projectile):
			projectile.set_physics_process(false)
			projectile.queue_free()
	_owned.clear()

func _die() -> void:
	if _dead: return
	_dead = true
	_enabled = false
	_aggro = false
	_clear_owned()
	velocity = Vector3.ZERO
	set_physics_process(false)
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	if is_boss():
		_visual.crown.hide()
		crown_shattered.emit(crown_target.global_position + Vector3.UP if is_instance_valid(crown_target) else global_position + Vector3.UP * 2.6)
		dialogue_requested.emit("无光之王", Catalog.DIALOGUE.defeat)
	reward_requested.emit(reward_source_id, definition.gold)
	enemy_died.emit(self)
	died.emit()
	var tween := create_tween()
	tween.tween_property(_visual.body, "rotation:x", 0.5 if is_boss() else PI * 0.5, 0.45)
	if not is_boss():
		tween.tween_interval(0.35)
		tween.tween_callback(queue_free)

func _exit_tree() -> void:
	_clear_owned()
