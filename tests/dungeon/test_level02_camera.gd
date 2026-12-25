extends SceneTree
## 实际房间激活、镜头投影及物理遮挡回归。

const LEVEL := preload("res://scenes/dungeon/level02/Level02.tscn")
const BOSS_SCRIPT := preload("res://scenes/bosses/ruin_colossus.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	root.add_child(viewport)
	var map := LEVEL.instantiate()
	viewport.add_child(map)
	var player := map.get_node("Player") as CharacterBody3D
	var camera := map.get_node("Camera3D") as Camera3D
	check(map.begin_run(), "正式地图可进入运行态")
	for room in ["Hub", "Relay", "Antechamber", "Boss"]:
		var region = map.get_node("Regions/" + room)
		player.global_position = region.global_position + Vector3.UP * 0.05
		await settle()
		var id: StringName = map.get_current_room_id()
		check(map.progress.get_room_state(id) == map.progress.RoomState.ACTIVE, room + " 实际触发战斗")
		check(is_equal_approx(camera.rotation_degrees.x, -55.0), room + " 固定俯角")
		var bounds: Rect2 = region.get_world_bounds()
		for dimensions in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(720, 1280)]:
			viewport.size = dimensions
			player.global_position = region.global_position + Vector3.UP * 0.05
			await settle()
			var previous := camera.global_position
			player.global_position = Vector3(bounds.position.x + 0.9, 0.05, bounds.end.y - 0.9)
			await settle()
			check(camera.global_position.distance_to(previous) > 1.0, room + " 战斗中镜头跟随玩家")
			check(is_equal_approx(previous.y, camera.global_position.y) and is_equal_approx(camera._distance,15.0), room + " 战斗房边角不拉远")
			for height in [0.1, 1.9]:
				check(fits(camera, player.global_position + Vector3.UP * height), room + " 玩家移至房间边缘仍在画面内")
			if room == "Hub":
				var wall := map.get_node("Regions/Hub/Geometry/Walls/SouthWall1") as StaticBody3D
				check(wall.get_node("CollisionShape3D").disabled == false, "前景墙淡出保留碰撞")
				var faded := false
				for mesh in wall.find_children("*", "MeshInstance3D", true, false):
					faded = faded or (mesh.material_override != null and mesh.material_override.albedo_color.a <= 0.301)
				check(faded, "玩家靠近南墙时淡出墙面")
		if room == "Boss":
			var boss := map.get_node("Boss") as BOSS_SCRIPT
			boss.set_physics_process(false)
			player.global_position = boss.global_position + Vector3(2.5, 0.05, 0)
			await settle()
			for kind in [BOSS_SCRIPT.Attack.SHOCKWAVE, BOSS_SCRIPT.Attack.ENERGY, BOSS_SCRIPT.Attack.COMBO]:
				boss.state = BOSS_SCRIPT.State.CHASE
				check(boss.begin_attack(kind), "真实巨蝎预警启动 %d" % kind)
				for mesh: MeshInstance3D in [boss._disc] + boss._lanes:
					if not mesh.visible:
						continue
					for index in 8:
						var point := mesh.global_transform * mesh.mesh.get_aabb().get_endpoint(index)
						if point.distance_to(player.global_position) < 3.0:
							check(fits(camera, point), "玩家附近的巨蝎预警可见")
				check(fits(camera, boss.global_position + Vector3.UP), "近身巨蝎可见")
				check(is_equal_approx(camera._distance,15.0), "巨蝎预警不拉高镜头")
		var enemies := {"Hub": ["Enemies/Hub1", "Enemies/Hub2","Enemies/Hub3","Enemies/Hub4"],
			"Relay": ["Enemies/Relay1", "Enemies/Relay2","Enemies/Relay3","Enemies/Relay4"],
			"Antechamber": ["Enemies/Antechamber1", "Enemies/Antechamber2", "Enemies/Antechamber3","Enemies/Antechamber4"],
			"Boss": ["Boss"]}
		for path in enemies[room]:
			check(map.get_node(path).take_damage(999), path + " 实际清敌")
		await settle()
		var old_position := camera.global_position
		player.global_position = region.global_position + Vector3(2, 0.05, 2)
		await settle()
		check(not camera.global_position.is_equal_approx(old_position), room + " 清场恢复探索跟随")
		if room == "Relay":
			player.global_position = map.dispatch.nest.global_position+Vector3.BACK
			await settle()
			check(map.dispatch.nest.try_interact(player),"收齐导线")
			check(map.perform_control(&"relay", player) and preload("res://tests/dungeon/dispatch_steps.gd").wire(map), "清场后激活供能")
		if room == "Antechamber":
			check(await preload("res://tests/dungeon/dispatch_steps.gd").authorize(self,map),"核验轨道")
	viewport.queue_free()
	await process_frame
	print("LEVEL02_CAMERA: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func settle() -> void:
	for frame in 20:
		await physics_frame
		await process_frame

func fits(camera: Camera3D, point: Vector3) -> bool:
	if camera.is_position_behind(point):
		return false
	var projection := camera.unproject_position(point) / camera.get_viewport().get_visible_rect().size
	return camera.get_safe_frame().grow(0.001).has_point(projection)

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", message)
