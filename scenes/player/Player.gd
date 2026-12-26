extends CharacterBody3D

signal hp_changed(current: int, maximum: int)
signal damage_received(amount: int)
signal died
signal run_failed
signal revived
signal death_animation_finished
signal dodge_started
signal dodge_finished
signal energy_changed(current: float, maximum: float)
signal shield_changed(current: int, maximum: int)
signal feedback(message: String)

const CATALOG = preload("res://scenes/player/character_catalog.gd")
@export_enum("knight", "lan", "iron", "astra") var character_id: String = "knight"
var energy: float = 0.0
var max_energy: float = 40.0
var shield: int = 0
var max_shield: int = 0

@export_range(0.1, 30.0, 0.1) var move_speed: float = 8.0
@export_range(0.1, 30.0, 0.1) var walk_speed: float = 5.0
@export_range(0.1, 30.0, 0.1) var turn_speed: float = 12.0
@export_range(1, 100, 1) var max_hp: int = 10
@export_range(0.0, 2.0, 0.05) var hit_invulnerability: float = 0.6
@export_range(0.5, 6.0, 0.1) var dodge_distance: float = 3.0
@export_range(0.05, 0.5, 0.01) var dodge_duration: float = 0.2
@export_range(0.0, 1.0, 0.01) var dodge_invulnerability: float = 0.2
@export_range(0.1, 3.0, 0.05) var dodge_cooldown: float = 0.8

@onready var visuals: Node3D = $Visuals
@onready var _attack: Node3D = $MeleeAttack
@onready var _hit_flash: Node = $HitFlash
@onready var _items: Node3D = $ItemInventory

var hp: int
var _dead: bool = false
var revival_host: Node
var revival_pending := false
var _failure_confirmed := false
var web_remaining := 0.0
var _web_visual: Node3D
var _sand_slow_remaining := 0.0
var _sand_slow_factor := 1.0

func apply_level03_slow(duration: float, factor: float) -> void:
	if _dead or not can_process() or duration <= 0: return
	_sand_slow_remaining = maxf(_sand_slow_remaining, duration)
	_sand_slow_factor = clampf(factor, 0.25, 1.0)
	feedback.emit("沙咒迟缓 · 仍可翻滚脱离危险区域")

func apply_web(duration: float) -> void:
	if _dead: return
	web_remaining = maxf(web_remaining, minf(duration, 2.5))
	feedback.emit("蛛丝缠绕 · 移速降低，仍可翻滚")
	if not is_instance_valid(_web_visual):
		_web_visual = preload("res://scenes/skills/web_wrap.gd").new()
		add_child(_web_visual)
	else:
		_web_visual.form()

var _invulnerability_remaining: float = 0.0
var _dodge_remaining: float = 0.0
var _dodge_invulnerability_remaining: float = 0.0
var _dodge_cooldown_remaining: float = 0.0
var _dodge_direction: Vector3 = Vector3.ZERO
var _dodge_speed: float = 0.0
var _dodge_total_duration: float = 0.0
var _attack_was_enabled: bool = true
var floor_contact_recovery_enabled := false


func _enter_tree() -> void:
	# Keep the Knight node name as a shared animation/skeleton contract.
	if character_id != "knight":
		var original := get_node("Visuals/Model/Knight")
		var holder := original.get_parent()
		holder.remove_child(original)
		original.free()
		var model := CATALOG.create_model(character_id)
		model.name = "Knight"
		holder.add_child(model)

func _ready() -> void:
	var data := CATALOG.definition(character_id)
	max_hp = data.hp
	max_energy = data.energy
	energy = max_energy
	max_shield = data.shield
	shield = max_shield
	walk_speed = data.walk
	move_speed = data.run
	_attack.attack_damage = CATALOG.DATA[character_id].attack
	hp = max_hp
	refresh_upgrade_stats(true)

## Called only before a run or by the menu upgrade screen, never during combat.
func refresh_upgrade_stats(fill_resources: bool = false) -> void:
	var data := CATALOG.definition(character_id)
	max_hp = data.hp
	max_energy = data.energy
	max_shield = data.shield
	hp = max_hp
	energy = max_energy if fill_resources else minf(energy,max_energy)
	shield = max_shield if fill_resources else mini(shield,max_shield)
	hp_changed.emit(hp,max_hp)
	energy_changed.emit(energy,max_energy)
	shield_changed.emit(shield,max_shield)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("dodge") and not event.is_echo():
		try_dodge()
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	_invulnerability_remaining = maxf(0.0, _invulnerability_remaining - delta)
	web_remaining = maxf(0, web_remaining - delta)
	_sand_slow_remaining = maxf(0, _sand_slow_remaining - delta)
	if is_instance_valid(_web_visual): _web_visual.visible = web_remaining > 0 and not _dead
	_dodge_invulnerability_remaining = maxf(0.0, _dodge_invulnerability_remaining - delta)
	_dodge_cooldown_remaining = maxf(0.0, _dodge_cooldown_remaining - delta)
	if _dodge_cooldown_remaining < 0.000001:
		_dodge_cooldown_remaining = 0.0
	var move_direction := _get_move_direction()
	# Astra's movement keys aim the held/casting field without walking away.
	if $CharacterAbility.is_casting(): move_direction = Vector3.ZERO
	var dodging := is_dodging()
	if dodging:
		# move_and_slide uses the entire physics delta. Scale the last step so
		# short durations cannot move farther than the configured distance.
		var step_fraction := minf(delta, _dodge_remaining) / delta
		velocity.x = _dodge_direction.x * _dodge_speed * step_fraction
		velocity.z = _dodge_direction.z * _dodge_speed * step_fraction
	else:
		var speed := move_speed if Input.is_action_pressed("sprint") else minf(walk_speed, move_speed)
		if web_remaining > 0: speed *= 0.35
		if _sand_slow_remaining > 0: speed *= _sand_slow_factor
		if $CharacterAbility.is_guarding():
			speed *= 0.5
		velocity.x = move_direction.x * speed
		velocity.z = move_direction.z * speed
	if not is_on_floor():
		velocity += get_gravity() * delta
	else:
		velocity.y = 0.0
	_move_with_floor_recovery(delta)

	if dodging:
		_dodge_remaining = maxf(0.0, _dodge_remaining - delta)
		if _dodge_remaining < 0.000001:
			_finish_dodge()
	elif not move_direction.is_zero_approx():
		if $CharacterAbility.is_guarding():
			return
		var target_yaw := atan2(-move_direction.x, -move_direction.z)
		visuals.rotation.y = lerp_angle(
			visuals.rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta)
		)


## Fourth-level prop corners can consume every slide on the floor margin.
## Retry only a completely stalled, floor-only contact. Validate a tiny
## vertical skin correction, then use normal sliding/snap for all movement.
func _move_with_floor_recovery(delta: float) -> void:
	var before := global_position
	var requested_velocity := velocity
	var motion := Vector3(velocity.x,0,velocity.z)*delta
	move_and_slide()
	if not floor_contact_recovery_enabled or motion.is_zero_approx(): return
	if Vector2(global_position.x-before.x,global_position.z-before.z).length_squared() > 0.00000001: return
	if not is_on_floor() or get_slide_collision_count() < max_slides: return
	var floor_bodies: Array[RID] = [get_rid()]
	for i in get_slide_collision_count():
		var contact := get_slide_collision(i)
		if contact.get_normal().dot(Vector3.UP) < 0.999: return
		if not contact.get_collider() is StaticBody3D or contact.get_collider().name != "Deck": return
		if not contact.get_collider_rid() in floor_bodies: floor_bodies.append(contact.get_collider_rid())
	var lift := Vector3.UP*0.005
	# A normal sweep can repeat the false floor hit even when moving up.
	# Sweep the correction with only those support bodies excluded.
	# Exclude only the already-confirmed support contacts; their convex margin
	# is precisely the false overlap being corrected, never the prop/walls.
	var query := PhysicsTestMotionParameters3D.new()
	query.from = global_transform
	query.motion = lift
	query.margin = safe_margin
	query.exclude_bodies = floor_bodies
	if PhysicsServer3D.body_test_motion(get_rid(),query): return
	global_position += lift
	velocity = requested_velocity
	move_and_slide()
	apply_floor_snap()

func _get_move_direction() -> Vector3:
	var direction := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	return Vector3(direction.x, 0.0, direction.y)


func try_dodge() -> bool:
	if not is_node_ready() or not can_process() or _dead or is_dodging() or _dodge_cooldown_remaining > 0.0 or not is_on_floor():
		return false
	if not _attack.can_chain_cast() or (has_node("WeaponLoadout") and $WeaponLoadout.action_remaining > 0):
		return false
	_dodge_direction = _get_move_direction()
	if _dodge_direction.is_zero_approx():
		_dodge_direction = -visuals.global_basis.z
		_dodge_direction.y = 0.0
	_dodge_direction = _dodge_direction.normalized()
	var duration := maxf(dodge_duration, 0.01)
	_dodge_speed = dodge_distance / duration
	_dodge_total_duration = duration
	_dodge_remaining = duration
	_dodge_invulnerability_remaining = clampf(dodge_invulnerability, 0.0, duration)
	_dodge_cooldown_remaining = maxf(dodge_cooldown, duration)
	_attack_was_enabled = _attack.attack_enabled
	_attack.attack_enabled = false
	_attack.cancel_attack()
	# Keep the starting facing so forward/back/side dodges match their displacement.
	dodge_started.emit()
	return true


func _finish_dodge() -> void:
	_dodge_remaining = 0.0
	_dodge_invulnerability_remaining = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	_attack.attack_enabled = _attack_was_enabled and not _dead
	dodge_finished.emit()


func is_dodging() -> bool:
	return _dodge_remaining > 0.0


func get_dodge_direction() -> Vector3:
	return _dodge_direction


func get_dodge_progress() -> float:
	return clampf(1.0 - _dodge_remaining / maxf(_dodge_total_duration, 0.01), 0.0, 1.0)


func get_dodge_cooldown_remaining() -> float:
	return _dodge_cooldown_remaining


func is_invulnerable() -> bool:
	return has_meta("arrival_protection") or _invulnerability_remaining > 0.0 or _dodge_invulnerability_remaining > 0.0

func is_dodge_invulnerable() -> bool:
	return is_dodging() and _dodge_invulnerability_remaining > 0.0


func is_dead() -> bool:
	return _dead

func can_revive() -> bool:
	return is_node_ready() and _dead and not _failure_confirmed and max_hp > 0 and $DeathAnimation._completed

## Replaceable basic revival: same position, full HP by default, no map or ability cooldown reset.
func revive(restored_hp: int = -1, protection_seconds: float = preload("res://data/item_catalog.gd").REVIVE_PROTECTION_SECONDS) -> bool:
	if not can_revive(): return false
	$DeathAnimation.reset_for_revival()
	_dead = false
	revival_pending = false
	_failure_confirmed = false
	web_remaining = 0.0
	_sand_slow_remaining = 0.0
	_dodge_cooldown_remaining = 0.0
	hp = clampi(max_hp if restored_hp < 0 else restored_hp,1,max_hp)
	velocity = Vector3.ZERO
	_invulnerability_remaining = maxf(0.0,protection_seconds)
	_dodge_remaining = 0.0
	_dodge_invulnerability_remaining = 0.0
	_attack.process_mode = Node.PROCESS_MODE_INHERIT
	_attack.attack_enabled = true
	set_physics_process(true)
	set_process_unhandled_input(true)
	$EnergyShock.set_process_unhandled_input(true)
	_items.set_process_unhandled_input(true)
	$LocomotionAnimation.reset_for_revival()
	hp_changed.emit(hp,max_hp)
	revived.emit()
	return true


func confirm_death() -> void:
	if not _dead or _failure_confirmed: return
	revival_pending = false
	_failure_confirmed = true
	run_failed.emit()


func heal(amount: int, menu: Node = null) -> int:
	var menu_healing: bool = is_instance_valid(menu) and menu.is_in_group("commerce_controllers") \
		and menu.has_method("allows_inventory_action") and menu.allows_inventory_action(_items, false)
	if not is_node_ready() or (not can_process() and not menu_healing) or _dead or amount <= 0:
		return 0
	var restored := mini(amount, max_hp - hp)
	if restored > 0:
		hp += restored
		hp_changed.emit(hp, max_hp)
	return restored


# Carry fractional points between attacks instead of doubling a 1 HP hit.
var _bonus_hundredths := 0

func get_attack_damage(base_damage: int) -> int:
	var weapon: Dictionary = $WeaponLoadout.current()
	var percent := mini(30, CATALOG.Profile.character_level(character_id,"attack") * 10 + int(weapon.get("damage_percent",0)))
	_bonus_hundredths += base_damage * percent
	var bonus := floori(_bonus_hundredths / 100.0)
	_bonus_hundredths %= 100
	return _items.get_attack_damage(base_damage + bonus)

func get_spell_cost() -> float:
	return 5.0

func restore_energy(amount: float, menu: Node = null) -> float:
	var menu_use: bool = is_instance_valid(menu) and menu.is_in_group("commerce_controllers") and menu.has_method("allows_inventory_action") and menu.allows_inventory_action(_items, false)
	if _dead or (not can_process() and not menu_use) or amount <= 0.0: return 0.0
	var restored := minf(amount, max_energy - energy)
	if restored > 0.0:
		energy += restored
		energy_changed.emit(energy, max_energy)
	return restored

func spend_energy(amount: float) -> bool:
	if _dead or not can_process() or amount < 0.0 or energy + 0.000001 < amount:
		return false
	energy = maxf(0.0, energy - amount)
	energy_changed.emit(energy, max_energy)
	return true

func take_direct_damage(amount: int, source_position: Vector3, attack_id: String = "", blockable: bool = true) -> bool:
	if _dead or not can_process() or amount <= 0 or is_invulnerable():
		return false
	if blockable and $CharacterAbility.block_direct_hit(source_position, attack_id):
		return false
	return take_damage(amount)


func take_damage(amount: int) -> bool:
	if not is_node_ready() or not can_process() or _dead or amount <= 0 or is_invulnerable():
		return false
	if _items.guard_active:
		# Reserve the contact window before guard/UI signals can cause reentry.
		_invulnerability_remaining = maxf(hit_invulnerability, 0.05)
		if _items.consume_guard():
			return true
	var absorbed := mini(amount, shield)
	if absorbed > 0:
		shield -= absorbed
		shield_changed.emit(shield, max_shield)
		amount -= absorbed
		if amount == 0:
			_invulnerability_remaining = hit_invulnerability
			_hit_flash.flash()
			return true
	var applied := mini(amount, hp)
	hp -= applied
	_dead = hp == 0
	_invulnerability_remaining = hit_invulnerability
	_hit_flash.flash()
	hp_changed.emit(hp, max_hp)
	damage_received.emit(applied)
	if _dead:
		revival_pending = is_instance_valid(revival_host)
		if is_dodging():
			_finish_dodge()
		velocity = Vector3.ZERO
		set_physics_process(false)
		set_process_unhandled_input(false)
		$EnergyShock.set_process_unhandled_input(false)
		_items.set_process_unhandled_input(false)
		_attack.attack_enabled = false
		_attack.cancel_attack()
		_attack.process_mode = Node.PROCESS_MODE_DISABLED
		web_remaining = 0
		if is_instance_valid(_web_visual): _web_visual.hide()
		died.emit()
		if not revival_pending: confirm_death()
	return true
