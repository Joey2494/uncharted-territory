extends "res://scenes/enemies/encounter_actor.gd"
signal shell_broken(at: Vector3)

const Catalog = preload("catalog.gd")
const Visual = preload("visual.gd")
const Flight = preload("night_attack.gd")
const Field = preload("night_field.gd")
const BREAKAWAY_TIME := 0.24
const COUNTER_CHASE_TIME := 1.25
@export var field_path: NodePath
var field: Field
var lamp_index := -1
var skill_echo := false
var _blocked := false
var _side := 1.0
var _counter_left := 0.0

func _init() -> void:
	enemy_id = "faceless_shade"
	_chapter = "l7"
	_catalog = Catalog
	_elite_id = "shadow_elder"
	_boss_id = "hui"
	_visual = Visual.new()

func _ready() -> void:
	if not field_path.is_empty(): field = get_node_or_null(field_path)
	super._ready()

func set_encounter_active(active: bool) -> void:
	if active and is_boss() and not _introduced and is_instance_valid(field) and field.lit_count() < 3:
		state_changed.emit("三灯接通后晦才会现形")
		return
	super.set_encounter_active(active)

func _reset_attack() -> void:
	super._reset_attack()
	lamp_index = -1
	_counter_left = 0.0

func _nearest_light() -> int:
	if not is_instance_valid(field) or not field.active: return -1
	var nearest := -1
	var best := INF
	for i in 3:
		if not field.is_lit(i): continue
		var pos := field.lamps[i].global_position
		var distance := pos.distance_squared_to(global_position)
		if distance < best and clear_path(global_position,pos):
			best = distance
			nearest = i
	return nearest

func _aim() -> void:
	if enemy_id == "light_devourer" and lamp_index >= 0 and is_instance_valid(field):
		_face(field.lamps[lamp_index].global_position)
	else:
		super._aim()

func _pursue() -> void:
	if enemy_id == "light_devourer":
		if _counter_left > 0:
			_counter_dive()
			return
		lamp_index = _nearest_light()
		if lamp_index >= 0:
			_aim()
			if _distance <= 1.52:
				if _cooldown <= 0: perform_attack("eclipse")
			else:
				# A player standing between us and the flame can block the body, not the sight ray.
				_steer(false)
			return
	_aim()
	var sight := clear_path(global_position, _target.global_position)
	if sight and _cooldown <= 0 and perform_attack(): return
	if is_boss(): return
	if enemy_id == "shadow_elder" and sight and _distance < 6.4:
		var angle := 2.6 if _distance < 3.4 else 1.49
		velocity = _direction.rotated(Vector3.UP, angle * _side) * move_speed * weapon_speed_factor(0.7 if _slow > 0 else 1.0)
	elif _distance > 1.04:
		_steer(sight)
		if enemy_id == "faceless_shade" and sight and _distance > 2.2:
			velocity = velocity.rotated(Vector3.UP, _side * 0.39)

func _counter_dive() -> void:
	_aim()
	if _cooldown > 0:
		# Slip sideways while facing the player. Don't back into a wall.
		var flank := _direction.rotated(Vector3.UP, _side * PI * 0.5)
		if test_move(global_transform, flank * 0.3): flank = -flank
		velocity = flank * move_speed * weapon_speed_factor(0.7 if _slow > 0 else 1.0)
		return
	var sight := clear_path(global_position, _target.global_position)
	if sight and perform_attack():
		_counter_left = 0.0
		return
	# A retreating or hidden player must not lure the moth away indefinitely.
	_counter_left = maxf(0.0, _counter_left - get_physics_process_delta_time())
	_steer(sight)

func _choose_move() -> String:
	match enemy_id:
		"faceless_shade":
			if _distance < 1.72: return "bite"
			if _distance < 3.6: return "rend"
		"light_devourer":
			if lamp_index >= 0: return "eclipse"
			if _distance < 6.5: return "dive"
		"shadow_elder":
			if _distance < 10: return "steal" if _cycle % 2 == 0 else "fold"
		"hui":
			if boss_phase == 2: return ["undertow","crescent","constellation"][_cycle % 3]
			return "constellation" if _cycle % 2 == 0 else "crescent"
	return ""

func _move_available(id: String) -> bool:
	if id == "eclipse":
		return is_instance_valid(field) and field.is_lit(lamp_index) and _distance <= 1.52
	if id == "undertow": return boss_phase == 2
	return true

func _star(angle: float, curve := 0.0, stolen := false) -> void:
	var flight := Flight.new()
	add_child(flight)
	flight.launch(_direction.rotated(Vector3.UP,angle),curve,_distance,stolen)

func _launch() -> void:
	_blocked = false
	_side = -_side
	match _move:
		"eclipse":
			if is_instance_valid(field) and field.is_lit(lamp_index):
				var pos := field.lamps[lamp_index].global_position
				if global_position.distance_to(pos) <= 1.7 and clear_path(global_position,pos):
					field.extinguish(lamp_index)
		"steal":
			if clear_path(global_position,global_position+_direction*_distance):
				_star(0,0,true)
		"fold":
			_star(0,1.85)
			_star(0,-1.85)
		"constellation":
			for i in [-1,0,1]: _star(i*0.28, i*0.32)
		"crescent":
			_star(-0.83 * _side)
		"undertow":
			_star(0,2.7)
			_star(0,-2.7)

func _active_tick(before: float, after: float) -> void:
	match _move:
		"constellation":
			if before==0. and after>0.:
				for i in [-2,2]: _star(i*0.28, i*0.32)
		"bite":
			if after >= 0.06 and before <= 0.2: _contact(1.22,0.32,0)
		"rend","dive":
			if _blocked: return
			var speed := 10.5 if _move == "dive" else 7.4
			_blocked = move_and_collide(_direction * (after-before) * speed) != null
			_contact(0.93,0.39,0)
		"crescent":
			for i in range(1,7):
				var beat := i * 0.115
				if before < beat and after >= beat: _star(lerpf(-0.83,0.83,i/6.0) * _side)
		"undertow":
			if before < 0.53 and after >= 0.53:
				for i in range(-1,2): _star(i*0.32)
			if before < 1.18 and after >= 1.18:
				_star(0,1.45)
				_star(0,-1.45)

func _incoming_damage(amount: int) -> int:
	if _move == "eclipse" and phase != Phase.IDLE and amount < hp:
		telegraph.clear()
		# Cancel only the lamp action. Further hits cannot restart the counter.
		var interrupted := phase == Phase.WINDUP
		var resolving := phase != Phase.RECOVERY
		lamp_index = -1
		_move = ""
		phase = Phase.IDLE
		_remaining = 0.0
		_cooldown = BREAKAWAY_TIME
		_counter_left = COUNTER_CHASE_TIME
		if resolving: attack_resolved.emit(enemy_id, "eclipse")
		state_changed.emit("蚀光被打断 · 准备反扑" if interrupted else "准备反扑")
	if is_boss() and is_instance_valid(field):
		# Do not skip the seizure with a high-damage finisher.
		if boss_phase == 1 and max_hp > 1: return mini(amount, hp - maxi(1, max_hp / 2))
		if field.lit_count() == 3: return amount * 2
	return amount

func _enter_second_phase() -> void:
	telegraph.clear()
	_clear_attacks()
	phase = Phase.IDLE
	_cooldown = 2.8
	_move = ""
	_visual.wound()
	if is_instance_valid(field): field.seize()
	state_changed.emit("抢光")

func _boss_defeated() -> void:
	if is_instance_valid(field): field.stop()
	dialogue_requested.emit("晦",Catalog.DIALOGUE.truce[0][1])
	shell_broken.emit(global_position)

func _clear_attacks() -> void:
	for node in get_children():
		if node is Flight:
			node.set_physics_process(false)
			node.hide()
			node.queue_free()
