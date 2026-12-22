extends SceneTree
## 城堡静态物件实际阻挡移动与平射，地毯和房门保留通行。
const MAP = preload("res://scenes/dungeon/DungeonTest.tscn")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var map := MAP.instantiate()
	root.add_child(map)
	map.set_physics_process(false)
	var player: CharacterBody3D = map.get_node("Player")
	player.set_physics_process(false)
	await physics_frame
	await physics_frame
	var entrance: Node3D = map.get_node("Regions/EntranceHall")
	probe(player, entrance.to_global(Vector3(-7.7,0,5.9)), Vector3.RIGHT, 1.00, "入口骑士像")
	probe(player, entrance.to_global(Vector3(-8.3,0,-6.7)), Vector3.LEFT, 0.35, "入口木箱")
	probe(player, entrance.to_global(Vector3(8.5,0,-6)), Vector3.RIGHT, 0.35, "入口木桶")
	probe(player, entrance.to_global(Vector3(-9.15,0,0.3)), Vector3.LEFT, 0.43, "入口长椅")
	var crossroads: Node3D = map.get_node("Regions/Crossroads")
	probe(player, crossroads.to_global(Vector3(4,0,5.2)), Vector3.RIGHT, 0.22, "第十二岗灯")
	probe(player,map.watch.seal.global_position,Vector3.FORWARD,0.80,"铜锁铁匣")
	probe(player,map.watch.names.global_position,Vector3.FORWARD,0.80,"值房铭牌墙")
	var supply: Node3D = map.get_node("Regions/SupplyChamber")
	probe(player, supply.to_global(Vector3(-5.4,0,3.9)), Vector3.LEFT, 0.92, "补给房石台")
	var boss: Node3D = map.get_node("Regions/BossArena")
	probe(player, boss.to_global(Vector3(-11.6,0,7.8)), Vector3.LEFT, 1.0, "首领房骑士像")
	player.global_position = entrance.to_global(Vector3(0,0.05,6.8))
	check(player.move_and_collide(Vector3.FORWARD*3) == null, "入口地毯可走")
	player.global_position = entrance.to_global(Vector3(0,0.05,6))
	check(player.move_and_collide(Vector3.BACK*4) == null, "入口平台门洞保持开放")
	map.queue_free()
	await process_frame
	root.get_node("MusicManager").stop_music()
	print("CASTLE_FIXTURES: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func probe(player: CharacterBody3D, center: Vector3, direction: Vector3, height: float, label: String) -> void:
	player.global_position = center-direction*1.5+Vector3.UP*0.05
	var hit := player.move_and_collide(direction*2.3)
	check(hit != null and (player.global_position-center).dot(direction) < -0.32, label+" 实体挡在模型前缘")
	var at := center+Vector3.UP*height
	var ray := PhysicsRayQueryParameters3D.create(at-direction,at+direction,1)
	var result := player.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not result.is_empty() and (result.position-at).dot(direction) < 0.05, label+" 平射命中模型")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", message)
