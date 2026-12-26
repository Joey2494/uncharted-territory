extends SceneTree
const Profile = preload("res://scripts/integration/player_profile.gd")
var failures := 0
var checks := 0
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
	var save_prefix := "user://contextual-tutorial-%d-%d-" % [OS.get_process_id(),Time.get_ticks_usec()]
	Profile.override_path = save_prefix + "profile.cfg"
	preload("res://scripts/integration/campaign_progress.gd").override_path = save_prefix + "campaign.cfg"
	Profile.ensure_loaded()
	Profile.save_tutorial([], false)
	change_scene_to_file("res://Main.tscn")
	await frames(12)
	var host = current_scene
	var tutorial = host.get_node("RunBindings/TutorialController")
	check(not tutorial.active, "menu does not start tutorial")
	host._on_run_started()
	await frames(12)
	check(tutorial.active and not tutorial.finished, "new player starts guidance")
	tutorial._idle = 3.1
	check(tutorial._candidate() == "move", "first guidance follows the lamp road")
	var hp: int = host._player.hp
	tutorial._prepare_heal()
	check(host._player.hp == hp, "teaching never damages the player")
	check(host._player.try_dodge(), "actual dodge accepted before movement lesson")
	check("dodge" in tutorial.completed, "successful early action is retained out of order")
	var count: int = tutorial.completed.size()
	tutorial.observe("dodge")
	check(tutorial.completed.size() == count, "duplicate actions are idempotent")
	tutorial.set_physics_process(false)
	Input.action_press("move_forward")
	await frames(18)
	Input.action_release("move_forward")
	# Controller is intentionally stepped explicitly for timing checks.
	tutorial._physics_process(0.02)
	tutorial.observe("move")
	await frames(55)
	check(host._player.get_node("MeleeAttack").try_attack(), "current J attack accepted")
	check("attack" in tutorial.completed, "real attack event records teaching")
	await frames(55)
	var loadout = host._player.get_node("WeaponLoadout")
	check(loadout.try_switch(), "current I switches weapon")
	await frames(20)
	host._player.energy = host._player.max_energy
	check(loadout.try_attack(), "current secondary weapon fires through J")
	check("spell" in tutorial.completed, "secondary fire completes weapon lesson")
	await frames(40)
	tutorial._lesson = "explore"
	tutorial._idle = 12.1
	tutorial._read_time = 0.0
	tutorial._show()
	check(host._hud._tutorial_message == "explore", "exploration points to map and journal")
	var timer: float = tutorial._read_time
	host.set_paused(true)
	await frames(12)
	check(tutorial._read_time == timer, "pause does not consume reading time")
	host.set_paused(false)
	host._player.energy = host._player.max_energy
	check(not host._player.get_node("CharacterAbility").try_activate(), "full-energy knight cannot use supply")
	check("skill" not in tutorial.completed, "rejected skill cannot teach skill")
	host._player.energy = 0
	check(host._player.get_node("CharacterAbility").try_activate(), "real current L ability accepted")
	check("skill" in tutorial.completed, "successful L ability records skill")
	tutorial._restore_skill("iron")
	check("skill" not in tutorial.completed, "other characters still need their own skill lesson")
	tutorial._restore_skill("knight")
	check("skill" in tutorial.completed, "returning to the knight restores skill mastery")
	# Successful actions dismiss the tiny cue immediately.
	host._hud.show_item_message("")
	host._hud._feedback_active.clear()
	tutorial._lesson = "move"
	tutorial._show()
	tutorial._physics_process(0.1)
	check(tutorial._lesson != "move", "successful action dismisses completed cue immediately")
	check(tutorial.GAP >= 8.0 and tutorial.STALL >= 12.0, "quiet interval and hesitation thresholds")
	var panel = host._hud.get_node("%TutorialPrompt")
	panel.set_lesson("puzzle")
	check(panel.get_child_count() == 1 and panel.get_child(0).get_child_count() == 3 and panel.find_children("*","Button",true,false).is_empty(), "no paragraph, header, or skip overlay")
	check(panel._title.text.length() <= 12, "fallback is a short single-line cue")
	tutorial._clear()

	check(not tutorial._relevant("heal"), "full health does not ask for potion")
	tutorial._on_pickup(host._dungeon.get_node("EntrancePotion"))
	check("interact" in tutorial.completed, "successful world interaction records interaction")
	host._story.open_journal()
	await frames()
	check("journal" in tutorial.completed and "explore" not in tutorial.completed, "journal is recorded independently of map")
	if host._story.reader.is_open(): host._story.reader.close()
	if paused: host.set_paused(false)
	var map = host._hud.get_node("LevelObjective").quest_map
	check(map.open_map(), "actual map opens")
	check("map" in tutorial.completed and "explore" in tutorial.completed, "both exploration controls learned")
	map.close_map()
	tutorial._on_room_completed(&"l1_crossroads")
	check("combat" in tutorial.completed, "enemy room completion records battle lesson")
	tutorial._lesson = ""
	tutorial._clear()
	host._player.hp = host._player.max_hp - 1
	host._items.add_item(host._items.HEALTH_POTION, 1)
	check(tutorial._relevant("heal"), "healing instruction requires actual injury and owned potion")
	check(host._items.try_use_potion(), "real healing succeeds")
	check("heal" in tutorial.completed, "real potion success records healing")
	var saved := Profile.tutorial_lessons.duplicate()
	Profile._loaded_path = ""
	Profile.ensure_loaded()
	check(Profile.tutorial_lessons == saved, "progress reloads from disk")
	var previous_path := Profile.override_path
	Profile.override_path = save_prefix + "fresh.cfg"
	Profile._loaded_path = ""
	for suffix in ["", ".bak"]:
		if FileAccess.file_exists(Profile.override_path+suffix): DirAccess.remove_absolute(Profile.override_path+suffix)
	Profile.ensure_loaded()
	check(Profile.tutorial_lessons.is_empty() and not Profile.tutorial_skipped, "fresh profile has no completion state")
	Profile.override_path = previous_path
	Profile._loaded_path = ""
	Profile.ensure_loaded()
	tutorial.skip()
	check(tutorial.finished and not tutorial.active and host._hud._tutorial_message == "", "skip clears the active hint")
	Profile._loaded_path = ""
	Profile.ensure_loaded()
	check(Profile.tutorial_skipped, "skip preference persists across reload")
	var resumed = preload("res://scenes/tutorial/tutorial_controller.gd").new()
	resumed.name = "TutorialResumeTest"
	host.get_node("RunBindings").add_child(resumed)
	resumed.set_physics_process(false)
	check(resumed.finished and not resumed.active, "reentering first level respects saved skip")
	resumed.free()
	check(Profile.save_tutorial([], false), "replay resets only tutorial ledger")
	tutorial.restart()
	check(not tutorial.finished and tutorial.completed.is_empty(), "replay allows another guided run")

	check(host._hud.get_node("SceneGuidance").mouse_filter == Control.MOUSE_FILTER_IGNORE, "visual guidance does not capture gameplay input")
	for step in tutorial.CORE: tutorial.completed.append(step)
	check(tutorial._all_done(), "optional potion, rune and puzzle do not block core completion")
	tutorial.completed.clear()
	tutorial._idle = 0.0
	check(tutorial._candidate().is_empty(), "no immediate reminder after a fresh start")
	tutorial._idle = 3.1
	check(tutorial._candidate() == "move", "short stationary delay enables movement cue")
	tutorial._shown.move = true
	tutorial._repeat.move = 1
	check(tutorial._candidate().is_empty(), "shown movement cue does not immediately repeat")
	tutorial._idle = 20.1
	check(tutorial._candidate() == "move", "one safe fallback after prolonged hesitation")
	tutorial._repeat.move = 2
	check(tutorial._candidate() != "move", "bounded repeats prevent endless animation")
	var hints = host._hud.get_node("CastleHints")
	hints._process(1.0)
	check(not hints.card.visible and not hints.guide.visible, "old first-level hint cards remain suppressed")
	var copy = preload("res://scenes/tutorial/control_reference.gd")
	for step in ["move","interact","attack","spell","dodge","heal","rune","skill","explore","puzzle","combat"]:
		check(copy.LESSONS.has(step), "authored current lesson: "+step)
	current_scene = null
	host.free()
	await frames()
	print("CONTEXTUAL TUTORIAL: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
