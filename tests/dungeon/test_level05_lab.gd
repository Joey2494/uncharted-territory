extends SceneTree
const Codex = preload("res://data/enemy_codex.gd")
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()
func frames(n := 5) -> void:
	for i in n: await physics_frame
	await process_frame
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func run() -> void:
	change_scene_to_file("res://addons/ziyuan_level05/CombatLab.tscn")
	await frames(12)
	var lab := current_scene
	var player: CharacterBody3D
	for i in 4:
		lab.load_trial(i)
		await frames()
		player = lab.player
		player.set_physics_process(false)
		check(not lab.encounter.actors[0].is_encounter_active(), "trial " + str(i) + " waits for explicit start")
		lab._begin()
		var actor: Node3D = lab.encounter.actors[0]
		actor.set_physics_process(false)
		for other in lab.encounter.actors: other.set_physics_process(false)
		check(Codex.identify(actor) == lab.Catalog.IDS[i], "real actor identifies in unified codex")
		var trial_stats: Dictionary = lab.Catalog.definition(actor.enemy_id)
		check(actor.max_hp == trial_stats.hp and actor.definition.damage == trial_stats.damage, "trial actor matches its default balance")
		check(not player.get_node("ItemInventory").uses_shared_wallet, "trial inventory is not bound to permanent wallet")
		player.position = actor.position + Vector3(0, 0, 1.4)
		player.visuals.rotation.y = 0
		player.get_node("MeleeAttack").global_rotation = Vector3.ZERO
		await frames()
		var before: int = actor.hp
		check(player.get_node("MeleeAttack").try_melee_attack(), "actual player melee begins")
		await frames(30)
		check(actor.hp < before, "actual player sword damages " + actor.enemy_id)
		check(actor.get_node("HealthLabel")._current == actor.hp, "health bar tracks actual accepted damage")
		actor.apply_control(0.3)
		check(actor._control > 0, "actual enemy accepts player control contract")
		lab._pause()
		before = actor.hp
		check(not actor.take_damage(2), "paused trial rejects incoming damage")
		lab._pause()
		actor._control = 0
		actor._cooldown = 0
		actor.phase = actor.Phase.IDLE
		actor.perform_attack("wick" if i == 0 else ("thrust" if i == 1 else ("shards" if i == 2 else "decree")))
		actor._physics_process(actor._remaining)
		player._dead = true
		actor._physics_process(0.016)
		await frames()
		check(get_nodes_in_group("l5_projectiles").is_empty(), "target death cleans actual attack objects")
		lab.load_trial(i)
		await frames()
		check(lab.player.hp == 30 and lab.player.energy == lab.player.max_energy, "retry restores full local player resources")
		check(lab.encounter.living_count() == (2 if i == 1 else 1), "retry replaces roster without duplicates")
	lab._begin()
	lab.encounter.actors[0].set_physics_process(false)
	var king: Node3D = lab.encounter.actors[0]
	var facing: float = king._visual.chair.global_rotation.y
	lab.player.position = king.position + Vector3(4, 0, 0)
	king._aim()
	check(is_equal_approx(king._visual.chair.global_rotation.y, facing), "aiming never rotates the fixed throne")
	king.take_damage(999)
	check(lab._ended and lab._pending == 200, "boss victory finishes local trial and records local reward")
	check(lab.lamps.all(func(lamp: Node3D) -> bool: return lamp.is_lit()), "crown shatter restores palace lamps")
	var hp: int = lab.player.hp
	lab._rekindle()
	await frames(60)
	check(lab.player.hp == hp, "ordinary darkness never applies ambient damage")
	current_scene.queue_free()
	await frames()
	print("LEVEL05_LAB_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
