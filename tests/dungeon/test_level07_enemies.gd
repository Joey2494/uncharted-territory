extends SceneTree
const Catalog = preload("res://addons/ziyuan_level07/catalog.gd")
const Codex = preload("res://data/enemy_codex.gd")
const Encounter = preload("res://addons/ziyuan_level07/encounter.gd")
var failures := 0
var checks := 0
var world := Node3D.new()
var player := Target.new()

class Target extends CharacterBody3D:
	var hp := 100
	var energy := 40.0
	var guarding := false
	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		var shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.height = 1.8
		capsule.radius = 0.4
		shape.shape = capsule
		shape.position.y = 0.9
		add_child(shape)
	func is_dead() -> bool: return hp <= 0
	func take_damage(amount: int) -> bool:
		hp -= amount
		return true
	func take_direct_damage(amount: int, _at: Vector3) -> bool:
		return false if guarding else take_damage(amount)
	func spend_energy(amount: float) -> bool:
		energy -= amount
		return true

func _initialize() -> void: run.call_deferred()

func frames(n := 3) -> void:
	for i in n: await physics_frame
	await process_frame

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func block(at: Vector3, size: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	wall.add_child(shape)
	world.add_child(wall)
	wall.position = at
	return wall

func fresh(id: String, distance := 4.0) -> Node3D:
	for actor in get_nodes_in_group("l7_enemies"): actor.queue_free()
	await frames()
	player.hp = 100
	player.energy = 40
	player.guarding = false
	player.position = Vector3(0, 0, -distance)
	var actor := Catalog.create(id, player)
	world.add_child(actor)
	actor.set_physics_process(false)
	actor.set_encounter_active(true)
	actor._cooldown = 0
	await frames()
	return actor

func release(actor: Node, move: String) -> void:
	check(actor.perform_attack(move), "begin " + move)
	actor._physics_process(actor._remaining)
	check(actor.phase == actor.Phase.ACTIVE, "release " + move)

func run() -> void:
	root.add_child(world)
	world.add_child(player)
	block(Vector3.DOWN * 0.25, Vector3(50, 0.5, 50))
	await frames()

	await combat()
	await moth_counter()
	await lamps()
	world.queue_free()
	await frames()
	print("LEVEL07_ENEMIES_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)

func combat() -> void:
	var scenes := ["FacelessShade","LightDevourer","ShadowElder","Hui"]
	for i in 4:
		var actor: Node = load("res://addons/ziyuan_level07/%s.tscn" % scenes[i]).instantiate()
		world.add_child(actor)
		check(actor.enemy_id == Catalog.IDS[i] and actor.hp == Catalog.ENEMIES[actor.enemy_id].hp, "scene stats " + scenes[i])
		check(not actor.is_encounter_active() and not actor.perform_attack(), "dormant scene")
		actor.queue_free()
	var foe := await fresh("faceless_shade",1.4)
	release(foe,"bite")
	for i in 14: foe._physics_process(0.016)
	check(player.hp == 95, "bite hits once")
	foe = await fresh("faceless_shade",3.1)
	release(foe,"rend")
	for i in 23: foe._physics_process(0.017)
	check(player.hp == 95 and foe.position.z < -1.0, "lunge connects once")
	foe = await fresh("faceless_shade",1.4)
	foe.perform_attack("bite")
	foe._physics_process(0.33)
	player.position = Vector3.RIGHT*1.4
	await frames()
	check(foe._direction.is_equal_approx(Vector3.FORWARD), "windup locks original heading")
	foe._physics_process(0.15)
	foe._physics_process(0.1)
	check(player.hp == 100, "late dodge breaks bite")
	foe = await fresh("light_devourer",5.3)
	check(not foe.perform_attack("eclipse"), "no lamp target")
	release(foe,"dive")
	for i in 34: foe._physics_process(0.017)
	check(player.hp == 95, "fallback dive")
	foe = await fresh("shadow_elder")
	release(foe,"steal")
	await frames(22)
	check(player.hp == 100 and get_nodes_in_group("l7_echoes").size() == 1, "no damage on pull")
	await frames(38)
	check(player.hp == 94, "echo returns for six")
	foe = await fresh("shadow_elder")
	release(foe,"fold")
	check(get_nodes_in_group("l7_stars").size() == 2, "twin curved shots")
	player.position.x = 3
	await frames(50)
	check(player.hp == 100, "evade convergence")
	foe = await fresh("hui",6.5)
	check(not foe.perform_attack("undertow"), "undertow reserved for wounded shell")
	release(foe,"constellation")
	check(get_nodes_in_group("l7_stars").size() == 3, "fan starts with three")
	foe._physics_process(.016)
	check(get_nodes_in_group("l7_stars").size() == 5, "fan of five")
	await frames(54)
	check(player.hp == 93, "center star")
	foe = await fresh("hui",6.5)
	var wall := block(Vector3(0,1,-3),Vector3(14,3,0.55))
	await frames()
	release(foe,"crescent")
	foe._physics_process(0.77)
	check(get_nodes_in_group("l7_stars").size() == 7, "seven successive stars")
	await frames(80)
	check(player.hp == 100 and get_nodes_in_group("l7_stars").is_empty(), "ice blocks the arc")
	wall.queue_free()
	foe.queue_free()
	await frames()

func moth_counter() -> void:
	var room := Encounter.new()
	world.add_child(room)
	var field := room.field
	player.hp = 100
	player.position = Vector3(0,0,0.25)
	room.spawn_roster(player,[{"id":"light_devourer","position":Vector3(-4,0,0.25)}],"counter")
	var actor: Node = room.actors[0]
	actor.set_physics_process(false)
	room.set_encounter_active(true)
	var resolved := []
	actor.attack_resolved.connect(func(_id, move): resolved.append(move))
	actor._physics_process(0.55)
	actor._physics_process(1.36)
	check(field.lit_count() == 2 and actor.take_damage(1), "hit during successful snuff")
	actor._physics_process(0.25)
	check(actor._move == "dive" and actor.lamp_index == -1 and resolved == ["eclipse"], "late hit redirects to player")
	actor.take_damage(1)
	actor._physics_process(0.64)
	check(actor.phase == actor.Phase.WINDUP and actor._remaining >= 0.16 - 0.001, "反扑保留至少 0.8 秒前摇")
	check(actor.telegraph.tracking and not actor.telegraph.marker.visible and not actor.telegraph.zone.visible, "噬光者仍追踪目标，但不显示锁定标记或地面范围")
	actor._physics_process(actor._remaining)
	check(actor.phase == actor.Phase.ACTIVE and field.lit_count() == 2, "follow-up hit cannot reset dive or restore lamp")
	room.set_encounter_active(false)
	field.reset(player,true)
	room.set_encounter_active(true)
	player.position = Vector3(16,0,0.25)
	actor._physics_process(0.55)
	actor.take_damage(1)
	actor.set_physics_process(true)
	await frames(265)
	check(field.lit_count() == 2 and player.hp == 100, "distant attacker cannot pull moth away from lamps forever")
	room.set_encounter_active(false)
	field.reset(player,true)
	player.position = field.anchors[0] + Vector3.RIGHT * 1.1
	actor.position = field.anchors[0] + Vector3.RIGHT * 2.3
	room.set_encounter_active(true)
	await frames(160)
	check(not field.is_lit(0), "moth can skirt a player blocking the way back to the lamp")
	room.clear_encounter()
	room.queue_free()
	await frames()

func lamps() -> void:
	var room := Encounter.new()
	world.add_child(room)
	var field := room.field
	field.set_physics_process(false)
	var rewards := []
	var events := []
	room.reward_requested.connect(func(id, amount): rewards.append([id,amount]))
	room.shell_broken.connect(func(_pos): events.append("truce"))
	room.encounter_cleared.connect(func(): events.append("clear"))
	player.position = Vector3.ZERO
	check(room.spawn_roster(player,[{"id":"light_devourer","position":Vector3(-4,0,0)}],"moth"), "spawn moth")
	var actor: Node = room.actors[0]
	actor.set_physics_process(false)
	room.set_encounter_active(true)
	actor._physics_process(0.55)
	check(actor.lamp_index == 0 and actor._move == "eclipse", "chooses nearest lamp")
	actor._physics_process(1.36)
	check(field.lit_count() == 2 and field.dangerous_at(field.anchors[0]), "snuffed lamp creates pool")
	field._physics_process(10)
	check(not field.relight() and player.hp == 100, "ordinary darkness harmless, no distant relight")
	player.position = field.anchors[0]
	check(field.relight() and field.protected_at(player.position), "rekindle")
	check(room.spawn_roster(player,[{"id":"hui","position":Vector3(0,0,-3)}],"boss"), "spawn boss")
	await frames()
	actor = room.actors[0]
	actor.set_physics_process(false)
	field.active = true
	field.extinguish(0)
	room.set_encounter_active(true)
	check(not actor.is_encounter_active() and not actor._introduced and not actor.visible and actor.collision_layer == 0, "three lamp gate")
	check(field.relight(), "recover before boss")
	check(actor.is_encounter_active() and actor._introduced and actor.visible and actor.collision_layer == 4, "boss appears with third lamp")
	player.position = Vector3.ZERO
	actor.take_damage(999)
	check(actor.hp == 76 and actor.boss_phase == 2 and field.flooding, "overkill cannot skip seizure")
	check(field.states == [field.State.DARK,field.State.DARK,field.State.VEILED], "two dark one veiled")
	check(field.dangerous_at(player.position) and not field.dangerous_at(Vector3(8,0,3)), "wound footprint")
	field._physics_process(4.5)
	check(player.hp == 100, "chest grace")
	field._physics_process(0.01)
	field._physics_process(0.5)
	check(player.hp == 98, "erosion frequency")
	room.set_encounter_active(false)
	field._physics_process(2.0)
	check(not field.veil.take_damage(4) and player.hp == 98, "suspended room")
	room.set_encounter_active(true)
	actor._cooldown = 0
	release(actor,"undertow")
	actor._physics_process(0.56)
	check(get_nodes_in_group("l7_stars").size() == 5, "undertow flanks then fan")
	actor._physics_process(0.66)
	check(get_nodes_in_group("l7_stars").size() == 7, "undertow closes")
	actor.apply_control(4)
	await frames()
	check(get_nodes_in_group("l7_stars").is_empty(), "control cancels star field")
	actor.take_damage(4)
	check(actor.hp == 72, "normal damage during seizure")
	player.position = field.anchors[2] + Vector3.FORWARD*1.5
	check(not field.relight() and field.veil.take_damage(4) and field.relight(), "disperse seal then relight")
	check(field.protected_at(player.position) and not field.dangerous_at(player.position) and rewards.is_empty(), "light protects without reward")
	for i in 2:
		player.position = field.anchors[i]
		check(field.relight(), "restore lamp %d" % i)
	check(not field.dangerous_at(Vector3.ZERO), "three lamps calm tide")
	actor.take_damage(4)
	check(actor.hp == 64, "double shell damage")
	actor.take_damage(999)
	await frames()
	check(events.count("truce") == 1 and events.count("clear") == 1 and not field.active, "shell yields, room clears")
	check(not actor.take_damage(1) and rewards == [["boss:0",300]] and actor.visible, "single reward, Hui remains")
	room.clear_encounter()
	await frames()
	check(field.lit_count() == 3 and not field.active and get_nodes_in_group("l7_veils").is_empty(), "room reset")
