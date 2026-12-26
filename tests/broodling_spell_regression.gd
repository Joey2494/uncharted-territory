extends SceneTree
const MAP = preload("res://scenes/dungeon/level02/Level02.tscn")
const Creature = preload("res://scenes/skills/creature_projectile.gd")
const Weapons = preload("res://scenes/weapons/weapon_catalog.gd")
var failures := 0
var checks := 0
func _initialize() -> void:
	preload("res://scripts/integration/player_profile.gd").override_path = "user://spell-regression.cfg"
	run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", message)
func frames(n: int) -> void:
	for i in n: await physics_frame
func run() -> void:
	var world: Node3D = MAP.instantiate()
	root.add_child(world)
	check(world.begin_run(), "start actual second-level scene")
	world.set_physics_process(false)
	var player: CharacterBody3D = world.player
	player.set_physics_process(false)
	player._invulnerability_remaining = 999.0
	var loadout: Node3D = player.get_node("WeaponLoadout")
	var mother: Node3D = world.get_node("Enemies/Relay1")
	mother.process_mode = Node.PROCESS_MODE_INHERIT
	mother.set_physics_process(false)
	for unit in world.get_node("Enemies").get_children(): unit.collision_layer = 0
	player.global_position = world.get_node("Devices/Relay").global_position + Vector3(-1.6, 0, 1)
	player.global_position.y = 0.025
	mother.global_position = player.global_position + Vector3.RIGHT * 6.5
	await frames(3)
	for weapon in ["practice", "rune", "frost", "fire"]:
		var hits := [0]
		for angle in [0.0, PI / 2, PI, -PI / 2]:
			var baby := Creature.new()
			world.get_node("Enemies").add_child(baby)
			var direction := Vector3.FORWARD.rotated(Vector3.UP, angle)
			baby.global_position = player.global_position + direction * 3.0 + Vector3.UP * 0.15
			baby.setup(mother, player, -direction, 1)
			baby.died.connect(func(): hits[0] += 1)
			await frames(35)
			loadout.slots.clear()
			loadout.slots.append(Weapons.state(weapon))
			loadout.slots.append(Weapons.state(weapon))
			loadout.active = 0
			loadout.action_remaining = 0
			player.energy = player.max_energy
			player.visuals.rotation.y = angle
			check(loadout.try_attack(), weapon + " actual weapon cast")
			await frames(55)
			if is_instance_valid(baby): baby.queue_free()
			await frames(2)
		check(hits[0] == 4, weapon + " hits low, moving broodlings from four directions: " + str(hits[0]))
	# The raised target must never let magic bypass the real room gate.
	var gate: StaticBody3D = world.get_node("Gates/RelayWest")
	gate.set_combat_locked(true)
	await frames(2)
	for weapon in ["practice", "rune", "frost", "fire"]:
		player.global_position = gate.global_position + Vector3.LEFT * 0.98
		player.global_position.y = 0.025
		player.visuals.rotation.y = -PI / 2
		var baby := Creature.new()
		world.get_node("Enemies").add_child(baby)
		baby.global_position = gate.global_position + Vector3.RIGHT * 1.2 + Vector3.UP * 0.15
		baby.setup(mother, player, Vector3.LEFT, 1)
		await frames(20)
		baby.set_physics_process(false)
		loadout.slots.clear()
		loadout.slots.append(Weapons.state(weapon))
		loadout.slots.append(Weapons.state(weapon))
		loadout.active = 0
		loadout.action_remaining = 0
		player.energy = player.max_energy
		var impacts := []
		loadout.fired.connect(func(shot): shot.impacted.connect(func(body): impacts.append(body)), CONNECT_ONE_SHOT)
		check(loadout.try_attack(), weapon + " cast towards closed gate")
		await frames(55)
		check(is_instance_valid(baby) and not baby.is_dead() and impacts.has(gate), weapon + " hits gate and leaves broodling unharmed")
		if is_instance_valid(baby): baby.queue_free()
		await frames(2)
	world.queue_free()
	await frames(3)
	root.get_node("MusicManager").stop_music()
	print("BROODLING_SPELL_RESULT ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
