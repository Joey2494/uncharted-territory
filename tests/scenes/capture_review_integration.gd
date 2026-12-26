extends SceneTree
const Profile = preload("res://scripts/integration/player_profile.gd")
const Progress = preload("res://scripts/integration/campaign_progress.gd")
var host
func _initialize() -> void: run.call_deferred()
func frames(n := 8) -> void:
	for i in n: await process_frame
func capture(label: String) -> void:
	await frames(12)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/review/pr23-fixes/"+label+".png")
	print("CAPTURE ",label)
func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/review/pr23-fixes"))
	root.size = Vector2i(1280,720)
	Profile.override_path = "res://.godot/pr23-capture.cfg"
	Progress.override_path = "res://.godot/pr23-capture-progress.cfg"
	Profile.ensure_loaded()
	Profile.coins = 400
	Profile.inventory = {0:2,8:1}
	Profile.discovered_enemies.assign(["ruin_guard","silk_spider","witch"])
	Profile.save()
	change_scene_to_file("res://Main.tscn")
	await frames(20)
	host = current_scene
	host.get_node("MenuNavigation").open_bestiary()
	await capture("unified-codex")
	var controller = host.get_node("EnemyCodexController")
	controller.screen.select_enemy("witch")
	await capture("witch-record")
	root.size = Vector2i(720,1080)
	await capture("witch-record-portrait")
	controller.close()
	root.size = Vector2i(1280,720)
	host._on_run_started()
	await frames(10)
	host._player.take_damage(999)
	while host._run_state == host.RunState.DYING: await process_frame
	await capture("unified-revival")
	host._revive.abandon()
	await capture("preserved-assets")
	current_scene.queue_free()
	root.get_node("MusicManager").stop_music()
	await frames()
	print("REVIEW_INTEGRATION_CAPTURE_COMPLETE")
	quit()
