extends SceneTree
const Visual = preload("res://addons/ziyuan_level07/visual.gd")
const Catalog = preload("res://addons/ziyuan_level07/catalog.gd")
const Art = preload("res://addons/ziyuan_level07/art.gd")
const OUT := "res://.godot/level07-preview/"
var failures := 0

func _initialize() -> void: run.call_deferred()

func capture(label: String) -> Image:
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame.save_png(OUT + label + ".png") != OK: failures += 1
	return frame

func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	root.mode = Window.MODE_WINDOWED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1440, 810)
	var stage := Node3D.new()
	root.add_child(stage)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("0a1329")
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 9.15
	camera.position = Vector3(0, 5.2, 12)
	camera.look_at(Vector3(0, 1.82, 0))
	var star := Art.glow("355080")
	for i in 150:
		var pos := Vector3(sin(i*21.9)*8.6, 3.8+cos(i*3.84)*4.7, -2.7)
		Art.drop(stage,pos,Vector3.ONE*(0.012+0.018*(i%3)),star)
	for i in 4:
		var model := Visual.new()
		model.enemy_id = Catalog.IDS[i]
		stage.add_child(model)
		model.position = Vector3([-6.45, -3.37, 0.37, 4.94][i], 0.06, 0)
		model.rotation.y = PI + 0.18
		model.pose(0,0,0,0.42)
		var label := Label3D.new()
		label.font = preload("res://scenes/ui/dungeon_font.tres")
		label.text = Catalog.ENEMIES[model.enemy_id].name
		label.font_size = 31
		label.pixel_size = 0.012
		label.modulate = Color("bddefd")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		stage.add_child(label)
		label.position = model.position + Vector3(0, -0.94, 0.28)
	await capture("roster")
	stage.queue_free()
	change_scene_to_file("res://addons/ziyuan_level07/CombatLab.tscn")
	await scene_changed
	var lab := current_scene
	for i in 4:
		lab.load_trial(i)
		if i == 0: await capture("ready")
		lab._advance()
		lab.player.set_physics_process(false)
		var actor: Node = lab.actor
		actor.set_physics_process(false)
		if i == 1: actor.position = Vector3(-4.08,0.05,0.22)
		if i == 0: actor.position = lab.player.position + Vector3(1.19,0,-0.82)
		actor._cooldown = 0.0
		actor._physics_process(0.01)
		actor._physics_process(actor._remaining*0.8)
		var wind := await capture("wind-" + actor.enemy_id)
		var bar: Control = actor.get_node("HealthLabel")._bar
		for meter: Control in [bar,lab._enemy_hp]:
			var rect := meter.get_global_rect()
			var pixel := wind.get_pixelv(Vector2i(rect.get_center().x, rect.end.y - 5))
			if pixel.r < 0.68 or pixel.g > 0.5 or not meter.is_visible_in_tree():
				printerr("Missing visible HP ",actor.enemy_id)
				failures += 1
		actor._physics_process(actor._remaining)
		actor._physics_process(0.12)
		for group in ["l7_stars","l7_echoes"]:
			for shot in get_nodes_in_group(group):
				shot.set_physics_process(false)
				for j in (41 if group == "l7_echoes" else 22): shot._physics_process(1.0/60)
		await capture(actor.enemy_id)
	lab.actor.take_damage(76)
	lab.actor._physics_process(0.01)
	await create_timer(0.32).timeout
	await capture("seized")
	lab.encounter.field.veil.take_damage(4)
	lab.encounter.field.relight()
	await capture("relit")
	lab.actor.take_damage(999)
	await create_timer(1.35).timeout
	await capture("truce")
	lab._library()
	await capture("record")
	print("LEVEL07_CAPTURE failures=",failures)
	quit(1 if failures else 0)
