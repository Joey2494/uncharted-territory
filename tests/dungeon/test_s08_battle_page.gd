extends SceneTree
class Enemy extends Node3D:
	signal died
	var hp := 6
	func is_dead() -> bool: return hp <= 0
	func take_damage(amount: int) -> bool:
		if is_dead() or not can_process(): return false
		hp = maxi(0,hp-amount)
		if is_dead(): died.emit()
		return true
const Profile = preload("res://scripts/integration/player_profile.gd")
var failures := 0
var checks := 0
var releases := 0
func _initialize(): run.call_deferred()
func frames(n := 6):
	for i in n: await physics_frame
	await process_frame
func check(value: bool, label: String):
	checks += 1
	if not value:
		failures += 1
		print("FAIL ", label)
func run():
	# The PCK is read-only. Keep this run separate from existing player saves.
	var save_prefix := "user://s08-%d-%d-" % [OS.get_process_id(),Time.get_ticks_usec()]
	Profile.override_path = save_prefix + "profile.cfg"
	preload("res://scripts/integration/campaign_progress.gd").override_path = save_prefix + "campaign.cfg"
	change_scene_to_file("res://Main.tscn")
	while current_scene == null: await process_frame
	await frames(12)
	var host = current_scene
	host._on_run_started()
	await frames(6)
	host.get_node("RunBindings").tutorial.skip()
	var world = host._dungeon
	if world.get("watch") != null: world.watch.patrol = true
	host._player._invulnerability_remaining = 10000.0
	var story = host._story
	var encounter = world._encounters[0]
	# Isolate a four-enemy roster without changing shipped map layouts.
	var controller = preload("res://scenes/dungeon/components/room_progress_controller.gd").new()
	world.add_child(controller)
	controller.define_room(&"l1_crossroads", [], &"enemies",4)
	var fixture = preload("res://scenes/dungeon/components/combat_room_encounter.gd").new()
	world.add_child(fixture)
	var roster: Array = []
	for i in 4:
		var enemy := Enemy.new()
		world.add_child(enemy)
		roster.append(enemy)
	fixture.configure(host._player,world.get_node("Regions/Crossroads"),controller,&"l1_crossroads",roster,encounter._gates)
	world._encounters[0] = fixture
	encounter._stopped = true
	encounter = fixture
	encounter.after_battle = func(room: String, unlock: Callable):
		story.after_battle(room, func():
			releases += 1
			unlock.call())

	var id := "battle_1_l1_crossroads"
	check(not story.records.has(id) and not story.reader.is_open(), "no battle page before combat")
	host._player.global_position = Vector3(0,0.05,-23)
	check(encounter.try_activate(), "activate actual four-enemy room")
	await frames(90)
	var gate = encounter._gates[0]
	var enemies: Array = encounter.get_encounter_enemies()
	check(enemies.size() == 4 and gate._combat_locked, "four live enemies keep gate locked")
	var release := func(): check(false, "a forged completion never owns gate release")
	# Regression reproducer: a premature clear notification must not publish.
	story.after_battle("wrong_room",release)
	story.after_battle("l1_crossroads",release)
	check(not story.has_pending_battle_page(),"unverified callbacks cannot occupy the queue")
	encounter._on_room_completed(&"l1_crossroads")
	encounter._controller._on_enemy_died(encounter._room_id,enemies[0].get_instance_id())
	await frames()
	check(not encounter._completed and not story.records.has(id), "forged clear and living-enemy death signal cannot spawn page")
	check(gate._combat_locked and releases == 0, "premature callback cannot open gate")
	for i in range(enemies.size()-1):
		check(enemies[i].take_damage(999), "actual enemy damage accepted "+str(i))
		await frames(2)
		check(not story.records.has(id) and not story.reader.is_open(), "partial defeat cannot publish page "+str(i))
	check(encounter.get_encounter_enemies().size() == 1, "last living enemy still blocks journal")
	check(enemies[-1].take_damage(999), "last enemy damage accepted")
	check(story.has_pending_battle_page() and not story.records.has(id), "last death finishes event dispatch before publication")
	await frames(5)
	check(story.records.has(id) and story.reader.is_open(), "all enemies defeated generates an interactive page")
	check(gate._combat_locked and releases == 0, "gate remains locked until journal confirmation")
	await create_timer(0.6).timeout
	await preload("res://tests/dungeon/battle_reader_check.gd").finish_pages(self,story.reader)
	await frames(3)
	check(not story.reader.is_open() and story.evidence.get(id,{}).get("read",false), "page can be read and confirmed normally")
	check(not gate._combat_locked and releases == 1, "page completion releases gate once")
	story.after_battle("l1_crossroads",release)
	await frames()
	check(not story.reader.is_open() and releases == 1, "duplicate completion does not recreate paper or release twice")
	# A fresh run rebuilds encounter and journal state.
	paused = false
	current_scene = null
	host.free()
	change_scene_to_file("res://Main.tscn")
	while current_scene == null: await process_frame
	await frames(12)
	host = current_scene
	host._on_run_started()
	await frames()
	check(not host._story.records.has(id) and not host._story.reader.is_open(), "restart has no premature page")
	check(host._dungeon._encounters[0].get_encounter_enemies().size() > 0, "restart restores the authored room roster")
	current_scene = null
	host.free()
	await frames()
	print("S08: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
