extends SceneTree
var checks:=0
var failures:=0
class Story extends Node:
	var evidence: Dictionary={}
	var records: Dictionary={}
	var cinematic:=false
	var pages: Array[String]=[]
	func set_cinematic(value: bool) -> void: cinematic=value
	func add_page(id: String,_kind: String) -> void: records[id]={}
	func inspect(id: String) -> bool:
		pages.append(id)
		evidence[id]={"read":false}
		return true
func _initialize() -> void: run.call_deferred()
func check(value: bool,label: String) -> void:
	checks+=1
	if not value: failures+=1; printerr("FAIL ",label)
func frames(count: int) -> void:
	for i in count: await process_frame
func shot(label: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args(): return
	await frames(4)
	RenderingServer.force_draw(false)
	check(root.get_texture().get_image().save_png("res://.godot/fire-night-connection/"+label+".png")==OK,"render "+label)
func fixture() -> Node3D:
	var world:=load("res://scenes/dungeon/level07/Level07World.tscn").instantiate() as Node3D
	root.add_child(world)
	await frames(12)
	world.set_physics_process(false)
	world.active=true
	world.boss.hp=0
	world.get_node("VictoryReel").played=true
	var art:=world.get_node("SanctumArt")
	art.begin_standoff()
	world.boss.hide()
	art.accord.position=Vector3(-.85,0,-4.55)
	art.accord.get_node("Body").rotation.x=-.34
	art.accord.get_node("Body/MantleL").rotation.z=.15
	art.accord.get_node("Body/MantleR").rotation.z=-.15
	art.victory_calm=1.
	world.collector.hide()
	world.shadow.hide()
	world.ward.hide()
	world.shut=true
	world.curtain.position=world.pos(world.SHIELD)
	world.curtain.rotation.y=.86
	for node in world.hall.get_children():
		if node is Node3D and node.position.distance_to(world.pos(world.RIFT))<.01: node.hide()
	art.residents[2].global_position=world.to_global(Vector3(4.35,0,1.35))
	for lamp: Node3D in world.lamps: lamp.show()
	world.player.position=Vector3(0,.05,1.8)
	world.step=world.Step.PIPE
	var story:=Story.new()
	world.add_child(story)
	world.story=story
	return world
func run() -> void:
	root.size=Vector2i(1280,720)
	root.content_scale_size=Vector2i.ZERO
	if "--capture" in OS.get_cmdline_user_args(): DirAccess.make_dir_recursive_absolute("res://.godot/fire-night-connection")
	var world: Node3D=await fixture()
	var movie:=world.get_node("FireNightConnection")
	var art:=world.get_node("SanctumArt")
	var story: Story=world.story
	check(not movie.play(func(): pass),"cannot connect before proof interaction")
	world.use_fixture("heart")
	check(world.step==world.Step.SHARE and story.pages==["broken_pipe"],"original first heart interaction still presents the broken pipe")
	world.use_fixture("heart")
	check(not movie.played and not world.soothed,"required proof confirmation cannot be bypassed")
	story.evidence.broken_pipe.read=true
	var player_at: Vector3=world.player.global_position
	var player_mode: int=world.player.process_mode
	var weapon: Node3D=world.player.get_node("WeaponLoadout")._model
	var weapon_parent:=weapon.get_parent()
	var camera: Camera3D=world.get_node("Camera3D")
	var env: Environment=world.get_node("WorldEnvironment").environment
	var night_color:=env.background_color
	world.use_fixture("heart")
	check(movie.playing and movie.played and story.cinematic,"half-ember interaction starts the real third act")
	check(world.step==world.Step.SHARE and not world.soothed and not world.finished,"pact and completion wait for the connection")
	check(not world.can_use("heart") and world._victory_playing(),"world interaction and progression lock includes act III")
	check(root.get_camera_3d()==movie.camera and not movie.sun.visible,"dedicated camera starts with the sun hidden")
	var paused_at: float=movie.elapsed
	paused=true
	await frames(4)
	check(is_equal_approx(movie.elapsed,paused_at),"third-act camera and gestures freeze during pause")
	paused=false
	movie.set_process(false)
	Input.action_press("move_forward")
	for i in 8: await physics_frame
	Input.action_release("move_forward")
	check(world.player.global_position.is_equal_approx(player_at),"held movement cannot displace the protagonist")
	movie._advance(1.5)
	await shot("heart-triangle")
	var framed:=true
	for actor: Node3D in [world.player,art.accord,art.residents[2]]:
		for height: float in [.7,3.25 if actor==art.accord else 1.9]:
			var point:=actor.global_position+Vector3.UP*height
			framed=framed and movie.camera.is_position_in_frustum(point)
	check(framed,"opening includes all three upper bodies")
	movie._advance(2.9)
	check(art.accord.global_position.distance_to(Vector3.ZERO)>2. and art.accord.visible,"Hui voluntarily yields the night heart without vanishing")
	check(weapon.get_parent()==movie._holster,"real weapon is stowed before the two-hand gesture")
	await shot("hui-opens-night-heart")
	movie._advance(3.6)
	var left: Vector3=movie._bone("hand.l").origin
	var right: Vector3=movie._bone("hand.r").origin
	check(left.distance_to(right)<.55 and left.y>movie._bone("chest").origin.y-.12 and right.y>movie._bone("chest").origin.y-.12,"both connected hands cup the ember at chest height")
	check(movie.half_ember.global_position.distance_to((left+right)*.5+Vector3.UP*.07)<.03,"rising fragment begins in the player's actual palms")
	check(movie.chest_ember.visible and movie.chest_ember.scale.x>.55,"a living ember stays with the player")
	check(Rect2(Vector2(25,25),Vector2(1230,610)).has_point(movie.camera.unproject_position((left+right)*.5)),"actual cupped hands remain visible inside the cinematic frame")
	check(not movie.sun.visible,"the solar body does not appear before the seed rises")
	await shot("player-cups-half-ember")
	movie._advance(5.5)
	check(movie.half_ember.global_position.y>left.y+.55,"ember rises from the hands toward the heart")
	check(movie.sun.visible and movie.sun.get_meta("remote_summit",false),"connection reveals the remote fallen sun at the summit")
	check(movie.night_cradle.visible and movie._night_material.albedo_color.a>0.,"night forms an open cradle around the solar fire")
	check(not world.soothed and story.pages==["broken_pipe"],"no early new-pact reading or reward")
	await shot("fire-and-night-find-each-other")
	var end_time: float=movie.elapsed+7.5
	movie._advance(15.-movie.elapsed)
	var hand: Node3D=movie._li.right_arm.get_node("Hand")
	check(movie._summit.visible and is_equal_approx(movie._hinge.rotation.x,-.55),"黎回到第四关重燃台，左杆保持原角度")
	check(hand.global_position.distance_to(movie._grip.global_position)<.01,"黎的手握住解除镜阵拉杆")
	for instant: float in [15.5,16.,16.5,17.1]:
		movie._advance(instant-movie.elapsed)
		check(hand.global_position.distance_to(movie._grip.global_position)<.01,"拉杆运动中手掌接触 "+str(instant))
		check(Rect2(32,38,1216,575).has_point(movie.camera.unproject_position(hand.global_position)),"山顶拉杆留在镜头内")
	check(movie._hinge.rotation.x>1.6 and movie._mirror_locks[2].position.x>.01,"青杆落到底，镜锁随之打开")
	await shot("li-releases-the-mirror")
	movie._advance(end_time-movie.elapsed)
	check(movie._streams.all(func(s): return s.all(func(p): return p.material_override.albedo_color.a>.4)),"gold and blue-grey currents remain together")
	check(env.background_color.is_equal_approx(night_color),"night background remains instead of turning into a yellow sky")
	check(art.accord.visible and world.boss.is_dead() and not world.boss.is_encounter_active(),"Hui remains a living story presence without restarting combat")
	check(world.lamps.all(func(l): return l.visible),"all three ancient lamps remain part of the balance")
	check(world.released.size()==4 and world.released.all(func(n): return Vector2(n.position.x,n.position.z).length()>7.),"the four crescent-marked people continue along their original return routes")
	await shot("balanced-fire-and-night")
	check(movie.half_ember.power>.99 and movie.half_ember.light.light_energy>5.,"three feeds charge the flame and illuminate the hall")
	check(movie._establish.distance_to(movie._close.origin)>1.5 and movie._close.origin.distance_to(player_at)>5.,"group shot eases forward without crowding the player")
	var steady:=true
	var previous: Transform3D
	for frame in range(80,1681):
		movie.elapsed=frame/60.
		movie._camera()
		if frame>80: steady=steady and movie.camera.global_basis.z.distance_to(previous.basis.z)<.00001 and movie.camera.global_position.distance_to(previous.origin)<.055
		steady=steady and movie._fade.color.a==0 and is_equal_approx(movie.camera.fov,55.)
		previous=movie.camera.global_transform
	check(steady,"one slow continuous camera take has no internal cuts, spins or zoom")
	movie.elapsed=21.
	movie._advance(7.)
	var boundary: Transform3D=movie.camera.global_transform
	movie._advance(.1)
	check(movie.camera.global_position.distance_to(boundary.origin)<.04 and movie._fade.color.a==0.,"no cut into the pact")
	check(art.accord.global_position.distance_to(player_at)>=5.24,"pact leaves room for Hui's mantle")
	var clear_pair:=true
	for frame in range(28*60,41*60):
		movie.elapsed=frame/60.
		movie._camera()
		var separation: Vector3=player_at-art.accord.global_position
		clear_pair=clear_pair and separation.dot(movie.camera.global_basis.x)>3.6
		# Test the visible composition instead of enforcing the old wide shot.
		for actor: Node3D in [world.player,art.accord,art.residents[2]]:
			var shoulder:=actor.global_position+Vector3.UP*(1.85 if actor==art.accord else 1.35)
			var screen: Vector2=movie.camera.unproject_position(shoulder)
			clear_pair=clear_pair and Rect2(32,38,1216,575).has_point(screen)
		var head: Vector2=movie.camera.unproject_position(player_at+Vector3.UP*1.9)
		var waist: Vector2=movie.camera.unproject_position(player_at+Vector3.UP*.85)
		clear_pair=clear_pair and head.distance_to(waist)>85. and head.distance_to(waist)<230.
	check(clear_pair,"camera leaves lateral clearance through the pact approach")
	var head_gap := INF
	var feet_in_frame := true
	var top_in_frame := true
	# 从台词开始前两秒到收尾后两秒，按实际演出时钟逐帧取样。
	movie.elapsed=33.
	for frame in range(1980,2437):
		movie._advance(frame/60.-movie.elapsed)
		var core: Node3D=movie.half_ember.relic
		var low: float=core.global_position.y-1.02*core.global_basis.get_scale().y
		head_gap=minf(head_gap,low-maxf(movie._bone("head").origin.y+.36,player_at.y+2.1))
		feet_in_frame=feet_in_frame and movie.camera.is_position_in_frustum(player_at)
		top_in_frame=top_in_frame and movie.camera.is_position_in_frustum(core.global_position+Vector3.UP*1.02*core.global_basis.get_scale().y)
	print("PACT sampled_frames=457 minimum_clearance=",head_gap)
	check(head_gap>=.30 and feet_in_frame,"晶体与外环高于头顶至少 0.3 米，脚部在画面内")
	check(top_in_frame,"回应台词期间晶体尖端也在画幅内")
	movie.elapsed=28.1
	movie._advance(5.45)
	check(movie._eyes.size()==2 and movie._eyes[0].scale.y<.2,"Hui closes his eyes during the bow")
	await shot("pact-bow")
	movie._advance(3.25)
	check(movie.playing and not world.soothed and story.cinematic,"the answering gesture precedes settlement")
	await shot("pact-response")
	movie._advance(10.7)
	check(movie.sun.position.y>7.3 and movie.half_ember.scale.x<.5 and movie.night_cradle.position.y>1.5,"night lifts the sun while the ember rests")
	await shot("pact-sunrise")
	movie._advance(6.5)
	await shot("ending-hall")
	movie._advance(5.)
	check(movie.home!=null and movie.home.tower.visible and not world.soothed,"original tower before settlement")
	await shot("ending-keeper")
	movie._advance(14.)
	await shot("ending-town")
	movie._advance(3.)
	var flight_eye: Vector3=movie.home.eye.position
	check(movie.home.eye.is_position_in_frustum(movie.home.vista.bird.global_position),"white crow crosses the town in frame")
	await shot("ending-flight")
	movie._advance(11.)
	check(movie.home.cards[1].modulate.a>.99 and not world.soothed,"end card holds before settlement")
	check(movie.home.eye.position.y>flight_eye.y and movie.home.eye.position.z>flight_eye.z and movie.home.veil.color.a<.01,"live town remains visible under the inscription")
	check(movie.home.logo.texture.get_width()>=1700 and movie.home.logo.modulate.a>.99,"custom vector logo reaches full contrast")
	check(movie.home.town._environment.fog_density<.002 and movie.home.town._mist.all(func(bank): return bank.get_shader_parameter("sheet_weight")<.05),"town remains clear during the pullback")
	await shot("ending-title")
	movie._advance(6.)
	check(not movie.playing and world.step==world.Step.DAWN and world.soothed,"successful connection alone commits the original pact state")
	check(story.pages==["broken_pipe","new_pact"] and not world.finished,"original pact reading still precedes the ending and completion")
	check(root.get_camera_3d()==camera and world.player.process_mode==player_mode and not story.cinematic,"game camera, controls and story inspection restored")
	check(weapon.get_parent()==weapon_parent,"same equipped weapon returns to its original attachment")
	check(world.player.global_position.is_equal_approx(player_at),"protagonist remains at the actual interaction position")
	check(movie.sun.visible and movie.night_cradle.visible and art.accord.visible,"balanced tableau and Hui remain after the cinematic")
	check(movie.chest_ember.get_parent() is BoneAttachment3D and movie.chest_ember.get_parent().bone_name=="chest","remaining ember follows the real chest after control returns")
	check(not movie.play(func(): pass),"third act cannot repeat or grant the pact twice")
	world.queue_free()
	await frames(3)
	for cancel_at: float in [13.,24.,35.,46.,68.]:
		var other: Node3D=await fixture()
		other.use_fixture("heart")
		other.story.evidence.broken_pipe={"read":true}
		var memories: Array=other.released.map(func(n): return n.position)
		var abort:=other.get_node("FireNightConnection")
		var old_mode: int=other.player.process_mode
		var old_hui: Transform3D=other.get_node("SanctumArt").accord.global_transform
		var old_env: Color=other.get_node("WorldEnvironment").environment.fog_light_color
		var callbacks: Array=[0]
		check(abort.play(func(): callbacks[0]+=1),"cancellation fixture starts")
		abort.set_process(false)
		abort._advance(cancel_at)
		abort.queue_free()
		await frames(3)
		check(other.player.process_mode==old_mode and not other.story.cinematic and callbacks[0]==0,"cancellation releases locks without granting a pact")
		check(other.get_node("SanctumArt").accord.global_transform.is_equal_approx(old_hui) and other.get_node("WorldEnvironment").environment.fog_light_color.is_equal_approx(old_env),"cancellation restores Hui and the original environment")
		check(root.get_camera_3d()==other.get_node("Camera3D") and not other.soothed,"cancellation restores original camera and uncommitted story state")
		var memories_restored:=true
		for i in memories.size(): memories_restored=memories_restored and other.released[i].position.is_equal_approx(memories[i])
		check(memories_restored,"cancellation restores the already freed memories without deleting them")
		other.queue_free()
		await frames(3)
	var exit_world: Node3D=await fixture()
	exit_world.step=exit_world.Step.SHARE
	exit_world.story.evidence.broken_pipe={"read":true}
	check(exit_world.get_node("FireNightConnection").play(func(): pass),"scene-exit fixture starts")
	exit_world.queue_free()
	await frames(4)
	check(root.get_children().filter(func(n): return n is Camera3D).is_empty(),"leaving the whole scene leaves no separate cinematic camera")
	root.get_node("MusicManager").stop_music()
	print("FIRE_NIGHT_CONNECTION: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
