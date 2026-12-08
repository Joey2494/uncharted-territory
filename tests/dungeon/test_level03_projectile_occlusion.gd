extends SceneTree
## 在第三关 E 房实体布局中实射，检查有掩体、侧面绕开和贴墙发射三种情况。
const Layout = preload("res://scenes/dungeon/level03/tomb_layout.gd")
const Player = preload("res://scenes/player/Player.tscn")
const Factory = preload("res://addons/ziyuan_level03/factory.gd")
const COVER_Z := -1.5
const CLEAR_Z := -4.25
var world := Node3D.new()
var failures := 0
var checks := 0

func _initialize() -> void: run.call_deferred()

func frames(count: int) -> void:
	for i in count: await physics_frame

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", message)

func player_at(id: String, point: Vector3) -> CharacterBody3D:
	var player := Player.instantiate()
	player.character_id = id
	player.position = point
	world.add_child(player)
	player.set_physics_process(false)
	return player

func enemy_at(id: String, point: Vector3, target: CharacterBody3D) -> CharacterBody3D:
	var enemy := Factory.create(id, target)
	enemy.position = point
	world.add_child(enemy)
	enemy.set_encounter_active(true)
	enemy.set_physics_process(false)
	return enemy

func player_shot(id: String, z: float, blocked: bool) -> void:
	var player := player_at(id, Vector3(20.4, 0.02, z))
	var target := enemy_at("bone_axe", Vector3(26.4, 0.02, z), player)
	player.visuals.rotation.y = -PI / 2
	var weapons := player.get_node("WeaponLoadout")
	await frames(2)
	check(weapons.try_switch(), id + " switched to the secondary weapon")
	await frames(14)
	var before: int = target.hp
	var hits: Array[Node] = []
	weapons.fired.connect(func(shot: Node3D) -> void:
		shot.impacted.connect(func(body: Node) -> void: hits.append(body)))
	check(weapons.try_attack(), id + " fired " + weapons.current().name)
	await frames(35)
	var struck_expected_body := hits.size() == 1 and (hits[0] is StaticBody3D if blocked else hits[0] == target)
	check(struck_expected_body, "%s first impact at z=%s" % [weapons.current().name, z])
	check((target.hp == before) == blocked, "%s at z=%s, expected blocked=%s" % [weapons.current().name, z, blocked])
	player.queue_free()
	target.queue_free()
	await frames(2)

func enemy_shot(id: String, origin_x: float, z: float, blocked: bool) -> void:
	var player := player_at("knight", Vector3(26.4, 0.02, z))
	var enemy := enemy_at(id, Vector3(origin_x, 0.02, z), player)
	await frames(2)
	var before: int = player.hp + player.shield
	check(enemy.begin_attack(1), id + " began its ranged attack")
	enemy._begin_strike()
	enemy._tick_strike(enemy._duration * 0.35)
	await frames(55)
	check((player.hp + player.shield == before) == blocked, "%s at x=%s z=%s, expected blocked=%s" % [id, origin_x, z, blocked])
	enemy.set_encounter_active(false)
	player.queue_free()
	enemy.queue_free()
	await frames(2)

func run() -> void:
	root.add_child(world)
	var layout := Layout.new()
	var rooms := Node3D.new()
	world.add_child(rooms)
	world.add_child(layout)
	layout.build(rooms)
	for id in ["lan", "astra"]:
		await player_shot(id, COVER_Z, true)
		await player_shot(id, CLEAR_Z, false)
	for id in ["bone_spike", "sand_king"]:
		await enemy_shot(id, 20.4, COVER_Z, true)
		await enemy_shot(id, 20.4, CLEAR_Z, false)
	# 敌人贴住薄墙时，出生偏移可越过墙心，弹丸的球体应仍与墙接触并被拦下。
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.04, 2.0, 2.0)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(22, 1, CLEAR_Z)
	world.add_child(wall)
	await enemy_shot("bone_spike", 21.52, CLEAR_Z, true)
	await enemy_shot("sand_king", 21.18, CLEAR_Z, true)
	world.queue_free()
	await frames(2)
	print("LEVEL03_PROJECTILE_OCCLUSION: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
