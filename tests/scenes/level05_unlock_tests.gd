extends SceneTree
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
const SELECTOR = preload("res://scenes/ui/level_select.tscn")
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", message)

func run() -> void:
	if "--capture" in OS.get_cmdline_user_args():
		root.mode = Window.MODE_WINDOWED
		root.content_scale_size = Vector2i.ZERO
		root.size = Vector2i(1280,720)
	var path := "user://unlock-five-%d.cfg" % Time.get_ticks_usec()
	var progress := PROGRESS.new(path)
	check(not progress.is_unlocked(&"level5"), "fresh campaign locks fifth level")
	for id in [&"level1", &"level2", &"level3", &"level4"]:
		check(progress.is_unlocked(id), "retain existing test-build access: " + String(id))
	progress.mark_played(4)
	check(not progress.is_unlocked(&"level5"), "entering fourth without completion never unlocks fifth")
	var menu := SELECTOR.instantiate()
	root.add_child(menu)
	var levels: Array[Dictionary] = []
	for i in 5: levels.append({"id":StringName("level%d" % (i+1)), "name":"fixture"})
	menu.configure(levels, progress)
	menu.show_menu()
	var illustration: TextureRect = menu.get_node("%SunkenCityIllustration")
	check(illustration.texture != null and illustration.texture.get_image().detect_alpha() != Image.ALPHA_NONE, "fifth landmark uses a transparent illustration")
	check(illustration.mouse_filter == Control.MOUSE_FILTER_IGNORE, "illustration never intercepts map selection")
	await capture("locked")
	check(menu.get_level_button(&"level5").disabled and menu._revealed[4] == 0, "fifth entrance is locked under clouds")
	progress.complete(4)
	menu.refresh_progress()
	check(progress.is_unlocked(&"level5") and not menu.get_level_button(&"level5").disabled, "fourth completion enables fifth entrance")
	check(progress.get_last_played_level() == &"level4" and not progress.has_played(&"level5"), "unlock alone retains actual recent level")
	await create_timer(2.6).timeout
	check(menu._revealed[4] == 1 and menu._revealed[5] == 0 and menu._revealed[6] == 0, "fifth clouds disperse while sixth and seventh stay hidden")
	check(menu.get_level_button(&"level5").text.contains("沉没王城"), "revealed fifth entrance displays its name")
	check(menu._paper.get_global_rect().encloses(illustration.get_global_rect()), "fifth artwork stays on parchment")
	await capture("unlocked")
	progress.mark_played(5)
	progress.complete(5)
	PROGRESS._sessions.clear()
	var reloaded := PROGRESS.new(path)
	check(reloaded.is_unlocked(&"level5") and reloaded.is_completed(&"level5") and reloaded.get_last_played_level() == &"level5", "fifth completion and continue target survive disk reload")
	var legacy_path := path + "-legacy"
	var config := ConfigFile.new()
	config.set_value("campaign", "completed", ["level4"])
	config.set_value("campaign", "played", ["level4"])
	config.set_value("team", "kept", 123)
	config.save(legacy_path)
	var digest := FileAccess.get_sha256(legacy_path)
	var legacy := PROGRESS.new(legacy_path)
	check(legacy.is_unlocked(&"level5") and FileAccess.get_sha256(legacy_path) == digest, "old fourth-completed save unlocks without rewriting")
	legacy.mark_played(5)
	config.load(legacy_path)
	check(config.get_value("team", "kept") == 123, "fifth entry preserves unrelated save fields")
	check(not reloaded.is_unlocked(&"level6") and not reloaded.is_unlocked(&"level7"), "future levels stay unavailable")
	menu.queue_free()
	await process_frame
	for file in [path, legacy_path]: DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	root.get_node("MusicManager").stop_music()
	print("LEVEL05_UNLOCK: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func capture(label: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args(): return
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/fifth-map-"+label+".png")
