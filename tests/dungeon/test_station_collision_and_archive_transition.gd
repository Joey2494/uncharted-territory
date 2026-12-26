extends SceneTree
## 用真实物理运动与逐帧视图检查交互台、档案室出入，避免只验证节点属性。
var checks := 0
var failures := 0
func _initialize() -> void: run.call_deferred()
func frames(n: int) -> void:
	for i in n: await physics_frame
func run() -> void:
	preload("res://scripts/integration/player_profile.gd").override_path = "user://collision-profile-%d.cfg" % Time.get_ticks_usec()
	preload("res://scripts/integration/campaign_progress.gd").override_path = "user://collision-progress-%d.cfg" % Time.get_ticks_usec()
	var level: Node3D = load("res://scenes/dungeon/level03/Level03Preview.tscn").instantiate()
	root.add_child(level)
	await frames(5)
	var player: CharacterBody3D = level.get_node("Player")
	player.set_physics_process(false)
	for station: Node3D in level.get_node("Stations").get_children():
		# 斜井的交互点随玩家选择的层位移动，井沿必须可走。
		if station.name == &"well":
			var along := player.global_transform
			along.origin = level.devices.FACE + Vector3(1.25,0.05,7.0 * level.devices.STEP)
			check(not station.has_node("Body"), "层位指针无独立碰撞体")
			check(not player.test_move(along, Vector3.BACK * 3.0), "井沿可沿层号连续移动")
			var ray := PhysicsRayQueryParameters3D.create(along.origin+Vector3.UP,along.origin+Vector3.BACK*3.0+Vector3.UP,1)
			check(level.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "斜井指针不在井沿留下空气墙")
			continue
		for direction in [Vector3.RIGHT, Vector3.FORWARD]:
			var pose := player.global_transform
			pose.origin = station.global_position-direction*1.5+Vector3.UP*0.05
			check(player.test_move(pose, direction*3), "交互台阻止角色扫掠穿越："+station.name)
		var center := station.global_position+Vector3.UP*0.4
		var hit := level.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(center-Vector3.RIGHT*1.5,center+Vector3.RIGHT*1.5,1))
		check(not hit.is_empty(), "交互台实体阻挡射线："+station.name)
	player.global_position=level.get_node("Stations/tide").global_position+Vector3(0,0.05,1.2)
	check(level.get_node("Stations/tide").can_interact(player), "补碰撞后仍可在台前交互")
	level.queue_free()
	await frames(3)
	var viewport:=SubViewport.new()
	viewport.size=Vector2i(1152,720)
	root.add_child(viewport)
	var host: Node3D=load("res://scenes/dungeon/Level02Run.tscn").instantiate()
	viewport.add_child(host)
	host._on_run_started()
	await frames(5)
	var camera: Camera3D=host._dungeon.get_node("Camera3D")
	var puzzle: Node3D=host._dungeon.puzzle
	player=host._player
	player.set_physics_process(false)
	camera.set_process(false)
	# 东侧通道进出：每帧移动 0.06 米，模拟真实步行，不用跨地图瞬移代替过门。
	player.global_position=puzzle.to_global(Vector3(10,0.05,0))
	camera.reset_follow()
	for direction in [-1,1]:
		var worst:=0.0
		var visible_all:=true
		for i in 70:
			var before:=camera.global_position
			player.position.x+=direction*0.06
			camera._process(1.0/60.0)
			# 放行真实帧的延迟 HUD 布局回调，再检查屏幕最终构图。
			await process_frame
			worst=maxf(worst,before.distance_to(camera.global_position))
			for height: float in [0.05,2.0]:
				var point:=player.global_position+Vector3.UP*height
				visible_all=visible_all and not camera.is_position_behind(point) and camera.get_safe_frame().grow(0.01).has_point(camera.unproject_position(point)/Vector2(viewport.size))
		check(worst<0.9, "档案室东门双向切换无单帧跳变：%.3f" % worst)
		check(visible_all,"东门过渡逐帧保留玩家上下轮廓")
	# 北侧密室通道也覆盖往返，不能只修正东侧入口。
	player.global_position=puzzle.to_global(Vector3(0,0.05,-10))
	camera.reset_follow()
	for direction in [1,-1]:
		var worst:=0.0
		var visible_all:=true
		for i in 70:
			var before:=camera.global_position
			player.position.z+=direction*0.06
			camera._process(1.0/60.0)
			# 放行真实帧的延迟 HUD 布局回调，再检查屏幕最终构图。
			await process_frame
			worst=maxf(worst,before.distance_to(camera.global_position))
			for height: float in [0.05,2.0]:
				var point:=player.global_position+Vector3.UP*height
				visible_all=visible_all and not camera.is_position_behind(point) and camera.get_safe_frame().grow(0.01).has_point(camera.unproject_position(point)/Vector2(viewport.size))
		check(worst<0.9, "档案室北门双向切换无单帧跳变：%.3f" % worst)
		check(visible_all,"北门过渡逐帧保留玩家上下轮廓")
	# 门槛处轻微往返时不反复切换固定/跟随构图。
	player.global_position=puzzle.to_global(Vector3(7.9,0.05,0))
	camera._process(1.0/60.0)
	var height := camera.global_position.y
	var initial_basis := camera.global_basis
	for i in 12:
		player.global_position=puzzle.to_global(Vector3(8.05 if i%2==0 else 7.95,0.05,0))
		camera._process(1.0/60.0)
		check(is_equal_approx(camera.global_position.y, height) and camera.global_basis.is_equal_approx(initial_basis), "门槛往返保持高度和俯角")
	# 旧桥槽的两端都应是可走的地面；射线能命中实际的勘验台柜体。
	for z: float in [-3.5, 3.5]:
		var pose := player.global_transform
		pose.origin = puzzle.to_global(Vector3(-5, 0.05, z))
		check(not player.test_move(pose, Vector3.FORWARD), "取样区西侧空地可以穿行 z=%s" % z)
	var bench: StaticBody3D = puzzle.get_node("SurveyBench/Base")
	var point := bench.global_position
	var ray := PhysicsRayQueryParameters3D.create(point - Vector3.BACK*2, point + Vector3.BACK*2, 1, [player.get_rid()])
	var hit := puzzle.get_world_3d().direct_space_state.intersect_ray(ray)
	check(hit.get("collider") == bench, "勘验台可见的柜体拦截弹道")
	viewport.queue_free()
	await frames(3)
	root.get_node("MusicManager").stop_music()
	await create_timer(0.15).timeout # 等待音频混音线程释放已停止的播放实例。
	finish.call_deferred()
func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",message)
func finish() -> void:
	print("STATION_TRANSITION: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
