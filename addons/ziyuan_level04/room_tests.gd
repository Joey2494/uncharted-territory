extends SceneTree
const Factory = preload("factory.gd")
const Catalog = preload("room_catalog.gd")
var passed := 0
var failed := 0
var lab: Node
var player: Node
func _initialize() -> void: run.call_deferred()
func frames(n := 3) -> void:
	for i in n: await physics_frame
	await process_frame
func check(ok: bool, message: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print("PASS " if ok else "FAIL ", message)
func fresh(id: String) -> Node:
	lab.encounter.clear_encounter()
	await frames()
	player.global_position = Vector3(-5, 0.05, 4)
	player.hp = 24
	player._invulnerability_remaining = 0
	player._dodge_invulnerability_remaining = 0
	player.clear_room_status()
	var actor := Factory.create(id, player)
	lab.arena.add_child(actor)
	actor.global_position = Vector3(-5, 0.05, -3)
	return actor
func hazards(source: Node) -> Array[Node]:
	var result: Array[Node] = []
	for node in get_nodes_in_group("l4_hazards"):
		if node.get("_source") != null and node._source.get_ref() == source: result.append(node)
	return result
func release(actor: Node) -> void:
	check(actor._attack_phase == 1, actor.enemy_id + " prepares before damage")
	actor._physics_process(actor._attack_remaining)
func recover(actor: Node) -> void:
	if actor._attack_phase == 2: actor._physics_process(actor._attack_remaining)
	if actor._attack_phase == 3: actor._physics_process(actor._attack_remaining)
func finish_flock(actor: Node) -> void:
	actor.set_physics_process(false)
	for i in 2:
		actor._shared_hit_cd = 0
		check(actor.take_damage(999) and actor.flock_stage == i+1 and actor.hp == ceili(actor.max_hp*(0.66 if i==0 else 0.33)), "lethal damage stops at formation %d" % (i+1))
		actor._physics_process(0.49)
		check(actor._stance.visible and actor._attack_phase == 0 and not actor.take_damage(1),"formation announces and holds for 0.5 s")
		actor._physics_process(0.02)
		check(actor._attack_phase == 1 and actor._attack_mode == 1-i and actor._attack_remaining >= 0.5,"formation starts its own windup")
		for frame in 327: actor._physics_process(1.0/60)
		check(actor.stage_elapsed < 6.0 and actor.stage_completed and not actor.take_damage(999),"full attack alone cannot shorten six-second stage")
		for frame in 4: actor._physics_process(1.0/60)
		check(actor.stage_elapsed >= 6.0 and actor.stage_completed and not actor._stage_locked(),"complete cycle and six seconds unlock damage")
	check(actor.take_damage(999) and actor.is_dead(),"both mandatory attacks permit final damage")
func verify_flock_passage_and_hits(flock: Node) -> void:
	var original_position: Vector3 = player.global_position
	flock._update_flock(0.0)
	await frames()
	for i in flock._bird_boxes.size():
		var bird: CharacterBody3D = flock._bird_boxes[i]
		var start := bird.global_position + Vector3(0,0,1.4)
		player.global_position = start
		var collision = player.move_and_collide(Vector3(0,0,-2.8))
		check(collision == null and player.global_position.distance_to(start+Vector3(0,0,-2.8)) < 0.01, "player walks through bird %d without physical blocking" % i)
	# 把七个代理聚到同一位置，验证重叠时不挤人，真实近战仍只扣一次共享生命。
	var target := Vector3(-5,0.05,-3)
	for bird in flock._bird_boxes: bird.global_position = target
	player.global_position = target
	check(player.move_and_collide(Vector3.RIGHT*0.5) == null and player.global_position.distance_to(target+Vector3.RIGHT*0.5) < 0.01, "player can move out of an overlapping gathered flock")
	player.global_position = target+Vector3(0,0,1.4)
	player.visuals.rotation.y = 0.0
	var melee: Node3D = player.get_node("MeleeAttack")
	melee.global_rotation = Vector3.ZERO
	flock._shared_hit_cd = 0.0
	var before: int = flock.hp
	check(melee.try_melee_attack(), "real melee starts beside nonblocking birds")
	await frames(30)
	check(flock.hp == before-player.get_attack_damage(melee.attack_damage), "real melee still hits gathered proxies and damages shared health once")
	# 玩家与鸟的身体忽略关系不能传给独立弹丸；实际移动弹丸仍须命中代理。
	flock._shared_hit_cd = 0.0
	before = flock.hp
	var bolt = preload("res://scenes/skills/EnergyBolt.tscn").instantiate()
	lab.arena.add_child(bolt)
	bolt.global_position = player.global_position+Vector3.UP
	var impacts: Array[Node] = []
	bolt.impacted.connect(func(collider: Node): impacts.append(collider))
	bolt.launch(Vector3.FORWARD,2,18.0,5.0,player)
	await frames(15)
	check(impacts.size() == 1 and flock._bird_boxes.has(impacts[0]) and flock.hp == before-2, "real projectile collides with a bird and forwards damage once")
	player.global_position = original_position
	flock._update_flock(0.0)
func run() -> void:
	change_scene_to_file("res://addons/ziyuan_level04/FourRooms.tscn")
	for i in 8: await process_frame
	lab = current_scene
	player = lab.player
	player.set_physics_process(false)
	check(Catalog.ROOMS.size() == 4, "four room definitions exist")
	for id in ["dawn_shade", "sun_puppet", "iron_thistle", "raven_roost"]:
		var actor := await fresh(id)
		check(actor.is_required_enemy() and not actor.is_boss() and not actor.is_encounter_active(), id + " starts dormant and counts as normal enemy")
		check(not actor.take_damage(1) and not actor.bind_target(null), id + " rejects dormant damage and invalid target")
		actor.set_encounter_active(true)
		actor.set_physics_process(false)
		check(actor.has_signal("enemy_died") and actor.has_signal("reward_requested") and actor.has_signal("hp_changed"), id + " exposes integration signals")
		var bar: Node = actor.get_node("HealthLabel")
		check(bar._current == actor.hp and bar._maximum == actor.max_hp, id + " binds HP readout")
		bar._process(0.0)
		check(bar._bar.visible, id + " shows an overhead bar while active and in view")
		actor.take_damage(1)
		check(bar._current == actor.hp, id + " updates bar immediately on damage")
		actor._clear_owned()
		check(actor.perform_attack() and actor._attack_phase == 1, id + " enters windup")
		check(not actor.perform_attack(), id + " rejects overlapping attacks")
		actor.apply_control(0.4)
		actor._physics_process(0.4)
		check(actor._attack_phase == 3 and hazards(actor).is_empty() and actor._dive_age < 0, id + " control cancels pending damage")
		actor._physics_process(actor._attack_remaining)
		check(actor._attack_phase == 0, id + " completes recovery after control")
		actor.set_encounter_active(false)
		bar._process(0.0)
		check(not bar._bar.visible, id + " hides bar when encounter stops")
		actor.queue_free()
	await frames()
	var shade := await fresh("dawn_shade")
	shade.set_encounter_active(true)
	shade.set_physics_process(false)
	var reward: Array[int] = []
	var deaths: Array[Node] = []
	shade.reward_requested.connect(func(_id: String, coins: int): reward.append(coins))
	shade.enemy_died.connect(func(enemy: Node3D): deaths.append(enemy))
	check(shade.take_damage(1) and shade._echoes.size() == 2, "shade splits two decoys on nonlethal hit")
	check(shade.max_hp == Catalog.ENEMIES.dawn_shade.hp + 3 and shade.hp == shade.max_hp - 1, "split preserves real body damage")
	var echo: Node = shade._echoes[0].get_ref()
	check(echo.is_decoy() and not echo.is_required_enemy() and echo.definition.gold == 0, "decoy has no room or reward responsibility")
	check(shade._visual.get_child_count() == echo._visual.get_child_count(), "decoy uses the same visual structure")
	check(echo._health._current == shade.hp and echo._health._maximum == shade.max_hp, "decoy mirrors HP presentation without exposing the real shade")
	shade.take_damage(1)
	check(shade._echoes.size() == 2, "repeated hits cannot grow unbounded decoys")
	echo.take_damage(1)
	check(echo.is_dead() and reward.is_empty(), "one hit dissolves echo without reward")
	shade.global_position = Vector3(-5, 0.05, 1)
	shade.perform_attack()
	release(shade)
	check(player.blind_remaining > 0 and player.blind_remaining <= 1.2, "morning blind applies bounded duration")
	player._physics_process(1.3)
	player.set_physics_process(false)
	check(player.blind_remaining == 0, "morning blind recovers naturally")
	shade.global_position = Vector3(0, 0.05, -3)
	player.global_position = Vector3(0, 0.05, 3)
	recover(shade)
	shade.perform_attack()
	release(shade)
	check(player.blind_remaining == 0, "central solid pillar blocks morning blind")
	shade.take_damage(999)
	check(reward == [18] and deaths.size() == 1 and not shade.take_damage(999), "shade death and reward emit once")
	await frames(20)
	check(get_nodes_in_group("l4_enemies").filter(func(node): return node.get("enemy_id") == "dawn_echo").is_empty(), "real shade death cleans all surviving echoes")
	var puppet := await fresh("sun_puppet")
	puppet.set_encounter_active(true)
	puppet.set_physics_process(false)
	puppet.perform_attack()
	check(hazards(puppet).is_empty(), "puppet creates no damage during windup")
	release(puppet)
	check(hazards(puppet).size() == 1 and hazards(puppet)[0].kind == "heat", "puppet emits a heat wave after windup")
	var heat: Node = hazards(puppet)[0]
	heat.set_physics_process(false)
	player.global_position = Vector3(-5, 0.05, 0)
	player.hp = 24
	player._invulnerability_remaining = 0
	heat._physics_process(0.7)
	check(player.hp == 21, "heat wave crossing applies three damage")
	player._invulnerability_remaining = 0
	heat._physics_process(0.05)
	check(player.hp == 21, "one wave cannot hit twice")
	puppet.global_position = Vector3(0, 0.05, -3)
	player.global_position = Vector3(0, 0.05, 3)
	recover(puppet)
	puppet.perform_attack()
	release(puppet)
	var blocked_heat: Node = hazards(puppet).back()
	blocked_heat.set_physics_process(false)
	blocked_heat._physics_process(1.3)
	check(player.hp == 21, "central solid pillar blocks heat damage")
	puppet.set_encounter_active(false)
	await frames()
	check(hazards(puppet).is_empty(), "stop removes puppet owned hazards")
	puppet.queue_free()
	var thistle := await fresh("iron_thistle")
	thistle.set_encounter_active(true)
	thistle.set_physics_process(false)
	check(thistle.definition.speed == 0 and thistle.collision_mask == 3, "thistle is rooted and physically blocks player")
	thistle.perform_attack()
	check(thistle._lock.visible and thistle._attack_remaining >= 0.8 and thistle._zones.size() == 7, "target marker and seven warning rays precede the lock by 0.8 seconds")
	thistle.global_position = Vector3(0,0.05,-3)
	player.global_position = Vector3(0,0.05,3)
	thistle._physics_process(0.25)
	check(thistle._lock_lost and thistle._lock.text == "丢失目标" and thistle._zones.all(func(z): return not z.visible),"a pillar severs the lock and removes every ray")
	thistle.global_position = Vector3(-5,0.05,-3)
	player.global_position = Vector3(-5,0.05,4)
	release(thistle)
	check(not thistle._lock.visible and hazards(thistle).is_empty(),"lost lock cannot re-acquire during the same cast")
	thistle.set_encounter_active(false)
	thistle.set_encounter_active(true)
	thistle.perform_attack()
	release(thistle)
	check(hazards(thistle).size() == 7, "thistle directly fires seven solid needles")
	await frames(65)
	check(player.hp == 22, "solid needle actually collides with the shared player")
	thistle._clear_owned()
	await frames()
	thistle.global_position = Vector3(-5, 0.05, -3)
	check(is_equal_approx(thistle._attack_remaining,0.2),"first two tenths elapse before ground warning")
	thistle._physics_process(0.2)
	check(thistle._attack_mode == 0 and is_equal_approx(thistle._attack_remaining,0.7) and thistle._spike_sites.size() == 6,"six ground warnings last 0.7 seconds")
	check(not thistle.perform_attack() and hazards(thistle).is_empty(),"ground telegraphs cannot hurt or launch a third attack")
	release(thistle)
	check(hazards(thistle).size() == 6, "0.9 seconds after needles all six clumps become active")
	var thorn: Node = hazards(thistle)[0]
	thorn.set_physics_process(false)
	player.global_position = thorn.global_position
	player.hp = 24
	player._invulnerability_remaining = 0
	thorn._physics_process(0.2)
	check(player.hp == 22, "active thorn clump hurts on contact")
	thistle._physics_process(thistle._attack_remaining)
	check(thistle._attack_phase == 3 and is_equal_approx(thistle._attack_remaining,1.2),"second attack opens a fixed 1.2 second recovery")
	thistle._physics_process(1.19)
	check(thistle.velocity.x == 0 and thistle.velocity.z == 0 and not thistle.perform_attack(),"rooted thistle cannot counter during recovery")
	thistle.take_damage(999)
	await frames()
	check(hazards(thistle).is_empty(), "thistle death removes owned needles and thorn clumps")
	var flock := await fresh("raven_roost")
	flock.set_encounter_active(true)
	flock.set_physics_process(false)
	check(flock._bird_boxes.size() == 7 and flock.collision_layer == 0, "flock has seven hittable birds and no invisible center hitbox")
	check(flock._bird_boxes[0].take_damage(1) and flock.hp == flock.max_hp - 1 and flock.max_hp > 24, "hitting one bird damages shared flock health")
	check(not flock._bird_boxes[1].take_damage(1) and flock.hp == flock.max_hp - 1 and flock.max_hp > 24, "same swing on multiple birds does not multiply damage")
	await verify_flock_passage_and_hits(flock)
	flock.perform_attack()
	release(flock)
	check(flock._cycle == 1 and flock._dive_age == 0, "flock opens with scattered ambush")
	flock._update_flock(0.4)
	var spread: float = flock._visual.birds[0].global_position.distance_to(flock._visual.birds[3].global_position)
	flock._update_flock(1.4)
	recover(flock)
	flock.perform_attack()
	release(flock)
	flock._update_flock(0.4)
	check(flock._cycle == 2 and flock._visual.birds[0].global_position.distance_to(flock._visual.birds[3].global_position) < spread, "second flock attack gathers birds tightly")
	player.hp = 24
	player._invulnerability_remaining = 0
	flock._update_flock(0.5)
	check(player.hp == 21, "gathered flock swept contact deals damage once through player protection")
	player._invulnerability_remaining = 0
	flock._update_flock(0.15)
	check(player.hp == 21, "same flock attack cannot damage again after player invulnerability expires")
	finish_flock(flock)
	check(flock._bird_boxes.all(func(node): return node.is_dead()), "all bird proxies become dead with the shared actor")
	await frames(20)
	# 连续四房、单次清场、暂停和重试。
	for index in 4:
		lab.load_wave(index)
		await frames()
		check(lab.wave == index and lab.encounter.living_count() == Catalog.ROOMS[index].spawns.size(), "room %d loads configured actors" % (index + 1))
		var actor: Node = lab.encounter.actors[0]
		paused = true
		var clock: float = actor._clock
		await create_timer(0.06).timeout
		check(actor._clock == clock, "room %d pause freezes actors" % (index + 1))
		paused = false
		for enemy in lab.encounter.actors:
			enemy._shared_hit_cd = 0
			if enemy.enemy_id == "raven_roost": finish_flock(enemy)
			else: enemy.take_damage(999)
		await frames()
		check(lab._ended and lab.encounter.living_count() == 0, "room %d clears with only required actors" % (index + 1))
		if index < 3:
			lab._advance_room()
			check(lab.wave == index + 1, "cleared room advances on explicit action")
	lab.load_wave(0)
	await frames()
	check(not lab._ended and lab.encounter.living_count() == 2 and player.blind_remaining == 0, "retry restores room and clears blindness")
	player.set_physics_process(false)
	player.take_damage(999)
	await frames(40)
	lab.load_wave(3)
	for i in 8: await process_frame
	lab = current_scene
	player = lab.player
	check(not player.is_dead() and lab.wave == 3 and lab.encounter.living_count() == 1, "retry after player death reloads requested fourth room")
	lab.encounter.clear_encounter()
	await frames()
	var adapter := preload("room_encounter.gd").new()
	lab.arena.add_child(adapter)
	var spots: Array[Vector3] = [Vector3(50, 0.05, 40)]
	check(not adapter.spawn_at_positions(player, 4, "invalid", spots, Vector3.ZERO), "adapter rejects out of range room index")
	check(adapter.spawn_at_positions(player, 2, "translated:room3", spots, Vector3(50, 0, 40)), "ordinary room adapter accepts translated arena")
	var translated: Node = adapter.actors[0]
	check(translated.global_position == spots[0] and translated._clamp(Vector3(100, 0, 100)) == Vector3(61.5, 0.05, 49.5), "translated bounds and spawn positions stay in the room")
	adapter.clear_encounter()
	adapter.queue_free()
	await frames()
	print("LEVEL04_FOUR_ROOMS_TEST_RESULT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)
