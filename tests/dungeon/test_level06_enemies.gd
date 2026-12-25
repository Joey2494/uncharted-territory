extends SceneTree
const Catalog = preload("res://addons/ziyuan_level06/catalog.gd")
const Codex = preload("res://data/enemy_codex.gd")
const Encounter = preload("res://addons/ziyuan_level06/encounter.gd")
var failures := 0
var checks := 0
var world := Node3D.new()
var player := Target.new()

class Target extends CharacterBody3D:
	var hp := 100
	var energy := 40.0
	var guarding := false
	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		var shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.height = 1.8
		capsule.radius = 0.4
		shape.shape = capsule
		shape.position.y = 0.9
		add_child(shape)
	func is_dead() -> bool: return hp <= 0
	func take_damage(amount: int) -> bool:
		hp -= amount
		return true
	func take_direct_damage(amount: int, _at: Vector3) -> bool:
		return false if guarding else take_damage(amount)
	func spend_energy(amount: float) -> bool:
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

func block(at: Vector3, size: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	wall.add_child(shape)
	world.add_child(wall)
	wall.position = at
	return wall

func fresh(id: String, distance := 4.0) -> Node3D:
	for actor in get_nodes_in_group("l6_enemies"): actor.queue_free()
	await frames()
	player.hp = 100
	player.energy = 40
	player.guarding = false
	player.position = Vector3(0, 0, -distance)
	var actor := Catalog.create(id, player)
	world.add_child(actor)
	actor.set_physics_process(false)
	actor.set_encounter_active(true)
	actor._cooldown = 0
	await frames()
	return actor

func release(actor: Node, move: String) -> void:
	check(actor.perform_attack(move), "begin " + move)
	actor._physics_process(actor._remaining)
	check(actor.phase == actor.Phase.ACTIVE, "release " + move)

func run() -> void:
	root.add_child(world)
	world.add_child(player)
	block(Vector3.DOWN * 0.25, Vector3(50, 0.5, 50))
	await frames()
	await contracts()
	await smith()
	await beast()
	await knight()
	await furnace()
	await cover()
	await rooms()
	world.queue_free()
	await frames()
	print("LEVEL06_ENEMIES_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)

func contracts() -> void:
	for i in 4:
		var id := Catalog.IDS[i]
		var file: String = ["NightSmith", "SlagBeast", "CharredKnight", "NightFurnace"][i]
		var scene: Node = load("res://addons/ziyuan_level06/" + file + ".tscn").instantiate()
		world.add_child(scene)
		check(Codex.identify(scene) == id and scene.max_hp == Codex.stats(id).hp, "dossier " + id)
		check(not scene.take_damage(1) and not scene.is_encounter_active(), "starts dormant " + id)
		check(not scene.bind_target(null) and scene.bind_target(player), "target binding " + id)
		scene.set_encounter_active(true)
		check(not scene.perform_attack(), "reaction time " + id)
		scene.queue_free()
		for move: String in Catalog.ENEMIES[id].moves:
			var actor := await fresh(id)
			if move == "gaze": actor.take_damage(actor.hp / 2)
			check(actor.perform_attack(move) and not actor.perform_attack(move), "no overlapping moves " + move)
			var wind: float = actor._remaining
			actor.take_damage(1)
			check(actor._remaining == wind and actor.phase == actor.Phase.WINDUP, "hit keeps telegraph " + move)
			actor._physics_process(wind * 0.65)
			var aim: Vector3 = actor._direction
			player.position.x += 3.0
			actor._physics_process(actor._remaining)
			check(actor._direction == aim and player.hp == 100, "locked direction " + move)
			actor.apply_control(1.0)
			check(actor.phase == actor.Phase.RECOVERY and actor._remaining == actor._timing.recovery, "control preserves full recovery " + move)
			await frames()
			check(get_nodes_in_group("l6_projectiles").is_empty() and get_nodes_in_group("l6_trails").is_empty(), "cancel all hazards " + move)

func smith() -> void:
	var worker := await fresh("night_smith", 7)
	var arm: Node3D = worker.get_node("Visuals/Body/Arms")
	var angle := arm.rotation.x
	worker._physics_process(0.35)
	check(not worker._aggro and worker.phase == 0 and worker.position.is_zero_approx() and arm.rotation.x != angle, "loops feeding while distant")
	player.position.z = -4.0
	await frames()
	worker._physics_process(0.1)
	check(worker._move == "lunge", "approach triggers lunge")
	worker._physics_process(worker._remaining)
	worker._physics_process(0.35)
	check(player.hp == 95 and worker.position.z < -2.8, "swept accelerating hit")
	worker = await fresh("night_smith", 1.3)
	release(worker, "scoop")
	worker._physics_process(0.11)
	worker._physics_process(0.12)
	check(player.hp == 95, "tray only hits once")
	worker = await fresh("night_smith", 7)
	worker.take_damage(1)
	worker.apply_weapon_slow(2, 0.66)
	worker._physics_process(0.05)
	check(worker._aggro and is_equal_approx(absf(worker.velocity.z), worker.move_speed * 0.66), "ranged hit wakes worker and respects slow")

func beast() -> void:
	var beast_actor := await fresh("slag_beast", 7)
	release(beast_actor, "roll")
	beast_actor._physics_process(0.74)
	check(player.hp == 95 and beast_actor.position.z < -5.6, "roll strikes once")
	var trail: Node = beast_actor._trail
	trail.set_physics_process(false)
	check(trail._embers.size() >= 11, "continuous trail even with large step")
	player.position.z = -3
	trail._physics_process(0.1)
	trail._physics_process(0.4)
	check(player.hp == 93, "overlapping embers share cooldown")
	trail._physics_process(0.5)
	check(player.hp == 91, "standing in fire burns again")
	player.position.x = 2
	trail._physics_process(1.0)
	check(player.hp == 91, "normal darkness is safe")
	trail._physics_process(1.1)
	await frames()
	check(get_nodes_in_group("l6_trails").is_empty(), "fire expires after three seconds")
	beast_actor = await fresh("slag_beast")
	release(beast_actor, "roll")
	beast_actor._physics_process(0.2)
	beast_actor.take_damage(999)
	await frames()
	check(get_nodes_in_group("l6_trails").is_empty(), "kill extinguishes trail immediately")

func knight() -> void:
	var knight_actor := await fresh("charred_knight", 1.65)
	check(knight_actor.is_in_group("elite_enemies"), "elite skill resistance")
	release(knight_actor, "press")
	knight_actor._physics_process(0.16)
	knight_actor._physics_process(0.51)
	check(player.hp == 94, "gap after first punch")
	knight_actor._physics_process(0.36)
	check(player.hp == 88, "second punch lands independently")
	knight_actor.take_damage(3)
	check(knight_actor.hp == knight_actor.max_hp - 6, "double damage while recovering")
	knight_actor._physics_process(knight_actor._remaining)
	check(not knight_actor.perform_attack() and knight_actor._cooldown > 0, "cooldown starts after recovery")
	knight_actor = await fresh("charred_knight", 4.2)
	release(knight_actor, "ram")
	knight_actor._physics_process(0.44)
	check(player.hp == 94, "shoulder connects")

func furnace() -> void:
	var boss := await fresh("night_furnace", 6)
	check(not boss.perform_attack("gaze"), "eye locked in phase one")
	release(boss, "breath")
	check(get_nodes_in_group("l6_projectiles").size() == 3, "first fan")
	var lines: Array[String] = []
	boss.dialogue_requested.connect(func(_speaker: String, line: String): lines.append(line))
	boss.take_damage(64)
	boss.take_damage(1)
	check(lines == [Catalog.DIALOGUE.phase_two] and boss.boss_phase == 2, "one half-health line")
	check(boss.get_node("Visuals/Body/Mouth/Eye").visible and not boss.get_node("Visuals/Body/Mouth/Grate").visible, "broken shell exposes eye")
	check(boss.phase == boss.Phase.ACTIVE, "phase transition preserves attack")
	boss.set_encounter_active(false)
	await frames()
	check(get_nodes_in_group("l6_projectiles").is_empty(), "disabling clears fan")
	boss.set_encounter_active(true)
	boss._cooldown = 0
	release(boss, "breath")
	check(get_nodes_in_group("l6_projectiles").size() == 3, "second fan starts with three")
	boss._physics_process(.016)
	check(get_nodes_in_group("l6_projectiles").size() == 5, "second fan")
	player.hp = 0
	boss._physics_process(0.05)
	await frames()
	check(get_nodes_in_group("l6_projectiles").is_empty(), "dead target clears attacks")
	boss = await fresh("night_furnace", 6)
	boss.take_damage(64)
	boss._physics_process(0.01)
	check(boss._move == "gaze", "automatic phase two selection")
	boss._physics_process(boss._remaining)
	boss._physics_process(1.1)
	check(get_nodes_in_group("l6_projectiles").size() == 7 and boss.position.is_zero_approx(), "stationary seven-shot sweep")
	boss = await fresh("night_furnace", 5)
	release(boss, "reflux")
	var orb: Node3D = get_first_node_in_group("l6_projectiles")
	orb.set_physics_process(false)
	player.position.x = 3
	await frames()
	for i in 45: orb._physics_process(1.0 / 60)
	check(orb.position.z < -6 and player.hp == 100, "outward shot misses a sidestep")
	player.position.x = 0
	player.energy = 3
	await frames()
	for i in 14:
		if not orb.is_queued_for_deletion(): orb._physics_process(1.0 / 60)
	check(player.hp == 93 and player.energy == 0, "returning shot drains only available energy")
	boss = await fresh("night_furnace", 3)
	player.guarding = true
	release(boss, "reflux")
	await frames(28)
	check(player.hp == 100 and player.energy == 40, "blocked shot cannot steal energy")

func cover() -> void:
	var wall := block(Vector3(0, 0.9, -1.6), Vector3(6, 1.8, 0.16))
	for id in Catalog.IDS:
		var actor := await fresh(id, 4.5)
		check(not actor.clear_path(actor.position, player.position), "cover blocks sight " + id)
		release(actor, actor.definition.moves.keys()[0])
		actor._physics_process(actor._remaining)
		await frames(20)
		check(actor.position.z > -1.55 and player.hp == 100, "cover blocks hit " + id)
		if id == "slag_beast":
			check(actor._trail._embers.all(func(e: Node3D): return e.position.z > -1.55), "no embers beyond cover")
		if actor.is_boss(): check(get_nodes_in_group("l6_projectiles").is_empty(), "black fire absorbed by wall")
		actor.queue_free()
	wall.queue_free()
	await frames()

func rooms() -> void:
	var room := Encounter.new()
	world.add_child(room)
	var lines := []
	var events := []
	room.dialogue_requested.connect(func(_speaker: String, line: String): lines.append(line))
	room.reward_requested.connect(func(id: String, amount: int): events.append([id, amount]))
	room.furnace_stopped.connect(func(_at: Vector3): events.append("stop"))
	room.encounter_cleared.connect(func(): events.append("clear"))
	check(room.spawn_roster(player, [{"id":"night_furnace", "position":Vector3.ZERO, "hp":90, "damage":3}], "l6:core"), "spawn valid roster")
	check(not room.spawn_roster(player, [{"id":"bad"}], "l6:test") and room.living_count() == 1, "invalid replacement keeps old encounter")
	var boss := room.actors[0]
	room.set_encounter_active(true)
	check(boss.hp == 90 and boss.definition.damage == 3 and lines == [Catalog.DIALOGUE.intro], "host overrides and opening")
	boss.take_damage(999)
	boss.take_damage(999)
	check(events == ["stop", ["l6:core:0", 240], "clear"] and room.living_count() == 0, "stop, payout and clear exactly once")
	await frames()
	check(is_instance_valid(boss) and boss.collision_layer == 0 and not boss.get_node("Visuals/Body/Mouth/Grate").visible, "cold furnace remains and passage opens")
	room.clear_encounter()
	check(room.actors.is_empty(), "room reset")
