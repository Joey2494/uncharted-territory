extends "res://tests/dungeon/test_depths_campaign.gd"
const Codex = preload("res://data/enemy_codex.gd")

func run() -> void:
	var token := str(Time.get_ticks_usec())
	Profile.override_path = "user://depths-codex-" + token + ".cfg"
	Progress.override_path = Profile.override_path + ".progress"
	var old := ConfigFile.new()
	old.set_value("profile", "coins", 123)
	old.set_value("profile", "defeated_enemies", ["furnace", "night_furnace", "hollow", "charred_knight", "unknown"])
	old.save(Profile.override_path)
	Profile.ensure_loaded()
	check(Profile.coins == 123 and Profile.discovered_enemies == ["night_furnace", "hui", "charred_knight"], "migrate prototype aliases without losing canonical records or coins")
	check(Profile.save(), "persist canonical migration")
	Profile._loaded_path = ""
	Profile.ensure_loaded()
	check(Profile.discovered_enemies == ["night_furnace", "hui", "charred_knight"], "canonical records survive reload")
	check(Codex.IDS.size() == 29, "Ziyuan catalog remains twenty-nine species")
	for level in [6,7]:
		Profile.discovered_enemies = []
		var path := "res://scenes/dungeon/Level0%dRun.tscn" % level
		change_scene_to_file(path)
		if not await arrive(path): return
		current_scene._on_run_started()
		bind_run()
		var controller := host.get_node("EnemyCodexController")
		var units:Array=world.actors.filter(func(unit): return not unit.chief)
		units.append(world.boss)
		for actor in units:
			var id: String = Codex.DEPTHS_ALIASES[actor.enemy_id]
			check(Codex.identify(actor) == id, "identify map actor " + id)
			actor.wake()
			if actor.enemy_id=="furnace":
				check(not actor.take_damage(999),"未断管不能直接写入首领击杀")
				world.cycle.cuts=2
				world.cycle.window=10.
			actor.take_damage(999)
			if actor.is_boss():
				actor.shield = false
				actor.take_damage(999)
			check(id in controller.get_known() and actor.enemy_id not in controller.get_known(), "map kill saves canonical ID " + id)
			var stats: Dictionary = controller._snapshots[id]
			check(stats.hp == actor.max_hp and stats.damage == actor.damage_override and stats.speed == actor.move_speed, "real map stats " + id)
			var model := Codex.create_model(id)
			check(model.get_script().resource_path.begins_with("res://addons/ziyuan_level"), "canonical model " + id)
			model.free()
			if not host._story._battle_page.is_empty():
				await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
		controller.screen.present(controller.get_known(), "", false, {})
		controller.screen.select_category("首领 Boss")
		check(controller.screen.cards.has("night_furnace") and controller.screen.cards.has("hui"), "both final bosses in Boss category")
		check(not controller.screen.cards.has("furnace") and not controller.screen.cards.has("hollow"), "no duplicate prototype entries")
		await frames(4)
		controller.screen.hide()
		await frames(2)
	await cleanup()
