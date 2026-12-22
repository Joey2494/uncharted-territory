extends SceneTree
var checks:=0
var failures:=0
class Story extends Node:
	var cinematic:=false
	var calls:=0
	var release: Callable
	func set_cinematic(value: bool) -> void: cinematic=value
	func after_battle(_room: String,callback: Callable) -> void:
		calls+=1
		release=callback
func _initialize() -> void: run.call_deferred()
func check(value: bool,label: String) -> void:
	checks+=1
	if not value: failures+=1; printerr("FAIL ",label)
func frames(count: int) -> void:
	for i in count: await process_frame
func shot(world: Node,label: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args(): return
	await frames(5)
	RenderingServer.force_draw(false)
	check(root.get_texture().get_image().save_png("res://.godot/level07-victory/"+label+".png")==OK,"render "+label)
func bone_world(reel: Node,bone_name: String) -> Transform3D:
	return reel._skeleton.global_transform*reel._skeleton.get_bone_global_pose(reel._skeleton.find_bone(bone_name))
func run() -> void:
	root.size=Vector2i(1280,720)
	root.content_scale_size=Vector2i.ZERO
	if "--capture" in OS.get_cmdline_user_args(): DirAccess.make_dir_recursive_absolute("res://.godot/level07-victory")
	var world:=load("res://scenes/dungeon/level07/Level07World.tscn").instantiate() as Node3D
	root.add_child(world)
	await frames(12)
	var story:=Story.new()
	world.add_child(story)
	world.story=story
	world.active=true
	world.player.position=Vector3(5,.05,5)
	world.boss.wake()
	check(world.boss.take_damage(999) and world.boss.phase==2,"first lethal-sized hit still enters real half phase")
	var reel:=world.get_node("VictoryReel")
	check(not reel.played,"not played on phase change")
	world.boss.shield=false
	world.step=world.Step.LAST
	world.collector.hide()
	world.shut=true
	world.curtain.position=world.pos(world.SHIELD)
	world.curtain.rotation.y=.86
	world.boss.hp=1
	var position: Vector3=world.player.position
	var mode: int=world.player.process_mode
	var camera: Camera3D=world.get_node("Camera3D")
	var art:=world.get_node("SanctumArt")
	var defeated_at: Vector3=art.actor_views[world.boss].global_position
	var npc_at: Transform3D=art.residents[2].global_transform
	var callback_mode: int=world.player.get_node("Visuals/Model/AnimationPlayer").callback_mode_process
	check(world.boss.take_damage(1),"real finishing blow")
	check(reel.playing and reel.played,"cinematic starts on actual victory")
	check(story.cinematic and story.calls==0,"dialogue waits for cinematic")
	check(world.player.process_mode==Node.PROCESS_MODE_DISABLED,"player inputs and weapon subtree locked")
	check(world.boss.is_dead() and not world.boss.is_encounter_active(),"Hui cannot attack")
	check(not world.can_use("heart"),"no premature pact or interaction")
	check(not world.door_open and not world.finished,"cinematic does not write completion")
	check(art.accord.visible and art.accord.global_position.is_equal_approx(defeated_at),"Hui continues actual battle position, not a new central spawn")
	var mask_height: float=art.accord.get_node("Body/Crown").global_position.y
	var real_weapon: Node3D=world.player.get_node("WeaponLoadout")._model
	var original_weapon_parent: Node=real_weapon.get_parent()
	var original_slot: int=world.player.get_node("WeaponLoadout").active
	var pause_at: float=reel.elapsed
	paused=true
	await frames(5)
	check(is_equal_approx(reel.elapsed,pause_at),"pausing freezes acting, subtitles and cinematic camera together")
	paused=false
	reel.set_process(false)
	Input.action_press("move_forward")
	for i in 12: await physics_frame
	Input.action_release("move_forward")
	check(world.player.position.is_equal_approx(position),"held movement does not displace player")
	reel._advance(2.4)
	check(art.accord.get_node("Body/Crown").global_position.y<mask_height-.35 and art.accord.get_node("Body").rotation.x<-.45,"wounded Hui folds down toward the floor while remaining present")
	check(art.accord.get_node("Body/MantleL").rotation.z>.30,"fallen Hui still shields himself")
	var initial_chest_scale: Vector3=reel._skeleton.get_bone_pose_scale(reel._skeleton.find_bone("chest"))
	var planted_foot: Vector3=reel._skeleton.get_bone_global_pose(reel._skeleton.find_bone("foot.l")).origin
	await shot(world,"behind-player")
	reel._advance(3.)
	var skeleton: Skeleton3D=reel._skeleton
	var left_hand: Vector3=skeleton.get_bone_global_pose(skeleton.find_bone("hand.l")).origin
	var left_elbow: Vector3=skeleton.get_bone_global_pose(skeleton.find_bone("lowerarm.l")).origin
	var right_hand: Vector3=skeleton.get_bone_global_pose(skeleton.find_bone("hand.r")).origin
	var open_distance:=left_hand.distance_to(skeleton.get_bone_global_pose(skeleton.find_bone("chest")).origin)
	var listen_before: Transform3D=bone_world(reel,"head")
	var toward_xiao: Vector3=(reel._xiaoman.global_position+Vector3.UP*1.65-listen_before.origin).normalized()
	var listen_before_dot:=listen_before.basis.z.normalized().dot(toward_xiao)
	check(not initial_chest_scale.is_equal_approx(skeleton.get_bone_pose_scale(skeleton.find_bone("chest"))),"breathing expands the real chest gently")
	check(skeleton.get_bone_global_pose(skeleton.find_bone("foot.l")).origin.distance_to(planted_foot)<.035,"breathing and shoulder shift preserve the stance through the body's slow pivot")
	check(left_hand.z>.20 and left_hand.y>left_elbow.y,"empty left hand is raised toward Hui")
	check(right_hand.y<.7,"weapon hand lowered below chest")
	check(reel._weapon_stowed and real_weapon.get_parent()==reel._holster and reel._holster.bone_name=="hips" and real_weapon.visible,"actual weapon is put away at the hips before the empty-hand offer")
	check(world.player.get_node("WeaponLoadout")._model==real_weapon and world.player.get_node("WeaponLoadout").active==original_slot,"holstering does not duplicate weapons or switch inventory")
	check(reel._caption.begins_with("拾火者"),"player answers Hui in the actual interaction shot")
	check(not art.accord.get_node("Body/ShellL").visible,"broken shell yields without killing Hui")
	var facing: Vector3=-world.player.get_node("Visuals").global_basis.z
	check(facing.dot((art.accord.global_position-world.player.global_position).normalized())>.9,"player faces Hui while remaining in place")
	await shot(world,"player-stops-fighting")
	reel._advance(3.8)
	check(reel._offer.rotation.x<-.4,"Xiaoman raises her attached arms and lantern")
	check(reel._xiaoman.global_position.distance_to(art.accord.global_position)<npc_at.origin.distance_to(art.accord.global_position)-1.,"Xiaoman walks toward Hui with her lantern")
	check(reel._xiaoman.get_node("LegL").rotation.x!=0.,"approach has connected walking steps, not a sliding statue")
	var listen_now: Transform3D=bone_world(reel,"head")
	check(listen_now.basis.z.normalized().dot((reel._xiaoman.global_position+Vector3.UP*1.65-listen_now.origin).normalized())>listen_before_dot+.2,"player visibly turns head and shoulders to listen to Xiaoman")
	check(reel._xiaoman.get_node("Head").rotation.x>.001,"Xiaoman acknowledges the player's glance")
	var framed:=true
	for point: Vector3 in [bone_world(reel,"head").origin,bone_world(reel,"hand.l").origin,art.accord.global_position+Vector3.UP*2.5,reel._offer.global_position]:
		framed=framed and not reel.camera.is_position_behind(point) and Rect2(Vector2(25,25),Vector2(1230,610)).has_point(reel.camera.unproject_position(point))
	check(framed,"one shared composition keeps player hands, Hui and Xiaoman visible together")
	await shot(world,"xiaoman-offers-light")
	reel._advance(4.8)
	check(reel._fire.visible and reel._shelter.visible,"Hui shelters a single small fragment, without taking the player's ember")
	check(art.accord.get_node("Body/MantleL").rotation.z<.4,"Hui opens defensive mantle voluntarily")
	check(world.step==world.Step.LAST and not world.soothed,"no pact, rescue or dawn is granted by acting")
	check(reel._xiaoman.global_position.is_equal_approx(reel._approach.back()) and absf(reel._xiaoman.get_node("LegL").rotation.x)<.001,"Xiaoman stops beside Hui before allowing the light to rest")
	var withdrawn:=bone_world(reel,"hand.l").origin.distance_to(bone_world(reel,"chest").origin)
	check(withdrawn<open_distance*skeleton.global_basis.get_scale().x-.03,"player draws open hand back when Hui asks for distance")
	var stable_scale: Vector3=skeleton.get_bone_pose_scale(skeleton.find_bone("chest"))
	for i in 100: reel._act(0)
	check(skeleton.get_bone_pose_scale(skeleton.find_bone("chest")).is_equal_approx(stable_scale),"breathing never accumulates model scale across frames")
	var saved_time: float=reel.elapsed
	var approach_is_smooth:=true
	var shrine: Vector3=world.pos(world.LAMPS[2])
	var radial:=shrine.normalized()
	var clearance:=INF
	var last_position:=Vector3.ZERO
	var last_yaw:=0.0
	for frame in range(264,841):
		reel.elapsed=frame/60.
		reel._act(1./60.)
		for side: float in [-1.,1.]:
			var column:=shrine+radial*1.2+radial.cross(Vector3.UP)*side*1.6
			var offset: Vector3=world.to_local(reel._xiaoman.global_position)-column
			clearance=minf(clearance,Vector2(offset.x,offset.z).length())
		if frame>264:
			approach_is_smooth=approach_is_smooth and reel._xiaoman.global_position.distance_to(last_position)*60.<2.5 and absf(wrapf(reel._xiaoman.global_rotation.y-last_yaw,-PI,PI))<.10
		last_position=reel._xiaoman.global_position
		last_yaw=reel._xiaoman.global_rotation.y
	check(clearance>1.25,"Xiaoman and her lantern clear both third-shrine column bases throughout the walk")
	check(approach_is_smooth,"Xiaoman's entire walk has continuous position and gradual body turns")
	reel.elapsed=saved_time
	reel._act(0)
	await shot(world,"hui-accepts-fragment")
	reel._advance(6.)
	check(root.get_camera_3d()==reel.camera,"dedicated live 3D camera owns the shot")
	await shot(world,"three-routes")
	reel._advance(.5)
	check(not world.lamps[0].visible,"first lamp waits until final shot")
	reel._advance(3.)
	check(world.lamps[0].visible and not world.lamps[1].visible and not world.lamps[2].visible,"only the first ancient lamp returns weakly")
	check(reel._mist.all(func(m): return not m.visible),"local wound mist has dispersed")
	check(world.get_node("SanctumArt").victory_calm==1.,"floating rocks and core rings settled")
	await shot(world,"night-heart-first-light")
	var boundary: Transform3D=reel.camera.global_transform
	var first_energy: float=world.lamps[0].get_children().filter(func(n): return n is OmniLight3D)[0].light_energy
	reel._advance(.5)
	check(reel.playing and story.calls==0,"act II follows act I without releasing input or battle dialogue")
	check(reel.camera.global_position.distance_to(boundary.origin)<.65 and reel._fade.color.a==0 and reel.camera.global_basis.z.distance_to(boundary.basis.z)<.00001,"act boundary continues the same uncut, fixed-axis take")
	check(is_equal_approx(reel._response.strength.x,first_energy),"first lamp response continues exact act I energy")
	check(not world.lamps[1].visible and not world.lamps[2].visible,"remaining lamps do not ignite at act boundary")
	var lantern_origin: Vector3=reel._response.to_global(reel._response._source.points[0])
	check(lantern_origin.distance_to(reel._offer.to_global(Vector3(0,-.22,.38)))<.001,"act II light begins at Xiaoman's actual hand lantern")
	var three_roads: bool=reel._response.links.size()==3
	for i in 3:
		var points: Array=reel._response.links[i].points
		three_roads=three_roads and points[0].is_equal_approx(reel._response._junction) and points.back().is_equal_approx(world.pos(world.LAMPS[i],.09))
	check(three_roads,"three branches follow the common ancient inlay junction to the real lamp bases")
	var visible_lamps:=true
	for i in 3:
		reel._stable_camera(24.+[4.8,9.,13.6][i])
		visible_lamps=visible_lamps and Rect2(Vector2(25,25),Vector2(1230,610)).has_point(reel.camera.unproject_position(world.lamps[i].global_position))
	check(visible_lamps,"each lamp is in frame before its returning light brightens")
	reel._stable_camera(reel.elapsed)
	reel._advance(1.2)
	check(reel._response._source.pulse.visible and reel._response.links.all(func(r): return not r.pulse.visible),"lantern light enters the inlays before any of the three branches receives it")
	await shot(world,"xiaoman-lantern-to-inlays")
	reel._advance(2.8)
	check(reel._response.links[0].pulse.visible and not reel._response.links[1].pulse.visible,"first keeper sends a single response toward second lamp")
	await shot(world,"lamp-road-first-response")
	reel._advance(5.5)
	check(world.lamps[1].visible and not world.lamps[2].visible,"second lamp answers before third")
	var act_two_time: float=reel.elapsed
	var act_two_strength: Vector3=reel._response.strength
	paused=true
	reel.set_process(true)
	await frames(4)
	check(is_equal_approx(reel.elapsed,act_two_time) and reel._response.strength.is_equal_approx(act_two_strength),"act II lamp waves and subtitles freeze while paused")
	paused=false
	reel.set_process(false)
	await shot(world,"lamp-road-second-lamp")
	reel._advance(5.5)
	check(world.lamps.all(func(l): return l.visible),"third lamp joins the repaired network")
	check(reel._response.strength.is_equal_approx(Vector3.ONE*.7),"three lights settle at equal restrained brightness")
	await shot(world,"lamp-road-three-lamps")
	reel._advance(6.)
	check(reel._response.inward.all(func(r): return not r.pulse.visible),"return signals settle at the open night-heart ring")
	check(reel._response._center.visible and reel._chest.visible,"unjoined night heart and player's ember are visible together")
	check(not world.soothed and world.step==world.Step.LAST and not world.can_use("heart"),"act II does not grant pact, interactions or completion")
	await shot(world,"lamp-road-unjoined-heart")
	# Sample the entire take, not only selected transitions: no internal fade,
	# rotation, lens changes, velocity spikes or abrupt acceleration are allowed.
	var stable:=true
	var previous: Transform3D
	var previous_velocity:=Vector3.ZERO
	var max_speed:=0.0
	var max_acceleration:=0.0
	for frame in range(80,2881):
		reel._stable_camera(frame/60.)
		var transform: Transform3D=reel.camera.global_transform
		if frame>80:
			var velocity: Vector3=(transform.origin-previous.origin)*60.
			max_speed=maxf(max_speed,velocity.length())
			if frame>81: max_acceleration=maxf(max_acceleration,(velocity-previous_velocity).length()*60.)
			previous_velocity=velocity
			stable=stable and transform.basis.z.distance_to(previous.basis.z)<.00001
		stable=stable and is_equal_approx(reel.camera.fov,55.) and reel._fade.color.a==0
		previous=transform
	check(stable,"single continuous take has no internal cuts, fades, rotations or zoom")
	check(max_speed<1.3 and max_acceleration<.6,"dolly velocity and acceleration stay slow and smooth: %.3f / %.3f" % [max_speed,max_acceleration])
	reel._advance(4.6)
	check(not reel.playing and world.player.process_mode==mode,"controls restored after smooth camera return")
	check(root.get_camera_3d()==camera,"original gameplay camera restored")
	check(real_weapon.get_parent()==original_weapon_parent and world.player.get_node("WeaponLoadout")._model==real_weapon,"original equipped weapon restored before gameplay resumes")
	check(world.player.position.is_equal_approx(position),"no teleport at cinematic end")
	check(story.calls==1 and not story.cinematic,"original battle dialogue resumes exactly once")
	check(world.player.get_node("Visuals/Model/AnimationPlayer").callback_mode_process==callback_mode,"original animation evaluation restored")
	check(skeleton.get_bone_pose_scale(skeleton.find_bone("chest")).is_equal_approx(reel._chest_pose_scale),"chest proportions restored after performance")
	check(art.residents[2].global_position.is_equal_approx(reel._approach.back()),"Xiaoman stays beside Hui instead of teleporting back at the end")
	check(art.residents[2].get_parent().global_position.is_equal_approx(npc_at.origin),"original shrine interaction root remains unchanged")
	check(not is_instance_valid(reel._chest) or reel._chest.is_queued_for_deletion(),"temporary acting props removed")
	check(world.lamps.all(func(l): return l.visible),"three responding lamps remain lit during the following dialogue")
	world.actor_down(world.boss)
	check(story.calls==1,"duplicate victory does not repeat film or dialogue")
	story.release.call()
	check(world.step==world.Step.PIPE and world.lamps.all(func(l): return l.visible),"dialogue confirmation continues existing pact flow")
	check(not world.get_node("SanctumArt").victory_lighting,"original lamp lighting restored for pact")
	check(reel._response.is_queued_for_deletion(),"temporary lamp-road visuals removed before original pact interactions")
	world.queue_free()
	await frames(3)
	for cancel_at: float in [9.,39.]:
		var replacement:=load("res://scenes/dungeon/level07/Level07World.tscn").instantiate() as Node3D
		root.add_child(replacement)
		await frames(10)
		var other_story:=Story.new()
		replacement.add_child(other_story)
		replacement.story=other_story
		replacement.active=true
		replacement.boss.hp=0
		replacement.boss.phase=2
		var abort:=replacement.get_node("VictoryReel")
		var original_mode: int=replacement.player.process_mode
		var original_npc: Transform3D=replacement.get_node("SanctumArt").residents[2].global_transform
		var npc_head: Node3D=replacement.get_node("SanctumArt").residents[2].get_node("Head")
		npc_head.rotation.x=.025
		var original_head: Transform3D=npc_head.transform
		var original_animator: AnimationPlayer=replacement.player.get_node("Visuals/Model/AnimationPlayer")
		var weapon: Node3D=replacement.player.get_node("WeaponLoadout")._model
		var weapon_parent:=weapon.get_parent()
		original_animator.speed_scale=1.4
		var speed_restored: Array=[false]
		abort.tree_exited.connect(func(): speed_restored[0]=is_equal_approx(original_animator.speed_scale,1.4))
		var original_lamps: Array=replacement.lamps.map(func(l): return [l.visible,l.scale])
		check(abort.play(func(): other_story.calls+=1),"restart fixture begins cinematic at "+str(cancel_at))
		abort.set_process(false)
		abort._advance(cancel_at)
		replacement.set_physics_process(false)
		abort.queue_free()
		await frames(3)
		check(replacement.player.process_mode==original_mode and not other_story.cinematic,"removing reel restores input and story locks")
		check(root.get_camera_3d()==replacement.get_node("Camera3D") and other_story.calls==0,"cancellation restores camera without advancing story")
		check(replacement.get_node("SanctumArt").residents[2].global_transform.is_equal_approx(original_npc),"mid-gesture cancellation restores NPC transform")
		check(replacement.player.get_node("Visuals/Model/AnimationPlayer").callback_mode_process!=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL,"mid-gesture cancellation restores original animation controller")
		check(npc_head.transform.is_equal_approx(original_head) and speed_restored[0],"cancellation restores preexisting NPC head pose and animation speed")
		check(weapon.get_parent()==weapon_parent and replacement.player.get_node("WeaponLoadout")._model==weapon,"cancellation restores the real weapon to its original hand attachment")
		var restored:=true
		for i in 3: restored=restored and replacement.lamps[i].visible==original_lamps[i][0] and replacement.lamps[i].scale.is_equal_approx(original_lamps[i][1])
		check(restored,"cancellation restores all three lamps instead of leaving a cinematic state")
		check(not replacement.get_node("SanctumArt").victory_lighting,"cancellation releases cinematic lighting")
		replacement.queue_free()
		await frames(3)
	root.get_node("MusicManager").stop_music()
	print("LEVEL07_VICTORY: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
