extends "res://tests/scenes/revive_gameplay_tests.gd"
## Protect previously saved assets across every campaign and all failure exits.
func _initialize() -> void:
	PROFILE.override_path = "res://.godot/failure-preservation-profile.cfg"
	PROGRESS.override_path = "res://.godot/failure-preservation-progress.cfg"
	PROFILE.ensure_loaded()
	run.call_deferred()

func run() -> void:
	for level in range(1,5):
		var scene := "res://Main.tscn" if level == 1 else "res://scenes/dungeon/Level%02dRun.tscn" % level
		for cards in [0,1]:
			PROFILE.coins = 400
			PROFILE.inventory = {CATALOG.HEALTH_POTION:2,CATALOG.REVIVE_CARD:cards}
			PROFILE.unlocked.assign(["knight"])
			PROFILE.set_selected_character("knight")
			PROFILE.save()
			var before := FileAccess.get_sha256(PROFILE.override_path)
			await start(scene)
			host._on_run_started()
			await physics(8)
			check(host._items.add_gold(50,"current-loot") and host._items.add_item(CATALOG.HEALTH_POTION),"Pending gains are collectible")
			await kill()
			check(host._run_state == host.RunState.REVIVE and host._items.gold == 450,"Death waits for the one shared choice")
			check(not host.request_scene_change(scene) and not host.restart_run(),"Pending choice cannot be bypassed")
			host._revive.abandon()
			check(host._run_state == host.RunState.DEAD and not host._player.revival_pending,"Decline finalizes the failed encounter")
			check(host._items.gold == 400 and host._items.potion_count == 2 and host._items.get_revive_card_count() == cards,"No-card and declined-card failure restore saved wallet and bag")
			check(before == FileAccess.get_sha256(PROFILE.override_path),"Failure never rewrites saved assets")
			PROFILE._loaded_path = ""
			PROFILE.ensure_loaded()
			check(PROFILE.coins == 400 and PROFILE.inventory[CATALOG.HEALTH_POTION] == 2,"Disk reload preserves 400 coins and two potions")
			var old := host
			check(host.restart_run(),"Final failure permits the real restart flow")
			var deadline := Time.get_ticks_msec()+15000
			while Time.get_ticks_msec() < deadline and (current_scene == old or current_scene == null or not current_scene.is_node_ready()):
				await process_frame
			await frames()
			host = current_scene
			check(host != old and host._items.gold == 400 and host._items.potion_count == 2,"Restart reloads saved assets without the failed loot")
		check(PROFILE.forfeit_run("compatibility") and PROFILE.coins == 400,"Legacy failure port cannot erase prior assets")
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames()
	print("FAILURE_ASSET_PRESERVATION_RESULT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
