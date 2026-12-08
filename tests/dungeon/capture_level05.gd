extends SceneTree
var failures := 0

func _initialize() -> void: run.call_deferred()

func frames(n := 12) -> void:
	for i in n: await process_frame

func capture(name: String) -> void:
	await frames()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var colors: Dictionary = {}
	for x in range(0, image.get_width(), 16):
		for y in range(0, image.get_height(), 16):
			colors[image.get_pixel(x, y).to_html(false)] = true
	if colors.size() < 60:
		failures += 1
		printerr("FAIL blank or unlit render ", name)
	var path := "res://docs/level05-enemy-evidence/" + name + ".png"
	image.save_png(path)
	print("CAPTURE ", path, " colors=", colors.size())

func capture_motion(lab: Node) -> void:
	for i in 4:
		lab.load_trial(i)
		lab._begin()
		lab.player.set_physics_process(false)
		lab.player._invulnerability_remaining = 100
		for actor in lab.encounter.actors: actor.set_physics_process(false)
		var actor: Node3D = lab.encounter.actors[0]
		actor._cooldown = 0
		var move: String = ["snuff", "sabre", "pounce", "eclipse"][i]
		actor.perform_attack(move)
		actor._physics_process(actor._remaining * 0.7)
		await capture("windup-" + actor.enemy_id)
		var before := root.get_texture().get_image()
		actor._physics_process(actor._remaining)
		actor._physics_process(0.13)
		await capture("active-" + actor.enemy_id)
		var after := root.get_texture().get_image()
		var changed := 0
		for x in range(0, before.get_width(), 2):
			for y in range(120, before.get_height() - 150, 2):
				var difference := before.get_pixel(x, y) - after.get_pixel(x, y)
				if absf(difference.r) + absf(difference.g) + absf(difference.b) > 0.1: changed += 1
		if changed < 8:
			failures += 1
			printerr("FAIL nonmoving attack ", actor.enemy_id)
		print("MOTION ", actor.enemy_id, " changed_pixels=", changed)

func run() -> void:
	DirAccess.make_dir_recursive_absolute("res://docs/level05-enemy-evidence")
	root.mode = Window.MODE_WINDOWED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://addons/ziyuan_level05/CombatLab.tscn")
	await frames(24)
	var lab := current_scene
	if "--l5-motion" in OS.get_cmdline_user_args():
		await capture_motion(lab)
	elif "--l5-gallery" in OS.get_cmdline_user_args():
		await capture("roster-1280x720")
		root.size = Vector2i(720, 720)
		await capture("roster-720x720")
		for node in lab.arena.get_children():
			if node is StaticBody3D and node.position.y > 0.2: node.hide()
			elif node is MeshInstance3D and node.position.y > 0.2: node.hide()
			elif node is Label3D: node.hide()
		for i in 4:
			for j in 4: lab.arena.get_node("Gallery_" + lab.Catalog.IDS[j]).visible = i == j
			var model: Node3D = lab.arena.get_node("Gallery_" + lab.Catalog.IDS[i])
			lab.camera.size = 4.7
			lab.camera.position = model.position + Vector3(3.2, 2.8, 6)
			lab.camera.look_at(model.position + Vector3.UP * 1.4)
			await capture("model-" + lab.Catalog.IDS[i])
	else:
		for i in 4:
			lab.load_trial(i)
			lab._begin()
			lab.player._invulnerability_remaining = 100
			await capture("combat-%d" % (i + 1))
		root.size = Vector2i(480, 800)
		lab.load_trial(3)
		lab._begin()
		await capture("combat-480x800")
		root.size = Vector2i(320, 640)
		await capture("combat-320x640")
	print("LEVEL05_CAPTURE_RESULT failures=", failures)
	quit(1 if failures else 0)
