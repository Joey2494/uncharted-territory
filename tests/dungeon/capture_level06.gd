extends SceneTree
## Run with a rendering driver. Saves actual in-engine frames outside imported game assets.
const Catalog = preload("res://addons/ziyuan_level06/catalog.gd")
const Visual = preload("res://addons/ziyuan_level06/visual.gd")
const OUT := "res://.godot/level06-preview/"
var failures := 0

func _initialize() -> void: run.call_deferred()

func capture(label: String) -> Image:
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame.save_png(OUT + label + ".png") != OK: failures += 1
	return frame

func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	root.mode = Window.MODE_WINDOWED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1280, 720)
	var arena := preload("res://addons/ziyuan_level06/arena.gd").new()
	arena.showcase = true
	root.add_child(arena)
	arena.camera.size = 7.8
	arena.camera.position = Vector3(0, 6.3, 12)
	arena.camera.look_at(Vector3(0, 1.04, 0))
	for i in 4:
		var model := Visual.new()
		model.enemy_id = Catalog.IDS[i]
		arena.add_child(model)
		model.position = Vector3([-4.65, -2.0, 0.72, 4.0][i], 0.06, 0)
		model.rotation.y = PI + 0.28
		var label := Label3D.new()
		label.font = preload("res://scenes/ui/dungeon_font.tres")
		label.text = Catalog.ENEMIES[model.enemy_id].name
		label.font_size = 28
		label.pixel_size = 0.011
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		arena.add_child(label)
		label.position = model.position + Vector3(0, 0.18, 4.2)
		if i == 3: model.crack(true)
	await capture("roster")
	arena.queue_free()
	change_scene_to_file("res://addons/ziyuan_level06/CombatLab.tscn")
	await scene_changed
	var lab := current_scene
	for i in 4:
		lab.load_trial(i)
		if i == 0: await capture("ready")
		lab._advance()
		lab.player.set_physics_process(false)
		var actor: Node = lab.actor
		actor.set_physics_process(false)
		actor._cooldown = 0
		actor.perform_attack(["lunge", "roll", "press", "breath"][i])
		actor._physics_process(actor._remaining * 0.9)
		var wind := await capture("wind-" + actor.enemy_id)
		var meter: Rect2 = lab._enemy_hp.get_global_rect()
		var red := wind.get_pixelv(Vector2i(meter.get_center()))
		if red.r < 0.7 or red.g > 0.5:
			printerr("FAIL missing enemy HP fill ", actor.enemy_id)
			failures += 1
		actor._physics_process(actor._remaining)
		actor._physics_process([0.16, 0.56, 0.15, 0.25][i])
		for shot in get_nodes_in_group("l6_projectiles"):
			shot.set_physics_process(false)
			shot._physics_process(0.44)
		var hit := await capture("hit-" + actor.enemy_id)
		var diff := 0
		for x in range(0, hit.get_width(), 3):
			for y in range(140, hit.get_height() - 120, 3):
				if hit.get_pixel(x, y) != wind.get_pixel(x, y): diff += 1
		if diff < 12: failures += 1
		print(actor.enemy_id, " changed samples = ", diff)
	lab.actor.take_damage(64)
	lab.actor._physics_process(0.4)
	await create_timer(0.25).timeout
	await capture("eye")
	lab.actor.take_damage(999)
	await create_timer(0.68).timeout
	await capture("stopped")
	lab._library()
	await capture("record")
	print("LEVEL06_CAPTURE failures=", failures)
	quit(1 if failures else 0)
