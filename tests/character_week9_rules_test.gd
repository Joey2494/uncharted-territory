extends SceneTree
## Regression for docs/character-week9.md and the week9 change record.
const PLAYER = preload("res://scenes/player/Player.tscn")
const ENEMY = preload("res://scenes/enemies/MeleeEnemy.tscn")
var passed := 0
var failed := 0
var stage: Node3D

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if ok: passed += 1
	else:
		failed += 1
		print("FAIL: ", message)

func frames(count: int = 2) -> void:
	for i in count: await physics_frame

func player(id: String) -> CharacterBody3D:
	var actor := PLAYER.instantiate() as CharacterBody3D
	actor.character_id = id
	stage.add_child(actor)
	actor.set_physics_process(false)
	actor.get_node("CharacterAbility").set_physics_process(false)
	actor.get_node("EnergyShock").set_physics_process(false)
	actor.get_node("MeleeAttack").set_physics_process(false)
	return actor

func victim(actor: CharacterBody3D, room: String, summoned: bool = false) -> CharacterBody3D:
	var enemy := ENEMY.instantiate() as CharacterBody3D
	stage.add_child(enemy)
	enemy.position = actor.position + Vector3(0, 0, -1.5)
	enemy.set_physics_process(false)
	enemy.get_node("MeleeAttack").attack_enabled = false
	enemy.set_meta("combat_room_key", room)
	enemy.set_meta("is_summoned", summoned)
	return enemy

func kill_with_j(actor: CharacterBody3D, enemy: CharacterBody3D) -> void:
	enemy.hp = 1
	var attack := actor.get_node("MeleeAttack")
	actor.get_node("WeaponLoadout")._physics_process(1.5)
	attack._cooldown_remaining = 0.0
	check(attack.try_attack(), "J starts for killing blow")
	attack._physics_process(0.21)
	attack.cancel_attack()

func run() -> void:
	stage = Node3D.new()
	root.add_child(stage)
	for id in ["knight", "lan", "iron", "astra"]:
		var caster := player(id)
		var gear := caster.get_node("WeaponLoadout")
		check(not caster.get_node("EnergyShock").try_cast(), id+" 装备系统接管旧施法入口")
		check(gear.try_switch(), id+" 切换副武器")
		gear._physics_process(0.25)
		var cost: float = {"knight":5.0,"lan":0.0,"iron":5.0,"astra":3.0}[id]
		check(gear.cost() == cost, id+" 副武器实际消耗")
		if cost > 0:
			caster.energy = cost-0.01
			check(not gear.try_attack() and is_equal_approx(caster.energy,cost-0.01) and gear.slots[1].cooldown == 0, id+" 法力不足无扣费与冷却")
		caster.energy = cost
		check(gear.try_attack() and caster.energy == 0, id+" 临界法力可攻击")
		caster.energy = cost+0.5
		check(not gear.try_attack() and caster.energy == cost+0.5, id+" 冷却不重复扣费")
		gear._physics_process(2.0)
		check(gear.try_attack() and caster.energy == 0.5, id+" 保留小数法力")
		caster.free()
	var knight := player("knight")
	var ability := knight.get_node("CharacterAbility")
	var kit := knight.get_node("WeaponLoadout")
	check(knight.hp == 10 and knight.shield == 2 and knight.energy == 50.0, "Knight resources")
	check(not ability.try_activate() and ability.cooldown_remaining == 0.0, "full energy supply rejected without cooldown")
	knight.energy = 43.5
	check(kit.try_attack(), "Knight J starts")
	check(not ability.try_activate(), "近战出手不可提前插入补给")
	knight.get_node("MeleeAttack").cancel_attack()
	check(ability.try_activate() and knight.energy == 50.0, "supply clamps to cap")
	check(ability.cooldown_remaining == 12.0 and not ability.try_activate(), "L starts 12 second cooldown")
	knight.energy = 25.0
	check(kit.try_switch(), "Knight equips rune wand")
	kit._physics_process(0.25)
	check(kit.try_attack(), "Knight spell succeeds")
	ability.cooldown_remaining = 0.0
	check(not ability.try_activate() and kit.slots[1].cooldown > 0, "法杖出手期间不可用 L 取消动作")
	kit._physics_process(0.20)
	var spell_cd: float = kit.slots[1].cooldown
	check(ability.try_activate() and knight.energy == 30.0 and kit.slots[1].cooldown == spell_cd, "补给恢复十点法力，保留武器冷却")
	knight.energy = 10.0
	knight._physics_process(0.5)
	check(knight.energy == 10.0, "idle time does not regenerate energy")
	knight._physics_process(1.0)
	check(knight.energy == 10.0, "energy stays spent after a longer idle interval")
	knight.shield = 1
	knight.hp = 3
	knight.heal(99)
	check(knight.hp == 10 and knight.shield == 1 and knight.energy == 10.0, "healing changes health only")
	knight.queue_free()
	await frames()

	var lan := player("lan")
	ability = lan.get_node("CharacterAbility")
	kit = lan.get_node("WeaponLoadout")
	check(lan.walk_speed == 5.2 and lan.move_speed == 8.5, "Lan movement stats")
	ability._physics_process(1.49)
	check(ability.prepared_remaining == 0.0, "preparation not early")
	check(kit.try_attack(), "J resets preparation")
	ability._physics_process(0.02)
	check(ability.prepared_remaining == 0.0, "J interrupts unfinished preparation")
	ability._physics_process(1.48)
	kit._physics_process(1.50)
	check(ability.prepared_remaining == 5.0, "idle unlocks one prepared shot")
	check(kit.try_attack() and ability.prepared_remaining == 5.0, "主武器保留副武器整备")
	kit._physics_process(0.5)
	check(kit.try_switch(), "切换卡宾枪")
	kit._physics_process(0.25)
	lan.energy = 0.0
	kit.slots[1].ammo = 0
	check(not kit.try_attack() and ability.prepared_remaining == 5.0, "空匣保留整备")
	kit.slots[1].ammo = 6
	var shots: Array = []
	kit.fired.connect(func(bolt: Node3D) -> void: shots.append(bolt))
	check(kit.try_attack() and shots.size() == 1 and shots[0]._damage == 3 and kit.slots[1].ammo == 5 and lan.energy == 0 and ability.prepared_remaining == 0, "整备伤害加一，仅扣一发弹药")
	kit._physics_process(0.2)
	var cd: float = kit.slots[1].cooldown
	check(ability.try_activate() and kit.slots[1].cooldown == cd, "focus does not reset current cooldown")
	kit._physics_process(cd)
	check(kit.try_attack() and is_equal_approx(kit.slots[1].cooldown,0.8/1.5), "专注射速乘以 1.5")
	check(not ability.try_activate(), "focus cannot refresh itself")
	ability._on_dodge()
	check(ability.remaining == 4.0, "dodge preserves focus")
	ability._physics_process(4.0)
	check(ability.cooldown_remaining == 10.0, "focus cooldown starts on end")
	check(ability.prepared_remaining == 0.0, "preparation minimum six second interval")
	ability._physics_process(2.0)
	check(ability.prepared_remaining == 5.0, "preparation returns after six seconds")
	ability._physics_process(5.0)
	check(ability.prepared_remaining == 0.0, "preparation expires after five seconds")
	lan.queue_free()
	await frames()

	var iron := player("iron")
	ability = iron.get_node("CharacterAbility")
	check(ability.try_activate(), "Iron guard starts")
	ability._physics_process(0.4)
	check(ability.block_direct_hit(iron.position + Vector3.FORWARD, "attack1") and ability.precise, "precise guard includes first 0.4 seconds")
	ability.block_direct_hit(iron.position + Vector3.FORWARD, "attack1")
	check(ability.blocked_hits == 1, "same attack counted once")
	check(not ability.block_direct_hit(iron.position + Vector3.BACK, "back"), "rear cannot block")
	check(iron.shield == 2, "blocking does not spend shield")
	ability._finish_guard(true)
	check(ability.cooldown_remaining == 8.0, "counter cooldown eight seconds")
	ability.cooldown_remaining = 0.0
	ability.try_activate()
	ability._physics_process(0.61)
	ability.block_direct_hit(iron.position + Vector3.FORWARD, "late")
	check(not ability.precise, "late block not precise")
	ability._on_dodge()
	check(not ability.is_guarding() and ability.cooldown_remaining == 8.0, "dodge cancels guard with cooldown")
	var enemy := victim(iron, "room1")
	await frames()
	kill_with_j(iron, enemy)
	check(iron.shield == 2 and ability._shield_restored.is_empty(), "full shield kill spends no room allowance")
	enemy.queue_free()
	await frames()
	for i in 3:
		iron.shield = 0
		enemy = victim(iron, "room1")
		await frames()
		kill_with_j(iron, enemy)
		check(iron.shield == (1 if i < 2 else 0), "room restores at most two actual shield points")
		enemy.queue_free()
		await frames()
	enemy = victim(iron, "room2", true)
	await frames()
	kill_with_j(iron, enemy)
	check(iron.shield == 0, "summoned unit gives no shield")
	enemy.queue_free()
	await frames()
	enemy = victim(iron, "room2")
	await frames()
	kill_with_j(iron, enemy)
	check(iron.shield == 1, "different room has separate allowance")
	ability._on_melee_hit(enemy, 1)
	check(iron.shield == 1, "same killing blow cannot restore twice")
	enemy.queue_free()
	iron.queue_free()
	await frames()

	var astra := player("astra")
	ability = astra.get_node("CharacterAbility")
	check(astra.hp == 8 and astra.shield == 1 and astra.max_energy == 60.0 and astra.get_spell_cost() == 5.0, "Astra 基础资源与法杖基础消耗")
	astra.energy = 20.0
	ability.complete_combat_room("boss_room")
	check(astra.energy == 25.0, "clear reward explicitly restores five energy")
	ability.complete_combat_room("boss_room")
	check(astra.energy == 25.0, "room reward cannot repeat")
	astra.energy = 60.0
	ability.complete_combat_room("full_room")
	astra.energy = 20.0
	ability.complete_combat_room("full_room")
	check(astra.energy == 20.0, "full energy clear reward is not stored")
	check(ability.try_activate() and not astra.get_node("EnergyShock").try_cast(), "Astra windup blocks K")
	ability._on_dodge()
	check(ability.remaining == 0.0 and ability.cooldown_remaining == 1.0 and get_nodes_in_group("gravity_fields").is_empty(), "cancelled windup creates no field")
	ability._physics_process(1.0)
	check(ability.try_activate(), "Astra can recast after short cancel cooldown")
	ability._physics_process(0.25)
	check(ability.cooldown_remaining == 14.0 and get_nodes_in_group("gravity_fields").size() == 1, "successful field starts fourteen second cooldown")
	stage.process_mode = Node.PROCESS_MODE_DISABLED
	var field := get_nodes_in_group("gravity_fields")[0]
	var time: float = field.elapsed
	await frames(5)
	check(field.elapsed == time and ability.cooldown_remaining == 14.0, "dungeon freeze stops field and cooldown")
	stage.process_mode = Node.PROCESS_MODE_INHERIT
	astra.take_damage(99)
	await frames()
	check(get_nodes_in_group("gravity_fields").is_empty() and ability.remaining == 0.0, "death removes fields and active skill")
	astra.queue_free()
	await frames()
	astra = player("astra")
	ability = astra.get_node("CharacterAbility")
	var normal := victim(astra, "control_room")
	var elite := victim(astra, "control_room")
	normal.position = Vector3(1.5, 0, 0)
	elite.position = Vector3(-1.5, 0, 0)
	elite.set_meta("is_elite", true)
	var control_field := Node3D.new()
	control_field.set_script(preload("res://scenes/skills/gravity_field.gd"))
	control_field.source = astra
	stage.add_child(control_field)
	control_field.set_physics_process(false)
	await frames()
	control_field._physics_process(0.1)
	check(is_equal_approx(normal.position.x, 1.44), "normal pull speed is 0.6 metres per second")
	check(is_equal_approx(elite.position.x, -1.47), "elite pull speed is 0.3 metres per second")
	check(normal._slow_remaining > 0.0 and elite._slow_remaining > 0.0, "normal and elite both receive slow")
	control_field.queue_free()
	normal.queue_free()
	elite.queue_free()
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1, 2, 1)
	collider.shape = box
	wall.add_child(collider)
	stage.add_child(wall)
	wall.position = Vector3(0, 0.5, 0)
	await frames()
	check(ability.try_activate(), "invalid placement still allows initial windup")
	ability._physics_process(0.25)
	check(ability.cooldown_remaining == 1.0 and get_nodes_in_group("gravity_fields").is_empty(), "no legal field position gives only one second cooldown")
	stage.queue_free()
	await frames()
	await room_events()
	print("CHARACTER_WEEK9_RESULT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

func room_events() -> void:
	var map := preload("res://scenes/dungeon/DungeonTest.tscn").instantiate()
	map.get_node("Player").character_id = "astra"
	root.add_child(map)
	await frames()
	var actor := map.get_node("Player")
	actor.set_physics_process(false)
	actor.energy = 20.0
	map.begin_run()
	check(actor.energy == 20.0, "arrival room gives no clear energy")
	var progress := map.get_node("RoomProgress")
	progress.activate_room(&"l1_crossroads")
	map.watch._answer(3)
	for id in ["MeleeEnemy","Patrol2","Patrol3","Patrol4"]:
		map.get_node(id).process_mode = Node.PROCESS_MODE_INHERIT
		map.get_node(id).take_damage(99)
	check(actor.energy == 25.0, "formal combat clear grants five energy")
	progress.activate_room(&"l1_crossroads")
	check(actor.energy == 25.0, "reentering cleared room grants nothing")
	map.watch._take_order()
	progress.activate_room(&"l1_boss")
	map.get_node("RuinGatekeeper").process_mode = Node.PROCESS_MODE_INHERIT
	map.get_node("RuinGatekeeper").take_damage(99)
	check(actor.energy == 30.0, "formal boss clear grants five energy")
	map.queue_free()
	await frames()
