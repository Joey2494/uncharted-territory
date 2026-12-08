extends SceneTree
const Profile = preload("res://scripts/integration/player_profile.gd")
const Progress = preload("res://scripts/integration/campaign_progress.gd")
var host: Node
func _initialize() -> void: run.call_deferred()
func frames(n := 10) -> void:
	for i in n: await physics_frame
func capture(label: String, dimensions: Vector2i) -> void:
	DisplayServer.window_set_size(dimensions)
	await frames(15)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/codex-defeat-" + label + ".png")
	print("CAPTURE codex-defeat-", label)
func run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	Profile.override_path = "user://codex-defeat-capture-" + str(Time.get_ticks_usec()) + ".cfg"
	Progress.override_path = Profile.override_path + ".progress"
	Profile.ensure_loaded()
	Profile.save()
	change_scene_to_file("res://Main.tscn")
	await frames(25)
	host = current_scene
	host._on_run_started()
	host.get_node("RunBindings").tutorial.skip()
	host._player._invulnerability_remaining = 1000
	host._player.global_position = host._dungeon.get_node("Regions/Crossroads").global_position + Vector3(0, 0.05, 0)
	await frames()
	await capture("before", Vector2i(1280, 720))
	host._dungeon.get_node("MeleeEnemy").take_damage(999)
	await frames(3)
	var codex := host.get_node("EnemyCodexController")
	codex.unlock_card.remaining = 60
	await capture("1280x720", Vector2i(1280, 720))
	await capture("720x720", Vector2i(720, 720))
	await capture("320x640", Vector2i(320, 640))
	DisplayServer.window_set_size(Vector2i(1280, 720))
	codex.open_library()
	codex.screen.select_enemy("ruin_guard")
	await capture("unlocked", Vector2i(1280, 720))
	codex.screen.select_enemy("witch")
	var locked_hidden: bool = codex.screen.model_view.model == null and codex.screen.detail_name.text == "尚未辨明"
	print("LOCKED_MODEL_HIDDEN ", locked_hidden)
	await capture("locked", Vector2i(1280, 720))
	codex.close()
	host.queue_free()
	root.get_node("MusicManager").stop_music()
	await frames()
	quit(0 if locked_hidden else 1)
