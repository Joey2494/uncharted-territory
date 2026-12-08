extends SceneTree
## 用实际掩体外形和各章敌人的发射入口重现遮挡。

const Layout = preload("res://scenes/dungeon/level05/sunken_city_layout.gd")
const Decor = preload("res://scenes/dungeon/level05/palace_decor.gd")
const Enemy = preload("res://addons/ziyuan_level05/catalog.gd")
const TombEnemy = preload("res://addons/ziyuan_level03/factory.gd")
const Witch = preload("res://addons/ziyuan_level04/witch.gd")
const Player = preload("res://scenes/player/Player.tscn")

var arena := Node3D.new()
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.add_child(arena)
	Decor.banquet_table(arena, Vector3(0, 0, 0), 2.55)
	Decor.altar(arena, Vector3(0, 0, 3), 1.4)
	Layout.solid(arena, Vector3(0, 0.55, -3), Vector3(0.08, 1.1, 1.6), Layout.WALL)
	await fire("lightless_king", "decree", 0.0, true)
	await fire("palace_maid", "wick", 3.0, true)
	await fire("crown_shadow", "shard", 3.0, true)
	await fire("lightless_king", "crown", -3.0, true, -0.45)
	await fire("lightless_king", "decree", -6.0, false)
	await fire("palace_maid", "wick", -6.0, false)
	await fire("sand_king", "飞行沙咒", 3.0, true)
	await fire("sand_king", "飞行沙咒", -6.0, false)
	await fire("witch", "脉冲种子", 0.0, true)
	await fire("witch", "脉冲种子", -6.0, false)
	arena.queue_free()
	await frames(2)
	print("LEVEL05_PROJECTILE_COVER %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func fire(enemy_id: String, attack: String, z: float, blocked: bool, source_x := -3.0) -> void:
	var player := Player.instantiate() as CharacterBody3D
	player.position = Vector3(3, 0.01, z)
	arena.add_child(player)
	player.set_physics_process(false)
	var source: CharacterBody3D
	match enemy_id:
		"sand_king": source = TombEnemy.create(enemy_id, player)
		"witch":
			source = Witch.new()
			source.bind_target(player)
		_: source = Enemy.create(enemy_id, player)
	source.position = Vector3(source_x, 0.01, z)
	arena.add_child(source)
	source.set_encounter_active(true)
	source.set_physics_process(false)
	await frames(3)
	var before: int = player.hp + player.shield
	match enemy_id:
		"sand_king":
			source.begin_attack(1)
			source._begin_strike()
			source._tick_strike(source._duration * 0.35)
		"witch":
			source._mode = Witch.Move.PULSE
			source._begin_strike()
		_: source._fire(attack, Vector3.RIGHT, 0.0)
	await frames(78)
	check((player.hp + player.shield == before) == blocked, "%s z=%.1f 应被阻挡=%s，实损失=%d" % [attack, z, blocked, before - player.hp - player.shield])
	player.queue_free()
	source.queue_free()
	await frames(2)

func frames(count: int) -> void:
	for i in count: await physics_frame

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)
