extends SceneTree

const Profile = preload("res://scripts/integration/player_profile.gd")
const Catalog = preload("res://addons/ziyuan_level07/catalog.gd")
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func frames(n := 4) -> void:
	for i in n: await physics_frame
	await process_frame

func press(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = true
	root.push_input(key)
	key.pressed = false
	root.push_input(key)

func run() -> void:
	Profile.override_path = "user://l7-lab-%d.cfg" % Time.get_ticks_usec()
	Profile.ensure_loaded()
	Profile.discovered_enemies.append("ruin_guard")
	var saved := Profile.discovered_enemies.duplicate()
	var coins := Profile.coins
	change_scene_to_file("res://addons/ziyuan_level07/CombatLab.tscn")
	await scene_changed
	var lab := current_scene
	for i in 4:
		var id := Catalog.IDS[i]
		lab.load_trial(i)
		await frames()
		var player: CharacterBody3D = lab.player
		var actor: CharacterBody3D = lab.actor
		var loadout := player.get_node("WeaponLoadout")
		check(player.hp == 30 and not player.get_node("ItemInventory").uses_shared_wallet, "isolated player " + id)
		check(not actor.is_encounter_active() and not actor.take_damage(1), "wait for enter " + id)
		check(lab._enemy_hp.is_visible_in_tree() and lab._enemy_hp.value == actor.hp and lab._enemy_hp.max_value == actor.max_hp, "visible full HP before start " + id)
		lab._advance()
		check(actor.is_encounter_active() and not id in lab.known, "start without unlock " + id)
		await frames()
		var bar: Control = actor.get_node("HealthLabel")._bar
		check(bar.is_visible_in_tree() and bar.size.y >= 22 and bar.size.x >= 82, "readable overhead bar before approach " + id)
		check(bar.get_global_rect().position.y > lab._enemy_hp.get_global_rect().end.y, "bar clears top HUD " + id)
		player.position = actor.position + Vector3.BACK * 1.8
		actor.set_physics_process(false)
		await frames()
		check(loadout.try_attack(), "auto lock attack starts " + id)
		await frames(32)
		check(actor.hp < actor.max_hp and actor.get_node("HealthLabel")._current == actor.hp, "real sword and HP bar " + id)
		check(lab._enemy_hp.value == actor.hp and is_equal_approx(bar.ratio, float(actor.hp) / actor.max_hp), "both bars show actual hit " + id)
		lab._pause()
		await frames()
		check(lab._enemy_hp.is_visible_in_tree() and lab._enemy_hp.value == actor.hp, "fixed HP stays during pause " + id)
		check(paused and not actor.take_damage(1), "pause freezes damage " + id)
		lab._pause()
		check(loadout.try_switch(), "switch to ranged " + id)
		player.position = actor.position + Vector3.BACK * 4.0
		await frames(16)
		var before: int = actor.hp
		check(loadout.try_attack(), "ranged attack starts " + id)
		await frames(32)
		check(actor.hp < before, "real projectile reaches collision " + id)
		if actor.is_boss(): actor.take_damage(999)
		actor.take_damage(999)
		check(not lab._enemy_hp.is_visible_in_tree() and not bar.is_visible_in_tree(), "death hides both bars " + id)
		check(lab._ended and lab.coins == Catalog.ENEMIES[id].gold and id in lab.known, "payout and local unlock " + id)
		lab._library()
		await frames()
		check(paused and lab._codex.detail_name.text == Catalog.ENEMIES[id].name and lab._codex.model_view.model != null, "trial dossier " + id)
		lab._codex.back_requested.emit()
		check(not paused, "return to trial " + id)
		lab._retry()
		await frames()
		check(lab.coins == 0 and lab.player.hp == 30 and lab.actor.hp == Catalog.ENEMIES[id].hp, "fresh retry " + id)
		check(lab.encounter.living_count() == 1 and get_nodes_in_group("l7_enemies").size() == 1, "no duplicate on retry " + id)
	check(lab.known == saved + Catalog.IDS and Profile.coins == coins and saved == Profile.discovered_enemies, "practice reads existing discoveries without writing progress")

	press(KEY_1)
	await frames()
	check(lab.selected == 0, "number key switches to shade")
	press(KEY_4)
	await frames()
	check(lab.selected == 3 and not lab._started, "four selects boss before inventory input")
	press(KEY_T)
	lab.actor.set_physics_process(false)
	await frames()
	var field: Node = lab.encounter.field
	check(lab.actor.boss_phase == 2 and field.lit_count() == 0 and is_instance_valid(field.veil), "T starts the seizure")
	check(not field.relight(), "veil blocks relight")
	for swing in 4:
		if not is_instance_valid(field.veil): break
		lab.player.get_node("WeaponLoadout").try_attack()
		await frames(37)
	check(not is_instance_valid(field.veil) and lab.coins == 0, "real melee disperses veil without payout")
	press(KEY_E)
	check(field.is_lit(2) and not field.dangerous_at(lab.player.global_position), "E rekindles south lamp")
	lab._retry()
	await frames()
	check(field.lit_count() == 3 and not field.flooding, "fresh arena on retry")
	await frames(140)
	check(not get_nodes_in_group("l7_stars").is_empty(), "automatic boss pattern")
	lab.player.take_damage(999)
	await frames()
	check(lab._ended and not field.active and get_nodes_in_group("l7_stars").is_empty() and lab.coins == 0, "defeat stops existing shots")
	lab.load_trial(1)
	lab._advance()
	for tick in 120:
		if lab.actor._move == "eclipse": break
		await physics_frame
	check(lab.actor._move == "eclipse" and lab.actor.lamp_index >= 0, "moth prefers a lit lamp")
	lab.player.position = lab.actor.position + Vector3.BACK * 1.65
	await frames()
	var interrupted_at: Vector3 = lab.actor.global_position
	check(lab.player.get_node("WeaponLoadout").try_attack(), "attack while moth folds wings")
	await frames(28)
	check(lab.actor.hp < lab.actor.max_hp and field.lit_count() == 3, "real hit interrupts eclipse")
	check(lab.actor.global_position.distance_to(interrupted_at) > 0.55, "moth breaks away from lamp")
	var hp_after_hit: int = lab.actor.hp
	for tick in 62:
		lab.player.get_node("WeaponLoadout").try_attack()
		await physics_frame
	check(lab.actor.hp < hp_after_hit and lab.player.hp == 25, "moth retaliates once under continued melee pressure")
	for tick in 300:
		if field.lit_count() < 3: break
		await physics_frame
	check(field.lit_count() == 2, "moth resumes snuffing after counter")
	lab.load_trial(2)
	lab._advance()
	await frames(90)
	var echo := get_first_node_in_group("l7_echoes")
	check(echo != null and echo.has_node("TakenShadow"), "stolen player model")
	if echo:
		var original: Dictionary = echo._casting.duplicate()
		check(not original.is_empty() and original.keys().all(func(mesh): return mesh.cast_shadow == 0), "player has lost shadow")
		lab.encounter.set_encounter_active(false)
		await frames()
		check(original.keys().all(func(mesh): return mesh.cast_shadow == original[mesh]), "player recovers shadow on cancel")
	lab.load_trial(0)
	lab._advance()
	await frames(125)
	check(lab.player.hp == 25, "shade closes and hits real player")
	lab.queue_free()
	await frames()
	print("LEVEL07_LAB_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
