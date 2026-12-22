extends SceneTree
var checks := 0
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",text)
func frames(n := 4) -> void:
	for i in n: await process_frame
func run() -> void:
	var scene := load("res://scenes/dungeon/level05/Level05World.tscn") as PackedScene
	if scene == null:
		quit(1)
		return
	var world := scene.instantiate()
	root.add_child(world)
	await frames()
	var art := world.get_node_or_null("PalaceAtmosphere")
	check(art != null,"atmosphere builds successfully")
	if art == null:
		quit(1)
		return
	check(art.find_children("TiltedPalaceWing*","Node3D",false,false).size() == 4,"four tilted palace wings")
	check(art.find_children("FracturedRoyalStatue*","Node3D",false,false).size() == 5,"five broken royal statues")
	check(art.find_children("*","CollisionObject3D",true,false).is_empty(),"new scenery never changes collision routes")
	check(art.candles.size() == 8,"localized candelabra lighting")
	check(art.wisps.size() == 14,"crown inward ember effect")
	var king: Node = world.get_campaign_boss()
	king.attack_telegraphed.emit("lightless_king","eclipse",1.0)
	check(art._absorbing,"eclipse signal strengthens absorption")
	king.attack_resolved.emit("lightless_king","eclipse")
	check(not art._absorbing,"attack recovery restores candle light")
	if "--capture" in OS.get_cmdline_user_args():
		root.size = Vector2i(1280,720)
		var camera: Camera3D = world.get_node("Camera3D")
		camera.set_process(false)
		camera.set_physics_process(false)
		var points := {"entrance":Vector3(0,0,15),"banquet":Vector3(-19,0,8),"bedroom":Vector3(0,0,-71),"throne":Vector3(0,0,-93)}
		DirAccess.make_dir_recursive_absolute("res://.godot/level05-art")
		for key in points:
			var focus: Vector3 = points[key]
			camera.position = focus + Vector3(9,16,14)
			camera.look_at(focus)
			camera.fov = 64
			world.player.position = focus+Vector3(0,.05,2)
			king.visible = key == "throne"
			await frames(20)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/level05-art/"+key+".png")
	king.died.emit()
	check(not art.crown_fx.visible,"king death removes absorption")
	world.queue_free()
	await frames()
	root.get_node("MusicManager").stop_music()
	print("LEVEL05_ATMOSPHERE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
