extends SceneTree
const Profile = preload("res://scripts/integration/player_profile.gd")
const Progress = preload("res://scripts/integration/campaign_progress.gd")
const Catalog = preload("res://data/enemy_codex.gd")
const Characters = preload("res://scenes/player/character_catalog.gd")
var checks := 0
var failures := 0
var host
var controller
var fixture_path := ""

func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)
func frames(n := 5) -> void:
	for i in n: await physics_frame
func load_host(path: String, start := true) -> void:
	print("CODEX_TEST loading ", path)
	paused = false
	Characters.selected_id = "knight"
	Characters.start_pending = false
	change_scene_to_file(path)
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == path and current_scene.is_node_ready(): break
	await frames(8)
	host = current_scene
	controller = host.get_node("EnemyCodexController")
	if start: host._on_run_started()
	# Chapter five opens the descent note with call_deferred after starting.
	if host.level_id == 5: await frames(2)
	if host._story.reader.is_open(): host._story.reader.close()
	host._player._invulnerability_remaining = 1000.0
	await frames()
func go(point: Vector3) -> void:
	host._player.global_position = point
	host._player.velocity = Vector3.ZERO
	await frames(6)
	for i in 90:
		if not host._player.has_meta("arrival_protection"): break
		await physics_frame
	await frames()
func confirm_battle_record() -> void:
	await frames(2)
	var reel: Node = host._dungeon.get_node_or_null("VictoryReel")
	if reel != null and reel.playing: await reel.finished
	if host._story.has_pending_battle_page():
		await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
		await frames(2)

func wait_popup(id: String) -> void:
	await confirm_battle_record()
	for frame in 220:
		if controller.unlock_card.current_id == id and controller.unlock_card.visible: break
		await physics_frame
	check(controller.unlock_card.visible and controller.unlock_card.current_id == id, "first defeat displays side card: " + id)
	check(not controller.is_open() and not paused and host._run_state == host.RunState.PLAYING, "unlock card leaves combat active")
func dismiss_card() -> void:
	controller.unlock_card.advance(4.1)
	await frames()
func drain_cards() -> void:
	for i in 12:
		if controller._pending.is_empty() and controller.unlock_card.current_id.is_empty(): return
		await dismiss_card()
	check(false,"图鉴队列应可自然翻完")

func dismiss() -> void:
	controller.close()
	await frames()
func press_b() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_B
	event.pressed = true
	root.push_input(event)
	event = InputEventKey.new()
	event.physical_keycode = KEY_B
	event.pressed = false
	root.push_input(event)
	await frames()
func run() -> void:
	fixture_path = "user://enemy-codex-" + str(Time.get_ticks_usec()) + ".cfg"
	Profile.override_path = fixture_path
	Progress.override_path = fixture_path + ".progress"
	Profile.ensure_loaded()
	Profile.coins = 900
	Profile.inventory = {0:2, 8:1}
	Profile.save()
	await test_legacy_profile()
	await test_menu_and_first_level()
	if not failures: await test_second_level()
	if not failures: await test_third_level()
	if not failures: await test_fourth_level()
	if not failures: await test_fifth_level()
	if not failures: await test_persistence_and_practice()
	if not failures: await test_models()
	paused = false
	if is_instance_valid(current_scene): current_scene.queue_free()
	await root.get_node("MusicManager").stop_music_and_drain()
	await frames()
	print("ENEMY_CODEX_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)

func test_legacy_profile() -> void:
	var old_path := fixture_path + ".legacy"
	var legacy := ConfigFile.new()
	legacy.set_value("profile", "coins", 123)
	legacy.set_value("profile", "discovered_enemies", ["ruin_guard", "witch"])
	legacy.save(old_path)
	Profile.override_path = old_path
	Profile.ensure_loaded()
	check(Profile.coins == 123 and Profile.discovered_enemies.is_empty(), "legacy encounters do not count as defeats; wallet is preserved")
	Profile.override_path = fixture_path
	Profile.ensure_loaded()

func test_menu_and_first_level() -> void:
	await load_host("res://Main.tscn", false)
	check(Profile.discovered_enemies.is_empty() and not controller.is_open(), "start menu and preloaded enemies do not unlock anything")
	host._start_screen.get_node("%BestiaryButton").pressed.emit()
	check(controller.is_open() and paused and host._run_state == host.RunState.CODEX, "title button opens empty bestiary")
	controller.screen.select_enemy("witch")
	check(controller.screen.detail_name.text == "尚未辨明" and not controller.screen.detail_attacks.text.contains("孢弹"), "locked entry hides its identity and abilities")
	check(controller.screen.model_view.model == null, "undefeated enemies do not reveal their model or silhouette")
	controller.screen.select_category("首领 Boss")
	check(controller.screen.cards.size() == 7 and controller.screen.cards.has("hui") and controller.screen.cards.has("night_furnace") and controller.screen.cards.has("lightless_king"), "boss tab includes all second-act bosses")
	await dismiss()
	check(host._run_state == host.RunState.MENU and not paused and host._start_screen.visible, "closing title bestiary restores the menu")
	await press_b()
	check(controller.is_open(), "physical B hotkey opens the codex")
	await press_b()
	check(not controller.is_open() and host._run_state == host.RunState.MENU, "physical B closes it without opening another menu")
	host._on_run_started()
	host.get_node("RunBindings").tutorial.skip()
	await frames(85)
	host._dungeon.watch._answer(3)
	await go(host._dungeon.get_node("Regions/Crossroads").global_position + Vector3(0, 0.05, 0))
	check(Profile.discovered_enemies.is_empty() and not controller.is_open() and not controller.unlock_card.visible, "entering combat does not unlock or show anything")
	var guard = host._dungeon.get_node("MeleeEnemy")
	controller.record_actor(guard)
	controller.record_actor(guard)
	guard.take_damage(1)
	await frames()
	check(Profile.discovered_enemies.is_empty(), "nonlethal damage and repeated observation do not unlock")
	guard.take_damage(999)
	check(host._story.has_pending_battle_page() and host._story._battle_page.is_empty(), "击败唯一巡守时只排队，图鉴须等手记")
	for tick in 5:
		await physics_frame
		check(not controller.unlock_card.visible and controller.unlock_card.current_id.is_empty(), "打开手记前后图鉴卡都不抢先显示")
	check(host._story._battle_page == "battle_1_l1_crossroads" and host._story.reader.is_open(), "死亡信号结束后进入战后阅读")
	check(Profile.discovered_enemies == ["ruin_guard"], "only the defeated species unlocks")
	check(not controller.unlock_card.visible and controller._pending == ["ruin_guard"], "战后手记未读时只保存图鉴，不弹模型卡")
	var saved := ConfigFile.new()
	saved.load(fixture_path)
	check(saved.get_value("profile", "defeated_enemies") == ["ruin_guard"], "first defeat is saved immediately without completing the run")
	await wait_popup("ruin_guard")
	check(controller.unlock_card.portrait.model != null, "side card presents the defeated enemy model")
	check(controller.unlock_card.mouse_filter == Control.MOUSE_FILTER_IGNORE, "side card does not intercept combat input")
	var card_rect: Rect2 = controller.unlock_card.get_global_rect()
	var viewport_size: Vector2 = root.get_visible_rect().size
	check(card_rect.position.x > viewport_size.x * 0.5 and card_rect.get_area() < viewport_size.x * viewport_size.y * 0.18, "notification stays small at the side of the viewport")
	var elapsed: float = host._elapsed_seconds
	await frames(20)
	check(host._elapsed_seconds > elapsed, "run time advances while the card is shown")
	await create_timer(4.2).timeout
	await drain_cards()
	check(not controller.unlock_card.visible and controller.unlock_card.current_id.is_empty(), "side card disappears automatically")
	await frames()
	check(not controller.is_open() and controller._pending.is_empty() and not controller.unlock_card.visible, "duplicate defeat cannot repeat the notification")
	check(host.set_paused(true) and controller.open_library(), "bestiary can be opened from a paused run")
	controller.screen.select_enemy("ruin_guard")
	check(controller.screen.state_label.text.contains("已击败") and controller.screen.detail_weakness.text == Catalog.entry("ruin_guard").tips, "defeated entries expose the complete dossier")
	await dismiss()
	check(paused and host._run_state == host.RunState.PAUSED, "closing manual bestiary preserves prior pause")
	host.set_paused(false)
	await frames(35)
	host._dungeon.watch._take_order()
	await go(Vector3(1,0.05,-47.7))
	check("gatekeeper" not in controller.get_known(), "meeting the boss does not unlock it")
	host._boss.take_damage(999)
	await wait_popup("gatekeeper")
	await dismiss_card()
	check("gatekeeper" in Profile.discovered_enemies, "first-level boss has a separate entry")

func test_second_level() -> void:
	await load_host("res://scenes/dungeon/Level02Run.tscn")
	await go(host._dungeon.get_node("Regions/Hub").global_position + Vector3(0, 0.05, 0))
	check(Catalog.identify(host._dungeon.get_node("Enemies/Hub1")) == "silk_spider", "overridden hub script resolves to a silk spider")
	check("silk_spider" not in controller.get_known(), "spider room activation does not unlock")
	for id in ["Hub1","Hub2"]: host._dungeon.get_node("Enemies/"+id).take_damage(999)
	await wait_popup("silk_spider")
	check("silk_spider" not in controller._pending and Profile.discovered_enemies.count("silk_spider") == 1, "two kills of one species produce one card")
	await drain_cards()
	await frames(35)
	await go(host._dungeon.get_node("Regions/Relay").global_position + Vector3(0, 0.05, 0))
	var mother = host._dungeon.get_node("Enemies/Relay2")
	mother._release()
	await frames()
	check("brood_spider" not in controller.get_known() and "broodling" not in controller.get_known(), "living mother and summoned broodlings remain locked")
	var broodlings := get_nodes_in_group("broodlings")
	check(broodlings.size() >= 2, "mother spawns real broodlings")
	broodlings[0].queue_free()
	await frames()
	check("broodling" not in controller.get_known(), "summon cleanup is not a defeat")
	broodlings[1].take_damage(1)
	await frames()
	check("broodling" in controller.get_known() and not controller.unlock_card.visible, "小蛛图鉴等母蛛战结束再显示")
	mother.take_damage(999)
	host._dungeon.get_node("Enemies/Relay1").take_damage(999)
	await wait_popup("broodling")
	await dismiss_card()
	await wait_popup("brood_spider")
	await dismiss_card()

func test_third_level() -> void:
	await load_host("res://scenes/dungeon/Level03Run.tscn")
	check("sand_king" not in Profile.discovered_enemies, "preloaded third-level boss remains locked")
	await go(Vector3(-25, 0.05, 0))
	var axe: Node3D = host._dungeon.get_node("Enemies/C_Guard1")
	var health_line := "生命    %d" % axe.max_hp
	check("bone_axe" not in controller.get_known(), "active third-level actors stay locked until defeated")
	axe.take_damage(999)
	for actor in host._dungeon.get_node("Enemies").get_children():
		if actor != axe and actor.get_meta("room",&"") == &"C": actor.take_damage(999)
	await wait_popup("bone_axe")
	controller.open_library()
	controller.screen.select_enemy("bone_axe")
	check(controller.screen.detail_attributes.text.split("\n").has(health_line), "discovery displays real enemy health")
	check(not controller.unlock_card.visible, "manual library hides the passive notification")
	await dismiss()
	await dismiss_card()
	await go(Vector3(0, 0.05, 0))
	await go(Vector3(-25, 0.05, 0))
	check(not controller.is_open(), "reentering a known combat room does not repeat discovery")

func test_fourth_level() -> void:
	await load_host("res://scenes/dungeon/Level04Run.tscn")
	check("witch" not in Profile.discovered_enemies, "hidden prepared witch does not leak into the codex")
	await go(host._dungeon.layout.room_center("B") + Vector3(0, 0.05, 2))
	check("dawn_shade" not in controller.get_known(), "meeting the shade does not unlock")
	var decoy: Node = load("res://addons/ziyuan_level04/DawnShade.tscn").instantiate()
	decoy.enemy_id = "dawn_echo"
	host._dungeon.add_child(decoy)
	controller.record_actor(decoy)
	check(Catalog.identify(decoy).is_empty() and "dawn_echo" not in Profile.discovered_enemies, "decoys do not become fake species")
	decoy.queue_free()
	for enemy in host._dungeon.combat.get_encounter_enemies(): enemy.take_damage(999)
	await wait_popup("dawn_shade")
	await drain_cards()
	await frames()
	host._dungeon.combat._cleared["H"] = true
	await go(host._dungeon.layout.room_center("I") + Vector3(0, 0.05, 3))
	check("witch" not in controller.get_known() and "iron_thistle" not in controller.get_known(), "mixed room does not unlock undefeated species")
	var witch = host._dungeon.combat.boss_guard()
	witch.summon_requested.emit("spore_guard", host._dungeon.layout.room_center("I") + Vector3(-3, 0.05, 0))
	await frames()
	check("spore_guard" not in controller.get_known(), "summoning a spore guard does not unlock")
	var guard: Node
	for actor in host._dungeon.find_children("*", "CharacterBody3D", true, false):
		if Catalog.identify(actor) == "spore_guard": guard = actor
	check(is_instance_valid(guard), "actual spore guard exists")
	guard.take_damage(999)
	check(Profile.discovered_enemies.count("spore_guard") == 1 and not controller.unlock_card.visible, "summoned guard entry is deduplicated during combat")
	for enemy in host._dungeon.combat.get_encounter_enemies():
		if enemy != witch and is_instance_valid(enemy) and not enemy.is_dead(): enemy.take_damage(999)
	witch.take_damage(999)
	await wait_popup("spore_guard")
	await dismiss_card()
	await wait_popup("iron_thistle")
	check(controller._pending == ["witch"], "different defeated species queue compact cards")
	await dismiss_card()
	await wait_popup("witch")
	await dismiss_card()

func test_fifth_level() -> void:
	await load_host("res://scenes/dungeon/Level05Run.tscn")
	check("lightless_king" not in controller.get_known(), "prepared palace boss stays locked")
	var layout = preload("res://scenes/dungeon/level05/sunken_city_layout.gd")
	for room: StringName in [&"B", &"C", &"K", &"G"]:
		if room == &"C": host._dungeon.ritual.banquet = true
		var center: Vector2 = Rect2(layout.ROOMS[room]).get_center()
		await go(Vector3(center.x, 0.05, center.y))
		var roster: Array = host._dungeon.combat.get_encounter_enemies()
		check(not roster.is_empty(), "real palace room activates: " + String(room))
		var new_ids: Array[String] = []
		for enemy in roster:
			var id := Catalog.identify(enemy)
			if id not in controller.get_known() and id not in new_ids: new_ids.append(id)
		check(not controller.unlock_card.visible, "palace room activation alone has no card")
		for enemy in roster:
			if room == &"G":
				host._dungeon.lamps.king_left.rekindle()
				host._dungeon.lamps.king_right.rekindle()
				check(not enemy.take_damage(999),"王座战本体免伤")
				enemy.crown_target.take_damage(999)
				check(enemy.boss_phase == 2 and "lightless_king" not in controller.get_known(),"半血碎冠尚不解锁图鉴")
				await go(Vector3(0,0.05,-92.9))
				check(host._items.try_interact_nearest() and host._dungeon.ritual.grace > 0, "修复中央灯后王冠可再次受击")
				enemy.crown_target.take_damage(999)
			else: enemy.take_damage(999)
		await confirm_battle_record()
		for id in new_ids:
			await wait_popup(id)
			await dismiss_card()
		check(not controller.is_open() and not paused, "palace clear does not open a modal")

func test_persistence_and_practice() -> void:
	var discoveries: Array[String] = Profile.discovered_enemies.duplicate()
	check(Profile.forfeit_run("codex-loss-" + str(Time.get_ticks_usec())), "failure compatibility port preserves settled assets")
	Profile._loaded_path = ""
	Profile.ensure_loaded()
	check(Profile.coins == 900 and Profile.inventory[0] == 2 and Profile.discovered_enemies == discoveries, "enemy unlocks survive defeat and a profile reload")
	var bad := "user://codex-missing-" + str(Time.get_ticks_usec()) + "/profile.cfg"
	Profile.override_path = bad
	Profile._loaded_path = bad
	check(Profile.discover_enemy("scorpion") and Profile.bestiary_unsaved, "unwritable storage retains a session discovery")
	Profile.override_path = fixture_path
	Profile._loaded_path = fixture_path
	check(Profile.save() and not Profile.bestiary_unsaved, "retry persists the pending discovery")
	check(not Profile.discover_enemy("scorpion") and not Profile.discover_enemy("invalid"), "duplicate and invalid IDs cannot expand the ledger")
	await load_host("res://scenes/dungeon/Level04Practice.tscn")
	var saved := Profile.discovered_enemies.duplicate()
	var actor = load("res://addons/ziyuan_level04/RavenRoost.tscn").instantiate()
	actor.bind_target(host._player)
	host._dungeon.add_child(actor)
	actor.set_encounter_active(true)
	controller.record_actor(actor)
	await frames()
	check("raven_roost" not in controller.get_known(), "practice encounters also require a defeat")
	actor.global_position = host._player.global_position + Vector3(0,0,-3)
	for stage in [1,2]:
		check(actor.take_damage(999) and actor.flock_stage == stage and not actor.is_dead(), "群鸦换阵不能跳过阶段 %d" % stage)
		check("raven_roost" not in controller.get_known(), "换阵尚未击败群鸦")
		for frame in 900:
			if not actor._stage_locked(): break
			await physics_frame
		check(actor.stage_completed and actor.stage_elapsed >= 6.0,"群鸦完成真实攻击阶段 %d" % stage)
	check(actor.take_damage(999) and actor.is_dead(), "两阶段后可击败整群")
	await wait_popup("raven_roost")
	check("raven_roost" in controller.get_known() and Profile.discovered_enemies == saved, "practice discovery stays outside the formal profile")
	if controller.is_open(): await dismiss()
	actor.queue_free()
	await dismiss_card()
	await test_addon_kills(preload("res://addons/ziyuan_level06/catalog.gd"), saved)
	await test_addon_kills(preload("res://addons/ziyuan_level07/catalog.gd"), saved)

func test_addon_kills(catalog: Script, saved: Array) -> void:
	for species in catalog.IDS:
		var enemy: CharacterBody3D = catalog.create(species, host._player)
		host._dungeon.add_child(enemy)
		enemy.set_encounter_active(true)
		check(species not in controller.get_known(), species + " waits for defeat")
		enemy.take_damage(999)
		await wait_popup(species)
		check(species in controller.get_known() and Profile.discovered_enemies == saved, "practice kill is local " + species)
		await dismiss_card()
		enemy.queue_free()

func test_models() -> void:
	check(Catalog.IDS.size() == 29, "all twenty-nine species have distinct entries")
	for id in Catalog.IDS:
		check(not Catalog.entry(id).lore.is_empty() and not Catalog.entry(id).tips.is_empty(), "complete dossier: " + id)
		controller.open_library()
		var known: Array[String] = Catalog.IDS.duplicate()
		controller.screen.present(known, id, false, {})
		await process_frame
		controller.screen.select_enemy(id)
		await frames(2)
		check(is_instance_valid(controller.screen.model_view.model) and controller.screen.model_view.camera.size > 0, "visual-only preview loads and frames: " + id)
		controller.close()
