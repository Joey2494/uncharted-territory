extends SceneTree
## 在正式第三关分别运行程序化建图及 PackedScene 缓存命中，检查可见实体及通道。
const SCENE = preload("res://scenes/dungeon/level03/Level03Campaign.tscn")
const Cache = preload("res://scripts/rendering/static_art_cache.gd")
const Library = preload("res://scripts/rendering/static_art_library.gd")
const Art = preload("res://scenes/dungeon/level03/tomb_geometry.gd")
var failures := 0
var checks := 0
var mode := "procedural"

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var tag := str(OS.get_process_id())
	preload("res://scripts/integration/player_profile.gd").override_path = "user://tomb-solids-profile-"+tag+".cfg"
	preload("res://scripts/integration/campaign_progress.gd").override_path = "user://tomb-solids-progress-"+tag+".cfg"
	# 从本次实际生成的静态艺术建立内存缓存，未安装可选 .res 的检出也能测到两条路径。
	Cache.capturing = true
	await exercise_level()
	Cache.capturing = false
	var library := Library.new()
	library.family = "tomb"
	library.engine_version = Engine.get_version_info().string
	library.scenes = Cache.captured.tomb.scenes
	library.random_states = Cache.captured.tomb.states
	library.materials = {"stone":Art.stone, "sand":Art.sand, "shadow":Art.shadow, "pigment":Art.pigment,
		"bronze":Art.bronze, "linen":Art.linen, "flame":Art.flame}
	Cache.prepared.tomb = library
	mode = "cached"
	await exercise_level()
	check(Cache.hits >= library.scenes.size() and Cache.misses == 0, "全部静态构件均从缓存加载")
	Cache.captured.clear()
	root.get_node("MusicManager").stop_music()
	print("TOMB_SOLIDS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func exercise_level() -> void:
	var level: Node3D = SCENE.instantiate()
	root.add_child(level)
	level.begin_run()
	level.set_physics_process(false)
	var player: CharacterBody3D = level.get_node("Player")
	player.set_physics_process(false)
	# 守卫每帧最多三个，需等所有房间的名单准备完毕再测出生点。
	for i in 9: await process_frame
	await physics_frame
	var space := level.get_world_3d().direct_space_state
	var enemies := level.get_node("Enemies")
	check(enemies.get_child_count() == 8, "五间战斗房均完成原始八名守卫准备")
	for enemy in enemies.get_children():
		var shapes := enemy.find_children("*","CollisionShape3D",true,false)
		check(not shapes.is_empty(),"守卫具有碰撞形状 "+str(enemy.name))
		for collider: CollisionShape3D in shapes:
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = collider.shape
			query.transform = collider.global_transform
			query.collision_mask = 1
			check(space.intersect_shape(query).is_empty(),"守卫出生点不与掩体重叠 "+str(enemy.name))
	# C 北门的门柱比旧围栏向房内凸出 0.535 米。只检查“撞到了”会把旧墙误判为成功。
	player.global_position = Vector3(-28.02, 0.05, -4.8)
	var hit := player.move_and_collide(Vector3.FORWARD * 4.0)
	check(hit != null and absf(player.global_position.z - (-5.925)) < 0.10, "C 门柱可见前缘挡住玩家，实际 z=%.3f" % player.global_position.z)
	check(ray(space, Vector3(-25, 4.70, -5), Vector3(-25, 4.70, -9)), "C 门拱顶部阻挡高位射线")
	check(not ray(space, Vector3(-25, 2.6, -5), Vector3(-25, 2.6, -9)), "C 开放门拱下方保留净空")
	check(ray(space, Vector3(-54, 3, 2), Vector3(-59, 3, 2)), "D 西侧砂岩墙的上半段有实体")
	check(not ray(space, Vector3(-54, 5.6, 2), Vector3(-59, 5.6, 2)), "高于 D 墙顶可通过")
	player.global_position = Vector3(-29.75, 0.05, -4.8)
	hit = player.move_and_collide(Vector3.FORWARD * 4.0)
	check(hit != null and hit.get_collider().name == &"StoneBody" and hit.get_collider().get_parent().name == &"BurialSarcophagus" and absf(player.global_position.z + 8.15) < 0.10, "C 陪葬石棺凸出墙面的边缘挡住玩家，实际 z=%.3f" % player.global_position.z)
	# 房间掩体须覆盖平射高度，顶部上方及侧路仍然畅通。
	for pos: Vector3 in [Vector3(-29.5, 0, 4.2), Vector3(23.4, 0, -4.2), Vector3(29.4, 0, 4.1)]:
		check(ray(space, pos + Vector3(-1.6, 1.25, 0), pos + Vector3(1.6, 1.25, 0)), "岛状掩体阻挡 1.25 米平射 "+str(pos))
		check(not ray(space, pos + Vector3(-1.6, 1.55, 0), pos + Vector3(1.6, 1.55, 0)), "掩体上方开放 "+str(pos))
		player.global_position = pos + Vector3(-2, 0.05, 0)
		check(player.move_and_collide(Vector3.RIGHT * 4) != null, "真实玩家无法穿过掩体 "+str(pos))
		player.global_position = pos + Vector3(-1.6, 0.05, 1.8)
		check(player.move_and_collide(Vector3.RIGHT * 3.2) == null, "真实玩家可绕行掩体 "+str(pos))
	for station: Node3D in level.get_node("Stations").get_children():
		player.global_position = station.global_position + Vector3(0, 0.05, 1.5)
		if station.action in [&"well", &"badge"]:
			# 井壁与工牌依附于既有场景，剧情未推进前没有独立台体。
			check(not station.has_node("Body") and not station.can_interact(player),"机关未激活前无额外障碍或提示 "+str(station.name))
			check(station.is_in_group("combat_story_interaction") == (station.action == &"badge"),"只有交还工牌允许战中使用 "+str(station.name))
			continue
		hit = player.move_and_collide(Vector3.FORWARD * 3)
		check(hit != null and hit.get_collider() == station.get_node("Body"), "台体自身阻止玩家穿越 "+str(station.name))
		check(station.can_interact(player), "台前接触位置可用 E 交互 "+str(station.name))
	player.global_position = Vector3(-25, 0.05, -5)
	check(player.move_and_collide(Vector3.FORWARD * 4) == null, "实际玩家可从 C 中线穿过已开门洞")
	player.global_position = Vector3(0, 0.05, -15.4)
	check(player.move_and_collide(Vector3.LEFT * 5.2) == null, "G 南墙与 BG 侧壁之间仍可步行抵达战前符文")
	var legacy_visible := 0
	for mesh: MultiMeshInstance3D in level.find_children("FirstLevelStone*", "MultiMeshInstance3D", true, false):
		if mesh.is_visible_in_tree(): legacy_visible += 1
	check(legacy_visible == 0, "已换皮地板、墙和台体隐藏底层旧模型，仍显示 %d 批" % legacy_visible)
	level.queue_free()
	await process_frame
	await process_frame

func ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	return not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", mode, " ", message)
