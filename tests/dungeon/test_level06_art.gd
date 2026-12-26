extends SceneTree
var failures:=0
var checks:=0
func _initialize() -> void: run.call_deferred()
func check(ok: bool,description: String) -> void:
	checks+=1
	if not ok: failures+=1; printerr("FAIL ",description)
func run() -> void:
	var world:=load("res://scenes/dungeon/level06/Level06World.tscn").instantiate() as Node3D
	root.add_child(world)
	for i in 8: await process_frame
	var art:=world.get_node("FoundryArt")
	check(art.get_meta("visual_only",false),"visual layer built")
	check(art.find_children("*","CollisionObject3D",true,false).is_empty(),"no decorative colliders")
	check(world.zones.size()==10 and world.fixtures.size()==23,"ten work areas and physical interactions")
	for id in ["shutter","carriage","slot","letter","tag0","tag1","tag2"]:
		check(world.fixtures.has(id),"实地交互 · "+id)
	check(world.cycle.art.rivets.size()==16 and world.cycle.art.drops.size()==5 and world.cycle.encounters.size()==2,"rivet wall, rising drops and two workshop encounters")
	var drop:StandardMaterial3D=world.cycle.art.drops[0].material_override
	var heart:StandardMaterial3D=world.cycle.art.pulse.material_override
	check(drop!=null and drop.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED and drop.albedo_color.b>drop.albedo_color.r+.4,"逆流水珠在场景装饰后仍为暗蓝")
	check(heart!=null and heart.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED and heart.albedo_color.r>heart.albedo_color.g+.4,"主井脉冲在场景装饰后仍为暗红")
	check(world.actors.size()==3 and world.boss.max_hp==26,"投料台原始两名守卫，夜炉仍按原阶段血量战斗")
	check(art.furnace_lights.size()==2 and art.sparks.amount==34,"restrained furnace light and ash")
	check(art.wall_lights.size()==16,"warm wall lights illuminate the full route")
	check(world.get_node("WorldEnvironment").environment.fog_density < .003,"clear normal regions without heavy fog")
	check(world.hazard.has_node("LocalizedWoundMist"),"abnormal mist is attached only to the authored wound")
	check(not world.hazard.get_node("LocalizedWoundMist").emitting,"no abnormal mist before wound activation")
	world.vented=true
	art._process(.1)
	check(not world.hazard.get_node("LocalizedWoundMist").emitting and not art.sparks.emitting,"离开炉膛停用粒子")
	world.current="D"
	art._process(.1)
	check(world.hazard.get_node("LocalizedWoundMist").emitting,"wound mist follows existing hazard activation")
	world.vented=false
	if "--capture" in OS.get_cmdline_user_args():
		root.mode=Window.MODE_WINDOWED
		root.content_scale_size=Vector2i.ZERO
		root.size=Vector2i(1280,720)
		var camera: Camera3D=world.get_node("Camera3D")
		camera.set_process(false)
		DirAccess.make_dir_recursive_absolute("res://.godot/level06-art")
		for point: Vector3 in [Vector3(-1,0,0),Vector3(23,0,0),Vector3(47,0,0)]:
			camera.position=point+Vector3(8,16,14)
			camera.look_at(point)
			world.boss.show()
			for i in 8: await process_frame
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_png("res://.godot/level06-art/area-%d.png" % int(point.x))
	world.returning=true
	art._process(2)
	check(not art.sparks.emitting and art.furnace_lights[0].light_energy<.1,"cold furnace after shutdown")
	check(not world.hazard.get_node("LocalizedWoundMist").emitting,"wound mist stops with existing furnace shutdown")
	world.queue_free()
	await process_frame
	root.get_node("MusicManager").stop_music()
	print("LEVEL06_ART: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
