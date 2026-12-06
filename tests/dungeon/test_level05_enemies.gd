extends SceneTree
const Catalog = preload("res://addons/ziyuan_level05/catalog.gd")
const Lamp = preload("res://addons/ziyuan_level05/palace_lamp.gd")
const Encounter = preload("res://addons/ziyuan_level05/encounter.gd")
var checks := 0
var failures := 0
var world: Node3D
var player: CharacterBody3D

class Target extends CharacterBody3D:
	var hp := 100
	var energy := 40.0
	var invulnerable := false
	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		var collider := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.4
		capsule.height = 1.8
		collider.shape = capsule
		collider.position.y = 0.9
		add_child(collider)
	func is_dead() -> bool: return hp <= 0
	func take_damage(amount: int) -> bool:
		if invulnerable: return false
		hp -= amount
		return true
	func take_direct_damage(amount: int, _at: Vector3) -> bool: return take_damage(amount)
	func spend_energy(amount: float) -> bool:
		if amount > energy: return false
		energy -= amount
		return true

func _initialize() -> void: run.call_deferred()
func frames(n := 3) -> void:
	for i in n: await physics_frame
	await process_frame
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func fresh(id: String) -> Node3D:
	for actor in get_nodes_in_group("l5_enemies"): actor.queue_free()
	await frames()
	player.hp = 100
	player.energy = 40
	player.invulnerable = false
	player.position = Vector3(0, 0, -1.6)
	var actor := Catalog.create(id, player)
	world.add_child(actor)
	actor.set_physics_process(false)
	return actor

func start(actor: Node, move: String) -> void:
	actor._cooldown = 0
	check(actor.perform_attack(move), actor.enemy_id + " starts " + move)

func release(actor: Node) -> void:
	actor._physics_process(actor._remaining)
	check(actor.phase == actor.Phase.ACTIVE, "windup transitions to active")

func run() -> void:
	world = Node3D.new()
	root.add_child(world)
	player = Target.new()
	world.add_child(player)
	await frames()
	for id in Catalog.IDS:
		var actor := await fresh(id)
		check(actor.hp == Catalog.ENEMIES[id].hp, id + " uses catalog HP")
		check(not actor.is_encounter_active() and not actor.take_damage(1), id + " dormant rejects damage")
		check(not actor.bind_target(null), id + " invalid target rejected")
		actor.set_encounter_active(true)
		actor.set_physics_process(false)
		check(not actor.perform_attack(), id + " activation grants reaction window")
		start(actor, Catalog.ENEMIES[id].moves[0].id)
		var before: int = player.hp
		check(not actor.perform_attack(), id + " no overlapping attacks")
		actor._physics_process(0.05)
		check(player.hp == before and actor.phase == actor.Phase.WINDUP, id + " windup does no damage")
		actor.apply_control(0.2)
		check(actor.phase == actor.Phase.RECOVERY, id + " control cancels windup")
		actor._physics_process(0.21)
		actor._physics_process(actor._remaining)
		check(actor.phase == actor.Phase.IDLE and player.hp == before, id + " interrupted attack cannot hit")
		actor.set_encounter_active(false)
		check(not actor.perform_attack(), id + " sleeping cannot attack")
	var maid := await fresh("palace_maid")
	maid.set_encounter_active(true)
	maid.set_physics_process(false)
	start(maid, "snuff")
	release(maid)
	maid._physics_process(0.12)
	check(player.hp == 97 and is_equal_approx(player.energy, 32), "lamp hit drains three HP and eight energy once")
	maid._physics_process(0.12)
	check(player.hp == 97 and player.energy == 32, "active contact cannot repeat its hit")
	check(maid.phase == maid.Phase.RECOVERY and not maid.perform_attack(), "recovery cannot be cancelled by a new attack")
	maid._physics_process(maid._remaining)
	check(not maid.perform_attack(), "cooldown begins after recovery")
	var guard := await fresh("headless_guard")
	guard.set_encounter_active(true)
	guard.set_physics_process(false)
	start(guard, "thrust")
	guard._physics_process(guard._remaining * 0.75)
	var committed: Vector3 = guard._direction
	player.position = Vector3(4, 0, -1.6)
	await frames()
	release(guard)
	check(guard._direction.is_equal_approx(committed), "final windup locks aim")
	guard._physics_process(0.1)
	check(player.hp == 100, "sidestepping committed thrust avoids damage")
	var shadow := await fresh("crown_shadow")
	var lamp := Lamp.new()
	world.add_child(lamp)
	lamp.position = Vector3(1, 0, 0)
	shadow.set_encounter_active(true)
	shadow.set_physics_process(false)
	check(shadow._light_escape().x < 0, "crown shadow flees lit palace lamps")
	lamp.drain_light(1)
	check(shadow._light_escape().is_zero_approx(), "unlit lamps do not repel shadow")
	lamp.rekindle()
	var king := await fresh("lightless_king")
	king.set_encounter_active(true)
	king.set_physics_process(false)
	var phases: Array[int] = []
	king.phase_changed.connect(func(value: int) -> void: phases.append(value))
	start(king, "tribute")
	release(king)
	check(is_equal_approx(lamp.charge, 0.6) and player.hp == 100, "tribute drains actual lamp, not ordinary darkness HP")
	king.take_damage(king.max_hp / 2)
	king.take_damage(1)
	check(king.boss_phase == 2 and phases == [2], "half HP transitions once")
	check(is_equal_approx(king._move.windup, 0.82), "phase transition preserves committed windup")
	king.phase = king.Phase.IDLE
	start(king, "eclipse")
	release(king)
	check(get_nodes_in_group("l5_projectiles").size() == 1, "king launches physical crown")
	var rewards: Array[int] = []
	var shatters: Array[Vector3] = []
	king.reward_requested.connect(func(_id: String, amount: int) -> void: rewards.append(amount))
	king.crown_shattered.connect(func(at: Vector3) -> void: shatters.append(at))
	king.take_damage(999)
	check(not king.take_damage(999) and rewards == [200] and shatters.size() == 1, "boss death rewards and shatters once")
	await frames()
	check(get_nodes_in_group("l5_projectiles").is_empty(), "death clears owned crown")
	await test_occlusion_and_cleanup()
	await test_guard_swings()
	await test_all_moves()
	await test_encounter()
	world.queue_free()
	await frames()
	print("LEVEL05_ENEMIES_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)

func test_occlusion_and_cleanup() -> void:
	var maid := await fresh("palace_maid")
	maid.set_encounter_active(true)
	maid.set_physics_process(false)
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3, 3, 0.25)
	shape.shape = box
	wall.add_child(shape)
	world.add_child(wall)
	wall.position = Vector3(0, 1, -0.85)
	await frames()
	start(maid, "snuff")
	release(maid)
	maid._physics_process(0.12)
	check(player.hp == 100 and player.energy == 40, "wall blocks lamp contact and energy theft")
	maid.phase = maid.Phase.IDLE
	start(maid, "wick")
	release(maid)
	await frames(24)
	check(player.hp == 100 and get_nodes_in_group("l5_projectiles").is_empty(), "physical candle projectile is absorbed by wall")
	wall.queue_free()
	await frames()
	maid.phase = maid.Phase.IDLE
	player.invulnerable = true
	start(maid, "snuff")
	release(maid)
	maid._physics_process(0.12)
	check(player.energy == 40, "dodge or rejected damage prevents energy theft")
	maid.phase = maid.Phase.IDLE
	start(maid, "wick")
	release(maid)
	maid.set_encounter_active(false)
	await frames()
	check(get_nodes_in_group("l5_projectiles").is_empty(), "deactivation clears projectiles")

func test_encounter() -> void:
	var encounter := Encounter.new()
	world.add_child(encounter)
	check(not encounter.spawn_roster(player, [{"id": "invalid", "position": Vector3.ZERO}], "test"), "adapter validates roster")
	check(encounter.spawn_roster(player, [{"id": "headless_guard", "position": Vector3.ZERO}], "l5:test"), "adapter creates dormant roster")
	var clears: Array[bool] = []
	encounter.encounter_cleared.connect(func() -> void: clears.append(true))
	check(encounter.living_count() == 1 and not encounter.actors[0].is_encounter_active(), "adapter remains dormant until host opens combat")
	encounter.set_encounter_active(true)
	encounter.actors[0].take_damage(999)
	check(encounter.living_count() == 0 and clears.size() == 1, "adapter reports room clear once")
	encounter.clear_encounter()
	check(encounter.actors.is_empty(), "adapter clears roster")
	encounter.queue_free()

func test_guard_swings() -> void:
	var guard := await fresh("headless_guard")
	guard.set_encounter_active(true)
	guard.set_physics_process(false)
	await frames()
	start(guard, "sabre")
	release(guard)
	guard._physics_process(0.24)
	check(player.hp == 96, "first physical sabre sweep hits once")
	guard._physics_process(0.08)
	check(player.hp == 96, "double slash has a real inter-strike gap")
	guard._physics_process(0.24)
	check(player.hp == 92, "reverse physical sweep is a second distinct strike")
	guard.apply_control(0.2)
	check(guard.phase == guard.Phase.RECOVERY, "control cancels active double slash")

func test_all_moves() -> void:
	for id in Catalog.IDS:
		var actor := await fresh(id)
		actor.set_encounter_active(true)
		actor.set_physics_process(false)
		for move in Catalog.ENEMIES[id].moves:
			actor.phase = actor.Phase.IDLE
			actor._clear_owned()
			player.position = Vector3(0, 0, -8)
			start(actor, move.id)
			check(actor._remaining == move.windup, move.id + " uses its distinct windup")
			release(actor)
			check(actor._remaining == move.active, move.id + " uses its distinct active duration")
			actor._physics_process(move.active)
			check(actor.phase == actor.Phase.RECOVERY and actor._remaining == move.recovery, move.id + " enters complete recovery")
			check(not actor.perform_attack(move.id), move.id + " cannot chain out of recovery")
			actor._physics_process(move.recovery)
			check(actor.phase == actor.Phase.IDLE and actor._cooldown > 0, move.id + " reaches cooldown only after recovery")
	var maid := await fresh("palace_maid")
	maid.set_encounter_active(true)
	maid.set_physics_process(false)
	player.energy = 3
	check(maid.drain_target_energy(8) == 3 and player.energy == 0, "energy theft clamps to remaining energy")
	maid._cooldown = 0
	check(not maid.perform_attack("invalid"), "unknown move does not start an attack")
