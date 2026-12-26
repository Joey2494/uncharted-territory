extends CharacterBody3D
signal hp_changed(current: int, maximum: int)
signal damage_received(amount: int)
signal died
signal enemy_died(enemy: Node3D)
signal reward_requested(source_id: String, coins: int)
signal attack_telegraphed(enemy_id: String, mode: int, duration: float)
signal attack_started(enemy_id: String, mode: int)
signal attack_resolved(enemy_id: String, mode: int)
signal status_requested(target: Node3D, status_id: String, duration: float, strength: float)
signal decoy_spawned(decoy: Node3D)
const Motion = preload("res://scenes/enemies/enemy_motion.gd")
const Warning = preload("res://scenes/enemies/attack_warning.gd")
const FLOCK_SECONDS := 6.0
const FORMATION_CHANGE := 0.5
const THORN_INTERVAL := 0.9
const THORN_WARNING := 0.7
const THORN_OPENING := 1.2
const Catalog = preload("room_catalog.gd")
const Visual = preload("room_visual.gd")
const FX = preload("effects.gd")
var _volley := preload("volley_reserve.gd").new()
const Collision = preload("res://scenes/skills/enemy_attack_collision.gd")
const BirdHitbox = preload("raven_hitbox.gd")
@export_enum("dawn_shade", "dawn_echo", "sun_puppet", "iron_thistle", "raven_roost") var enemy_id := "dawn_shade"
@export var target_path := NodePath("../Player")
@export var start_active := false
@export var reward_source_id := ""
@export var arena_center := Vector3.ZERO
@export var arena_size := Vector2(26, 22)
var definition: Dictionary
var hp := 1
var max_hp := 1
var _enabled := false
var _dead := false
var _target: Node3D
var _visual: Node3D
var _clock := 0.0
var _attack_cd := 1.5
var _split_cd := 0.0
var _control := 0.0
var _slow := 0.0
var _shared_hit_cd := 0.0
var _cycle := 0
var _echo_life := 6.0
var _owner_ref: WeakRef
var _echoes: Array[WeakRef] = []
var _bird_boxes: Array[Node3D] = []
var _dive_hits: Dictionary = {}
var _dive_target := Vector3.ZERO
var _dive_origin := Vector3.ZERO
var _dive_age := -1.0
var _flash: Node
var _health: Node3D
var _attack_phase := 0 # 0 idle, 1 windup, 2 active, 3 recovery
var _attack_remaining := 0.0
var _attack_mode := 0
var _attack_direction := Vector3.FORWARD
var _aggro := false
var _zones: Array[MeshInstance3D] = []
var _spike_sites: Array[Vector3] = []
var _lock: Label3D
var _lock_lost := false
var flock_stage := 0
var stage_elapsed := 0.0
var stage_completed := false
var _stance: Label3D
var _dive_paths: Array[Vector3] = []
func _ready() -> void:
	definition = Catalog.definition(enemy_id)
	_attack_cd = definition.get("reaction", 0.65)
	max_hp = definition.hp if enemy_id in ["raven_roost","dawn_echo"] else Motion.level_hp(definition.hp,4)
	hp = max_hp
	collision_layer = 4
	# 曦影和群鸦不挡玩家身体，但仍可被现有近战与弹丸命中。
	collision_mask = 1 if enemy_id in ["dawn_shade", "dawn_echo", "raven_roost"] else 3
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.7 if enemy_id == "iron_thistle" else 0.45
	capsule.height = 2.2
	shape.position.y = 1.1
	shape.shape = capsule
	add_child(shape)
	Motion.setup(self,4)
	_visual = get_node_or_null("Visuals")
	if _visual == null:
		_visual = Visual.new()
		_visual.enemy_id = enemy_id
		add_child(_visual)
	_visual.build(enemy_id)
	_flash = preload("res://scenes/ui/hit_flash_3d.gd").new()
	_flash.visual_root = NodePath("../Visuals")
	_visual.name = "Visuals"
	add_child(_flash)
	_health = preload("res://scenes/ui/enemy_health_label_3d.tscn").instantiate()
	_health.name = "HealthLabel"
	_health.position.y = 3.0
	add_child(_health)
	_health.bind_health_source(self, hp, max_hp)
	# 假身复制本体的血条读数，保持镜像迷惑；仍然一击消散、不产生奖励。
	var owner_actor = _owner_ref.get_ref() if _owner_ref else null
	if is_decoy() and is_instance_valid(owner_actor):
		_health.update_hp(owner_actor.hp, owner_actor.max_hp)
		owner_actor.hp_changed.connect(_health.update_hp)
	if _target == null: _target = get_node_or_null(target_path)
	if enemy_id in ["dawn_shade", "dawn_echo"] and _target is PhysicsBody3D:
		# 虚影穿过玩家身体；形状仍保留给玩家攻击查询使用。
		add_collision_exception_with(_target)
		_target.add_collision_exception_with(self)
	if reward_source_id.is_empty(): reward_source_id = "l4:room:" + str(get_instance_id())
	add_to_group("l4_enemies")
	add_to_group("camera_targets")
	if enemy_id == "iron_thistle":
		_lock = _indicator("锁定",Color("ff694c"))
	if enemy_id == "raven_roost":
		_stance = _indicator("",Color("ffd67c"))
		_stance.position.y = 3.65
		# 根节点不占一只鸟的受击判定，七只鸟各自转发到共享生命。
		collision_layer = 0
		for i in 7:
			var proxy := BirdHitbox.new()
			add_child(proxy)
			proxy.setup(self)
			# 只忽略玩家与鸟的身体碰撞，保留敌人层供近战查询和独立弹丸命中。
			if _target is PhysicsBody3D:
				proxy.add_collision_exception_with(_target)
				_target.add_collision_exception_with(proxy)
			_bird_boxes.append(proxy)
	set_encounter_active(start_active)
func _indicator(message: String, tint: Color) -> Label3D:
	var label := Label3D.new()
	label.text = message
	label.font = preload("res://scenes/ui/dungeon_font.tres")
	label.font_size = 38
	label.pixel_size = 0.012
	label.outline_size = 11
	label.modulate = tint
	label.no_depth_test = true
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.hide()
	add_child(label)
	return label

func _zone(index: int) -> MeshInstance3D:
	while _zones.size() <= index: _zones.append(Warning.make(self))
	return _zones[index]

func _clear_warning() -> void:
	for zone in _zones: zone.hide()
	if _lock != null: _lock.hide()

func _show_warning() -> void:
	_clear_warning()
	if not Warning.enabled_for(self): return
	match enemy_id:
		"dawn_shade":
			Warning.show_sector(_zone(0),global_position,_attack_direction,1.30)
			Warning.show_sector(_zone(1),global_position,_attack_direction,7)
			_zone(1).material_override.albedo_color = Color(1,0.56,0.16,0.14)
		"sun_puppet": Warning.show_sector(_zone(0),global_position,_attack_direction,9.4)
		"iron_thistle":
			if _attack_mode == 1:
				_lock_lost = false
				for i in 7:
					var dir := _attack_direction.rotated(Vector3.UP,(i-3)*0.19)
					var at := global_position + Vector3.UP * Collision.PROJECTILE_HEIGHT
					var ray := PhysicsRayQueryParameters3D.create(at, at+dir*12.6, 1)
					var hit := get_world_3d().direct_space_state.intersect_ray(ray)
					Warning.show_lane(_zone(i),global_position,dir,at.distance_to(hit.get("position",ray.to)),1.1)
				_update_lock()
			else:
				_spike_sites.clear()
				for i in 6:
					var dir := Vector3(sin(i * TAU / 6), 0, cos(i * TAU / 6))
					var site := _clamp(global_position + dir * 2.0)
					_spike_sites.append(site)
					Warning.show_sector(_zone(i),site,dir,1.05)
		"raven_roost":
			_dive_paths.clear()
			if _attack_mode == 1:
				for i in 7:
					var angle := i * TAU / 7 + _clock * 0.35
					var a := _clamp(_dive_origin + Vector3(sin(angle),0,cos(angle))*3.4)
					var b := _clamp(_dive_target + a.direction_to(_dive_target)*2)
					_dive_paths.append_array([a,b])
					Warning.show_lane(_zone(i),a,a.direction_to(b),a.distance_to(b),1.6)
			else:
				Warning.show_lane(_zone(0),_dive_origin,_attack_direction,_dive_origin.distance_to(_dive_target),2.5)

func _update_lock() -> void:
	if _lock_lost: return
	if not can_see(_target.global_position):
		_lock_lost = true
		_clear_warning()
		_lock.text = "丢失目标"
		_lock.global_position = global_position + Vector3.UP * 3.5
	else:
		_lock.text = "◎ 锁定"
		_lock.global_position = _target.global_position + Vector3.UP * 2.5
	_lock.show()

func is_boss() -> bool: return false
func is_dead() -> bool: return _dead
func is_decoy() -> bool: return enemy_id == "dawn_echo"
func is_required_enemy() -> bool: return not is_decoy()
func is_encounter_active() -> bool: return _enabled and not _dead and can_process()
func bind_target(target: Node3D) -> bool:
	if not is_instance_valid(target) or not target.has_method("take_damage") or not target.has_method("is_dead"): return false
	_target = target
	return true
func set_encounter_active(active: bool) -> void:
	if _dead: return
	_enabled = active
	_aggro = active
	if not active:
		_clear_owned()
		_dive_age = -1
		_attack_cd = definition.get("reaction", 0.65)
		_attack_phase = 0
		_attack_remaining = 0.0
		_control = 0.0
	process_mode = Node.PROCESS_MODE_PAUSABLE if active else Node.PROCESS_MODE_DISABLED
func can_see(at: Vector3) -> bool:
	var start := global_position + Vector3.UP
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start, Vector3(at.x, start.y, at.z), 1, [get_rid()])).is_empty()
func _clamp(at: Vector3) -> Vector3:
	var half := arena_size * 0.5 - Vector2.ONE * 1.5
	return Vector3(clampf(at.x, arena_center.x - half.x, arena_center.x + half.x), arena_center.y + 0.05, clampf(at.z, arena_center.z - half.y, arena_center.z + half.y))
func _physics_process(delta: float) -> void:
	if is_instance_valid(_target) and _target.has_meta("arrival_protection"): return
	_weapon_slow_remaining = maxf(0.0,_weapon_slow_remaining-delta)
	if _weapon_slow_remaining <= 0: _weapon_slow_factor = 1.0
	if not is_encounter_active(): return
	if not is_instance_valid(_target) or _target.is_dead():
		_clear_owned()
		_attack_phase = 0
		_dive_age = -1.0
		return
	if enemy_id == "iron_thistle":
		_volley.prepare(self,"needle",7)
		_volley.prepare(self,"thorns",6)
	elif enemy_id == "sun_puppet":
		_volley.prepare(self,"heat",1)
	_clock += delta
	if flock_stage > 0:
		stage_elapsed += delta
		if not _stage_locked(): _stance.hide()
		if stage_elapsed < FORMATION_CHANGE: return
	if enemy_id == "iron_thistle" and _attack_phase == 1 and _attack_mode == 1: _update_lock()
	var released := false
	if _control > 0:
		_control = maxf(0.0, _control - delta)
	elif _attack_phase == 1:
		_attack_remaining = maxf(0.0, _attack_remaining - delta)
		if _attack_remaining <= 0.000001:
			_release_attack()
			released = true
	elif _attack_phase == 2 and enemy_id != "raven_roost":
		_attack_remaining = maxf(0.0, _attack_remaining - delta)
		if _attack_remaining <= 0.000001:
			attack_resolved.emit(enemy_id, _attack_mode)
			if enemy_id == "iron_thistle" and _attack_mode == 1:
				# 飞刺出手后第 0.2 秒标出六处落点，第 0.9 秒同时生效。
				_attack_phase = 1
				_attack_mode = 0
				_attack_remaining = THORN_WARNING
				_show_warning()
				attack_telegraphed.emit(enemy_id,_attack_mode,_attack_remaining)
			else:
				_attack_phase = 3
				_attack_remaining = THORN_OPENING if enemy_id == "iron_thistle" else definition.recovery
	elif _attack_phase == 3:
		_attack_remaining = maxf(0.0, _attack_remaining - delta)
		if _attack_remaining <= 0.0: _attack_phase = 0
	_split_cd = maxf(0, _split_cd - delta)
	_shared_hit_cd = maxf(0, _shared_hit_cd - delta)
	_slow = maxf(0, _slow - delta)
	if is_decoy():
		_echo_life -= delta
		var owner_actor = _owner_ref.get_ref() if _owner_ref else null
		if _echo_life <= 0 or not is_instance_valid(owner_actor) or owner_actor.is_dead():
			_die(false)
			return
	var offset := _target.global_position - global_position
	offset.y = 0
	var direction := offset.normalized()
	velocity = Vector3.ZERO
	if _control <= 0 and _attack_phase == 0:
		var speed: float = definition.speed * weapon_speed_factor(0.7 if _slow > 0 else 1)
		var desired := direction
		if enemy_id in ["dawn_shade", "dawn_echo"]:
			desired = direction.rotated(Vector3.UP, 1.2) if offset.length() < 6 else direction
		elif enemy_id == "raven_roost": desired = direction.rotated(Vector3.UP, 1.1) if offset.length() < 5 else direction
		velocity = desired * speed
		if _attack_cd <= 0 and not is_decoy() and _attack_phase == 0:
			if perform_attack(): velocity = Vector3.ZERO
	if _control <= 0: _attack_cd = maxf(0.0, _attack_cd - delta)
	if enemy_id not in ["dawn_shade", "dawn_echo", "raven_roost"]:
		velocity.y = -1
	if _attack_phase == 0 and _control <= 0: Motion.steer(self,_target.global_position,delta)
	move_and_slide()
	# Actual room walls delimit movement. The smaller attack-placement rectangle
	# used to pull guards back every frame, leaving players safe along wide walls.
	global_position.y = arena_center.y + 0.05
	if enemy_id != "raven_roost" and direction.length() > 0.01 and _attack_phase == 0: _visual.rotation.y = atan2(-direction.x, -direction.z)
	var pose_state: int = [0, 2, 3, 4][_attack_phase]
	var duration: float = [1.0, definition.windup, definition.active, definition.recovery][_attack_phase]
	_visual.pose(pose_state, clampf(1.0 - _attack_remaining / duration, 0.0, 1.0), velocity.length(), delta)
	if enemy_id == "raven_roost": _update_flock(0.0 if released else delta)
func perform_attack() -> bool:
	if not is_encounter_active() or not is_instance_valid(_target) or _target.is_dead() or _control > 0 or _attack_phase != 0 or is_decoy(): return false
	if flock_stage > 0 and stage_elapsed < FORMATION_CHANGE: return false
	_attack_cd = definition.period
	_cycle += 1
	_attack_mode = _cycle % 2
	if enemy_id == "iron_thistle": _attack_mode = 1
	if flock_stage > 0: _attack_mode = 1 if flock_stage == 1 else 0
	_attack_phase = 1
	_attack_remaining = definition.get("windup", 0.5)
	_attack_direction = (_target.global_position - global_position) * Vector3(1, 0, 1)
	_attack_direction = _attack_direction.normalized() if not _attack_direction.is_zero_approx() else Vector3.FORWARD
	if enemy_id != "raven_roost": _visual.rotation.y = atan2(-_attack_direction.x, -_attack_direction.z)
	_dive_origin = global_position
	_dive_target = _clamp(_target.global_position)
	_show_warning()
	attack_telegraphed.emit(enemy_id, _attack_mode, _attack_remaining)
	_visual.pose(2, 0.0, 0.0, 0.0)
	return true

func _release_attack() -> void:
	if not is_encounter_active() or _attack_phase != 1 or _control > 0: return
	_attack_phase = 2
	_clear_warning()
	_attack_remaining = definition.get("active", 0.25)
	attack_started.emit(enemy_id, _attack_mode)
	match enemy_id:
		"dawn_shade":
			if global_position.distance_to(_target.global_position) < 1.3 and can_see(_target.global_position): _hurt_player(global_position)
			if global_position.distance_to(_target.global_position) < 7 and can_see(_target.global_position):
				FX.burst(get_parent(), global_position + Vector3.UP * 1.8, Color("fbe8b6"), 0.6)
				status_requested.emit(_target, "dawn_blind", 0.85, 0.48)
				if _target.has_method("apply_dawn_blind"): _target.apply_dawn_blind(0.85, 0.48)
		"sun_puppet": _spawn_hazard("heat", global_position)
		"iron_thistle":
			if _attack_mode == 1:
				_attack_remaining = THORN_INTERVAL - THORN_WARNING
				if not _lock_lost: _fire_thorns()
			else:
				for at in _spike_sites: _spawn_hazard("thorns",at)
		"raven_roost":
			_dive_age = 0
			_dive_hits.clear()
	if enemy_id == "raven_roost":
		_attack_remaining = definition.get("active", 1.7)
func _spawn_hazard(kind: String, at: Vector3) -> void:
	var hazard := _volley.release(get_parent(),kind)
	hazard.launch(self, _target, kind, at)
func _fire_thorns() -> void:
	var dir := _attack_direction
	if not can_see(_target.global_position): return
	for i in 7:
		var bolt := _volley.release(get_parent(),"needle")
		bolt.global_position = global_position + Vector3.UP * Collision.PROJECTILE_HEIGHT
		bolt.speed = 7.0
		bolt.launch(self, _target, dir.normalized().rotated(Vector3.UP, (i - 3) * 0.19), definition.damage)

func _update_flock(delta: float) -> void:
	var previous_age := _dive_age
	if _dive_age >= 0: _dive_age += delta
	for i in 7:
		var a := i * TAU / 7 + _clock * 0.35
		var orbit := global_position + Vector3(sin(a) * 2.3, 0, cos(a) * 2.3)
		var at := orbit
		var swooping := false
		if _attack_phase == 1:
			var prep: float = 1.0 - _attack_remaining / definition.windup
			at = global_position + Vector3(sin(a), 0, cos(a)) * lerpf(2.3, 1.1, prep)
		if _dive_age >= 0:
			if _attack_mode == 1:
				# 四散后逐只穿过锁定点，每只起飞错开 0.12 秒。
				var t := clampf((_dive_age - i * 0.12) / 0.7, 0, 1)
				swooping = _dive_age >= i * 0.12 and previous_age < i * 0.12 + 0.7
				var start := _dive_paths[i*2]
				var end := _dive_paths[i*2+1]
				at = start.lerp(end, t) if t < 1 or swooping else orbit
			else:
				# 鸟群从开始即聚拢并前进，聚拢是本次攻击的实际运动。
				var t := clampf(_dive_age / 0.9, 0, 1)
				swooping = previous_age < 0.9
				at = _dive_origin.lerp(_dive_target, t) + Vector3(sin(a) * 0.45, 0, cos(a) * 0.45)
		at = _clamp(at)
		var bird: Node3D = _visual.birds[i]
		bird.global_position = at + Vector3.UP * (1.0 + sin(_clock * 3 + i) * 0.15)
		var proxy: Node3D = _bird_boxes[i]
		var previous := proxy.global_position
		if swooping and _attack_mode == 1 and previous_age <= i * 0.12: previous = _dive_paths[i*2]
		if swooping and _attack_mode == 0 and previous_age <= 0: previous = at
		proxy.global_position = at
		var nearest := Geometry3D.get_closest_point_to_segment(_target.global_position, previous, at)
		if swooping and _control <= 0 and not _dive_hits.has(-1) and not _dive_hits.has(i) and nearest.distance_to(_target.global_position) < 0.8 and can_see(at) and can_see(_target.global_position):
			_dive_hits[i] = true
			if _hurt_player(at): _dive_hits[-1] = true # 同一轮鸟群最多造成一次有效伤害。
	if _dive_age > 1.7:
		_dive_age = -1
		_attack_phase = 3
		_attack_remaining = definition.recovery
		if flock_stage > 0: stage_completed = true
		attack_resolved.emit(enemy_id, _attack_mode)
func _hurt_player(at: Vector3) -> bool:
	if _target.has_method("take_direct_damage"): return _target.take_direct_damage(definition.damage, at)
	return _target.take_damage(definition.damage)
func _stage_locked() -> bool:
	return flock_stage > 0 and (stage_elapsed < FLOCK_SECONDS or not stage_completed)

func _change_formation() -> void:
	flock_stage += 1
	stage_elapsed = 0.0
	stage_completed = false
	_clear_warning()
	_dive_age = -1
	_control = 0.0
	_attack_phase = 0
	_attack_cd = 0.0
	_attack_remaining = 0.0
	velocity = Vector3.ZERO
	_stance.text = "群鸦分散 · 逐只俯冲" if flock_stage == 1 else "群鸦聚拢 · 合围冲击"
	_stance.show()

func take_direct_damage(amount: int, _at: Vector3) -> bool: return take_damage(amount)
func take_damage(amount: int) -> bool:
	if not is_encounter_active() or amount <= 0: return false
	# 一个近战扇面碰到多只乌鸦时只能扣一次整群生命。
	if enemy_id == "raven_roost" and (_shared_hit_cd > 0 or _stage_locked()): return false
	_shared_hit_cd = 0.15
	var applied := mini(hp, amount)
	if enemy_id == "raven_roost" and flock_stage < 2:
		var threshold := ceili(max_hp * (0.66 if flock_stage == 0 else 0.33))
		if hp - applied <= threshold:
			applied = hp - threshold
			_change_formation()
	hp -= applied
	hp_changed.emit(hp, max_hp)
	damage_received.emit(applied)
	if is_instance_valid(_flash): _flash.flash()
	if hp <= 0: _die(not is_decoy())
	elif enemy_id == "dawn_shade" and _split_cd <= 0: split_mirrors()
	return true
func split_mirrors() -> void:
	_echoes = _echoes.filter(func(r: WeakRef) -> bool: return is_instance_valid(r.get_ref()) and not r.get_ref().is_dead())
	if not is_encounter_active() or _echoes.size() > 0 or _attack_phase in [1,2]: return
	_split_cd = 2.5
	var base := global_position
	# 本体与两假身使用相同外观，并同时换位；用世界碰撞测试拒绝穿墙。
	var slots: Array[Vector3] = []
	for i in 3:
		var candidate := _clamp(base + Vector3(sin(_clock + i * TAU / 3), 0, cos(_clock + i * TAU / 3)) * 1.7)
		if can_see(candidate): slots.append(candidate)
	if slots.size() < 3: return
	global_position = slots[(_cycle + int(_clock * 10)) % 3]
	for at in slots:
		if at.distance_to(global_position) < 0.1: continue
		var echo = get_script().new()
		echo.enemy_id = "dawn_echo"
		echo.bind_target(_target)
		echo.arena_center = arena_center
		echo.arena_size = arena_size
		echo._owner_ref = weakref(self)
		get_parent().add_child(echo)
		echo.global_position = at
		echo.set_encounter_active(true)
		_echoes.append(weakref(echo))
		decoy_spawned.emit(echo)
func apply_control(duration: float) -> void:
	if not is_encounter_active() or duration <= 0 or _stage_locked(): return
	_clear_warning()
	_control = maxf(_control, minf(duration, 2))
	_attack_phase = 3
	_attack_remaining = definition.recovery
	_attack_cd = maxf(_attack_cd, definition.recovery)
	_dive_age = -1.0
var _weapon_slow_remaining: float = 0.0
var _weapon_slow_factor: float = 1.0
func apply_weapon_slow(duration: float, factor: float) -> void:
	if is_in_group("bosses") or (has_method("is_boss") and call("is_boss")): return
	_weapon_slow_remaining = maxf(_weapon_slow_remaining,duration)
	_weapon_slow_factor = minf(_weapon_slow_factor,clampf(factor,0.6,1.0))
func weapon_speed_factor(base: float) -> float:
	return minf(base,_weapon_slow_factor) if _weapon_slow_remaining > 0 else base
func apply_slow(duration: float) -> void:
	if is_encounter_active(): _slow = maxf(_slow, minf(duration, 4))
func _clear_owned() -> void:
	_clear_warning()
	for ref in _echoes:
		var echo = ref.get_ref()
		if is_instance_valid(echo): echo._die(false)
	_echoes.clear()
	if not is_inside_tree(): return
	for hazard in get_tree().get_nodes_in_group("l4_hazards"):
		var source = hazard.get("_source")
		if source != null and source.get_ref() == self: hazard.queue_free()
func _die(reward: bool) -> void:
	if _dead: return
	_dead = true
	_enabled = false
	_health.update_hp(0, max_hp)
	_clear_owned()
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	for proxy in _bird_boxes: proxy.set_deferred("collision_layer", 0)
	set_physics_process(false)
	if reward: reward_requested.emit(reward_source_id, definition.gold)
	enemy_died.emit(self)
	died.emit()
	var tween := create_tween()
	tween.tween_property(_visual, "scale", Vector3.ONE * 0.01, 0.2)
	tween.tween_callback(queue_free)
