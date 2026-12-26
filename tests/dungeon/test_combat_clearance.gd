extends SceneTree
## 使用七关真实节点。这里独立检查门体几何，触发条件与剧情放行由各关战役测试覆盖。
## 关闭时探测两侧的门心和边缘。打开时移除本组屏障，要求至少一条可双向通过的路线。
const Motion = preload("res://scenes/enemies/enemy_motion.gd")
const Profile = preload("res://scripts/integration/player_profile.gd")
const Progress = preload("res://scripts/integration/campaign_progress.gd")
var fails := 0
var actors := 0
var doors := 0
var checks := 0

func _initialize() -> void:
	Profile.override_path = "user://survey.cfg"
	Progress.override_path = "user://survey-progress.cfg"
	run.call_deferred()

func require(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL ", msg)

func run() -> void:
	for i in range(1,8):
		change_scene_to_file("res://Main.tscn" if i == 1 else "res://scenes/dungeon/Level%02dRun.tscn" % i)
		await scene_changed
		var h := current_scene
		h._on_run_started()
		if i == 5:
			for f in 8: await physics_frame
			h._story.reader.close()
		for tick in 25: await physics_frame
		var w:Node3D = h._dungeon
		w.set_physics_process(false)
		var guards := 0
		for actor: CharacterBody3D in w.find_children("*","CharacterBody3D",true,false):
			if not actor.has_meta(Motion.NAVIGATION): continue
			var nav: Node = actor.get_meta(Motion.NAVIGATION)
			var blocked := Motion._contacts(actor,nav,actor.global_position)
			require(blocked.is_empty(), "%d %s %s obstacle=%s" % [i,actor.name,actor.global_position,blocked.front().collider if blocked else ""])
			guards += 1
		actors += guards
		require(guards==[9,13,20,20,17,13,9][i-1],"%d 关敌人注册数量" % i)
		if i == 4:
			for id in "ABCDEFGHIJKL":
				w.layout.seal_room(id,true)
		var gates := []
		for wall in w.find_children("*","StaticBody3D",true,false):
			if wall.has_method("set_combat_locked") or (i==3 and wall.get_parent().name == &"Barriers"):
				gates.append(wall)
		if i==6:
			gates.append_array([w.hatch,w.lock_c,w.lock_d])
			gates.append_array(w.cycle.doors.values())
		if i==7:
			gates.append_array(w.route.guards.values())
			gates.append_array(w.route.barriers)
		print("SURVEY ",i," guards=",guards," gates=",gates.size())
		doors += gates.size()
		require(gates.size()==[9,14,21,48,11,6,27][i-1],"%d 关门禁注册数量" % i)
		for g in gates:
			var col: CollisionShape3D = g.find_children("*","CollisionShape3D",false,false)[0]
			if i==6: g.position.y = col.shape.size.y*0.5
			if g.has_method("set_combat_locked"): g.set_combat_locked(true)
			g.collision_layer = 1
			col.disabled = false
		await physics_frame
		await physics_frame
		for g in gates: probe(g,h._player,i,true)
		if i == 6:
			require(not w.press.get_child(0).disabled, "升模前压模仍封路")
			w.raise_press()
			require(w.press.get_child(0).disabled, "压模升起后释放碰撞")
		for g in gates: g.collision_layer = 0
		await physics_frame
		await physics_frame
		for g in gates: probe(g,h._player,i,false)
		await yard(w,i)
		paused=false
	current_scene.queue_free()
	for f in 6: await physics_frame
	print("SURVEY ",actors," actors, ",doors," barriers, ",checks," checks, ",fails," failures")
	quit(1 if fails else 0)

func probe(g: StaticBody3D, player: CharacterBody3D, level: int, solid: bool) -> void:
	var col: CollisionShape3D = g.find_children("*","CollisionShape3D",false,false)[0]
	var dims: Vector3 = col.shape.size
	var wide := dims.x >= dims.z
	var axis := (col.global_basis.z if wide else col.global_basis.x).normalized()
	var across := (col.global_basis.x if wide else col.global_basis.z).normalized()
	var center := col.global_position * Vector3(1,0,1)
	var edge := maxf(dims.x,dims.z)*0.5 - 0.012
	var span := minf(dims.x,dims.z)*0.5 + 0.56
	var space := player.get_world_3d().direct_space_state
	var label := "%d %s %s" % [level,g.name,center]
	if not solid:
		# 宽闸中央可能是炉柱或灯座。必须找到双向连续通路，且弹道可贯通。
		var clear := false
		for j in range(0,ceili((edge-0.38)/0.1)+1):
			for side in [1,-1]:
				var mid := center+across*(j*0.1*float(side))
				var walk := player.global_transform
				var ok := true
				for direction in [axis,-axis]:
					walk.origin = mid-direction*span+Vector3.UP*0.05
					if player.test_move(walk,direction*2.0*span):
						ok=false
						break
					for y in [0.65,0.95,1.10]:
						var pos:Vector3=mid+Vector3.UP*y
						var line := PhysicsRayQueryParameters3D.create(pos-direction*span,pos+direction*span,1)
						line.hit_from_inside=true
						if not space.intersect_ray(line).is_empty(): ok=false
				if ok:
					clear=true
					break
			if clear: break
		require(clear,label+" no usable opening")
		return
	for sign_dir in [-1,1]:
		var reach: Vector3 = axis*span*sign_dir
		for x in [-edge,0.0,edge]:
			for height in [0.65,0.95,1.10]:
				var mid: Vector3 = center + Vector3.UP*height + across*x
				var ray := PhysicsRayQueryParameters3D.create(mid-reach,mid+reach,1)
				ray.hit_from_inside = true
				var hit := space.intersect_ray(ray)
				require(not hit.is_empty(),label+" ray solid="+str(solid)+" x="+str(x)+" h="+str(height)+" hit="+str(hit.get("collider")))
		var at := player.global_transform
		at.origin = center-reach+Vector3.UP*0.05
		require(player.test_move(at,reach*2),label+" player solid="+str(solid))

func obstacle(at: Vector3, size: Vector3) -> StaticBody3D:
	var obj := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	col.shape.size = size
	obj.position = at
	obj.add_child(col)
	root.add_child(obj)
	return obj

func yard(w: Node3D, level: int) -> void:
	# 用关卡内实际敌人的尺寸、比例和碰撞例外，在关外的同一块测试地面逐个施加障碍。
	var origin := Vector3(224,0,0)
	var yard_floor := obstacle(origin+Vector3.DOWN*0.5,Vector3(36,1,36))
	var block := obstacle(origin+Vector3.UP*1.5,Vector3(5.5,3,0.46))
	block.rotation.y = 0.56
	var rock := obstacle(origin+Vector3(10,0.23,0),Vector3(0.68,0.46,0.72))
	await physics_frame
	for actor: CharacterBody3D in w.find_children("*","CharacterBody3D",true,false):
		if not actor.has_meta(Motion.NAVIGATION): continue
		var nav: Node = actor.get_meta(Motion.NAVIGATION)
		var label := "%d %s" % [level,actor.name]
		actor.disable_mode=CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
		actor.process_mode=Node.PROCESS_MODE_DISABLED
		actor.collision_mask |= 1
		nav.body_shape.disabled=false
		actor.global_position = origin+Vector3(10,0.04,0)
		nav.has_safe=false
		require(not Motion._contacts(actor,nav,actor.global_position).is_empty(), label+" 低石块构造重叠")
		Motion._recover_overlap(actor,nav)
		require(Motion._contacts(actor,nav,actor.global_position).is_empty(), label+" 低石块脱困")
		var goal := origin+Vector3(0,0.04,-4)
		actor.global_position = origin+Vector3(0,0.04,4)
		nav.next_path=0
		nav.stuck=0
		nav.path.clear()
		var peak := 0.0
		const STEP := 0.06
		for n in 130:
			if actor.global_position.distance_to(goal)<0.45: break
			actor.velocity = actor.global_position.direction_to(goal)*3.0
			Motion.steer(actor,goal,STEP)
			actor.move_and_collide(actor.velocity*STEP)
			peak=maxf(peak,absf(block.to_local(actor.global_position).x))
		require(peak>2.75 and actor.global_position.distance_to(goal)<0.45,label+" 斜墙追击 peak="+str(peak)+" at="+str(actor.global_position))
		actor.global_position=origin+Vector3(-12,0.04,0)
	for obj in [yard_floor,block,rock]: obj.queue_free()
