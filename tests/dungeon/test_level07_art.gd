extends SceneTree
## Real level visuals and story-state synchronization; isolated from campaign saves.
var failures:=0
var checks:=0
func _initialize() -> void: run.call_deferred()
func check(ok: bool,description: String) -> void:
	checks+=1
	if not ok: failures+=1; printerr("FAIL ",description)
func run() -> void:
	var world:=load("res://scenes/dungeon/level07/Level07World.tscn").instantiate() as Node3D
	root.add_child(world)
	for i in 10: await process_frame
	var art:=world.get_node("SanctumArt")
	check(art.get_meta("visual_only",false),"sanctuary is built on the real level")
	if not art.get_meta("visual_only",false):
		quit(1)
		return
	check(art.find_children("*","CollisionObject3D",true,false).is_empty(),"decoration does not obstruct original movement")
	check(world.zones.size()==4 and world.fixtures.size()==7,"authored routes and story stations retained")
	check(world.actors.size()==2 and world.boss.max_hp==30,"encounter roster and difficulty retained")
	check(art.lamp_dressings.size()==3 and world.lamps.size()==3,"three shrines use three original lamps")
	check(art.residents.size()==3,"two keepers and Xiaoman have human models")
	check(art.lake.position.y < -1.5 and art.floaters.size()==22,"night lake below island and suspended strata")
	check(world.get_node("WorldEnvironment").environment.fog_density<.003,"low-density depth fog preserves routes")
	check(art.actor_views.size()==2,"canonical Hui and devourer models connected to actual encounters")
	check(not art.accord.visible,"peaceful Hui does not reveal the finale early")
	check(not art.core.get_node("SummitSignal").visible,"summit connection is hidden before the story signal")
	world.lamps[0].show()
	art._process(1.)
	check(art.lamp_lights[0].light_energy>0. and art.lamp_lights[1].light_energy==0.,"only the restored ancient lamp lights its region")
	world.lamps[0].hide()
	art._process(1.)
	check(art.lamp_lights[0].light_energy==0.,"light seizure removes supplemental protection lighting")
	var curtain_detail: int=world.curtain.find_children("*","MeshInstance3D",false,false).size()
	check(curtain_detail>18,"moon curtain detailing remains parented to the moving fixture")
	if "--capture" in OS.get_cmdline_user_args():
		root.mode=Window.MODE_WINDOWED
		root.content_scale_size=Vector2i.ZERO
		root.size=Vector2i(1440,810)
		DirAccess.make_dir_recursive_absolute("res://.godot/level07-art")
		var camera: Camera3D=world.get_node("Camera3D")
		for i in 8: await process_frame
		RenderingServer.force_draw(false)
		check(root.get_texture().get_image().save_png("res://.godot/level07-art/game-entry.png")==OK,"render original gameplay camera")
		camera.set_process(false)
		camera.far=220.
		camera.fov=60.
		await capture(camera,"overview",Vector3(33,36,48),Vector3(0,3,-4))
		await capture(camera,"first-lamp",Vector3(1,12,17),Vector3(-8,1,4))
		await capture(camera,"second-lamp",Vector3(9,13,5),Vector3(0,1,-8))
		world.lamps[2].show()
		art._process(1.)
		await capture(camera,"xiaoman",Vector3(16,10,16),Vector3(7,1,4))
		world.boss.show()
		world.step=world.Step.FIGHT
		art._process(.1)
		await capture(camera,"night-heart",Vector3(9,13,16),Vector3(0,1,0))
	world.step=world.Step.SIGNAL
	art._process(1.)
	check(art.core.get_node("SummitSignal").visible,"three lamp threads connect to the summit at the correct step")
	world.boss.hp=0
	world.boss.hide()
	world._release_room(world.boss)
	art._process(.1)
	check(art.accord.visible and not world.boss.visible,"peaceful presence follows real shell defeat without reviving combat")
	if "--capture" in OS.get_cmdline_user_args():
		for i in 80: await process_frame
		await capture(world.get_node("Camera3D"),"accord",Vector3(9,12,17),Vector3(0,1,-.5))
	world.soothed=true
	art._process(1.)
	check(art.pact_light.light_energy>0.,"warm core responds to the agreed pact")
	check(not world.active and not world.door_open,"visual layer does not start play or award completion")
	world.queue_free()
	await process_frame
	root.get_node("MusicManager").stop_music()
	print("LEVEL07_ART: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
func capture(camera: Camera3D,label: String,at: Vector3,target: Vector3) -> void:
	camera.position=at
	camera.look_at(target)
	for i in 10: await process_frame
	RenderingServer.force_draw(false)
	check(root.get_texture().get_image().save_png("res://.godot/level07-art/"+label+".png")==OK,"render "+label)
