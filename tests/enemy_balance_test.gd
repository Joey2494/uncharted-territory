extends SceneTree
const Motion = preload("res://scenes/enemies/enemy_motion.gd")
const Early = preload("res://data/enemy_balance.gd")
const Third = preload("res://addons/ziyuan_level03/catalog.gd")
const Rooms = preload("res://addons/ziyuan_level04/room_catalog.gd")
const Fourth = preload("res://addons/ziyuan_level04/catalog.gd")
const Fifth = preload("res://addons/ziyuan_level05/catalog.gd")
const Sixth = preload("res://addons/ziyuan_level06/catalog.gd")
const Seventh = preload("res://addons/ziyuan_level07/catalog.gd")
const Codex = preload("res://data/enemy_codex.gd")
# 王城首次遭遇显示战役房间属性。独立实验室仍用 Fifth 的默认属性。
const PALACE_CODEX_STATS := {
	"palace_maid": Vector2i(13, 2),
	"headless_guard": Vector2i(8, 1),
	"crown_shadow": Vector2i(34, 4),
	"lightless_king": Vector2i(76, 3),
}
const Rewards = preload("res://data/reward_balance.gd")
const Profile = preload("res://scripts/integration/player_profile.gd")
const Rules = preload("res://scripts/integration/upgrade_rules.gd")
const Characters = preload("res://scenes/player/character_catalog.gd")
const Weapons = preload("res://scenes/weapons/weapon_catalog.gd")
var checks := 0
var failures := 0
var world: Node3D
var target: CharacterBody3D

class Target extends CharacterBody3D:
	var hp := 100
	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		var shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.4
		capsule.height = 1.8
		shape.shape = capsule
		shape.position.y = 0.9
		add_child(shape)
	func is_dead() -> bool: return hp <= 0
	func take_damage(amount: int) -> bool:
		hp -= amount
		return true
	func take_direct_damage(amount: int, _at: Vector3) -> bool: return take_damage(amount)

func _initialize() -> void: run.call_deferred()
func frames(n := 3) -> void:
	for i in n: await physics_frame
	await process_frame
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func config(id: String) -> Dictionary:
	for catalog in [Early, Third, Rooms, Fourth, Fifth, Sixth, Seventh]:
		if catalog.ENEMIES.has(id): return catalog.definition(id)
	return {}

func early_actor(path: String) -> Node3D:
	var actor: Node3D = load(path).instantiate()
	actor.target_path = NodePath("../Target")
	world.add_child(actor)
	actor.set_physics_process(false)
	if actor.has_node("MeleeAttack"): actor.get_node("MeleeAttack").set_physics_process(false)
	return actor

func check_upgrades() -> void:
	Profile.override_path = "user://enemy-balance-%d.cfg" % OS.get_process_id()
	Profile.ensure_loaded()
	Profile.character_upgrades = {}
	Profile.weapon_upgrades = {}
	var snapshot: Array[Dictionary] = []
	for id in Codex.IDS:
		var entry := config(id)
		check(not entry.is_empty(), id + " has authored balance")
		var expected: Vector2i = PALACE_CODEX_STATS.get(id, Vector2i(entry.hp, entry.damage))
		if id in ["bone_axe", "bone_spike", "tomb_sword", "chain_jailer"]: expected.x += 2
		if id in ["dawn_shade", "sun_puppet", "iron_thistle", "spore_guard"]: expected.x += 3
		var displayed := Codex.stats(id)
		check(Vector2i(displayed.hp, displayed.damage) == expected and displayed.speed == entry.speed, id + " codex matches campaign balance")
		if id not in ["broodling", "spore_guard"]:
			check(entry.hp >= 6, id + " survives one upgraded basic or tactical hit")
		if entry.has("period"):
			check(entry.period >= entry.windup + entry.active + entry.recovery, id + " cadence preserves full animation")
		snapshot.append(entry)
	for id in Rules.WEAPONS:
		var base := Weapons.definition(id)
		Profile.weapon_upgrades[id] = {"level":3}
		var upgraded := Weapons.definition(id)
		check(upgraded.damage == base.damage and upgraded.damage_percent == 10 and upgraded.interval <= base.interval,
			id + " 武器满级提供 10% 伤害并保留原有或更快的出手速度")
	for id in Characters.IDS:
		var base := Characters.definition(id)
		Profile.character_upgrades[id] = {"hp":5, "energy":5, "shield":3}
		var upgraded := Characters.definition(id)
		check(upgraded.hp == base.hp + 5 and upgraded.shield == base.shield + 3 and upgraded.energy == base.energy + 25, id + " permanent gains unchanged")
		check(ceili(float(upgraded.hp + upgraded.shield) / 5) > ceili(float(base.hp + base.shield) / 5), id + " upgrades add survival against final boss")
	for i in Codex.IDS.size():
		check(config(Codex.IDS[i]) == snapshot[i], Codex.IDS[i] + " does not scale with player upgrades")
	check(Early.ENEMIES.broodling.gold == 0 and Fourth.ENEMIES.spore_guard.gold == 0 and Rooms.ENEMIES.dawn_echo.gold == 0, "summons and decoys cannot farm gold")
	var map := preload("res://scenes/dungeon/dungeon_map.gd").new()
	var exploration_gold: int = map.room_gold_rewards.values().reduce(func(a: int, b: int) -> int: return a + b, 0)
	var direct: int = map.room_gold_rewards.EntranceHall + Early.ENEMIES.gatekeeper.gold + Rewards.task("l1_boss").gold
	check(direct >= Profile.PRICES.lan and Profile.PRICES == {"lan":50,"iron":60,"astra":70}, "不计支线和随机补给，主路金币足以解锁首名角色")
	map.free()
	var first_run: int = Early.ENEMIES.ruin_guard.gold + Early.ENEMIES.gatekeeper.gold + Rewards.task("l1_boss").gold + Rewards.task("l1_puzzle").gold + exploration_gold
	check(first_run == 100, "首关巡守战、解谜、探索及首领的固定金币合计 100，未含额外铜甲挑战")
	check(first_run >= Rules.COSTS.hp[0] + Rules.weapon_cost("traveler", 0), "first run funds health and first weapon tier")
	check(Rules.COSTS.hp.reduce(func(a: int, b: int) -> int: return a + b, 0) == 400, "health upgrade costs unchanged")
	Profile.character_upgrades = {}
	Profile.weapon_upgrades = {}

func check_early_combat() -> void:
	var guard := early_actor("res://scenes/enemies/MeleeEnemy.tscn")
	var swing: Node = guard.get_node("MeleeAttack")
	check(guard.max_hp == 6 and guard.gold_reward == 14 and swing.attack_damage == 2, "first guard uses actual upgraded stats")
	check(swing.windup_duration >= 0.5 and swing.recovery_duration >= 0.6, "guard advertises a half-second windup and full recovery")
	guard.get_node("Visuals").rotation.y = 0
	await frames()
	check(swing.try_attack(), "guard starts a real attack")
	guard.take_damage(1)
	check(swing.is_attacking() and guard.get_hurt_time_remaining() == 0, "ordinary hit does not cancel guard windup")
	swing._physics_process(swing.windup_duration - 0.01)
	check(target.hp == 100, "guard deals no windup damage")
	swing._physics_process(0.02)
	check(target.hp == 98, "guard real swing deals two damage")
	swing._physics_process(0.14)
	var elapsed: float = swing._elapsed
	guard.take_damage(1)
	check(swing.is_attacking() and swing._elapsed == elapsed, "ordinary hit cannot shorten guard recovery")
	guard.apply_control(0.4)
	check(not swing.is_attacking() and guard._control_remaining >= 0.4, "explicit control still cancels guard attack")
	guard._control_remaining = 0
	swing._cooldown_remaining = 0
	check(swing.try_attack(), "guard can begin another attack after control")
	guard.take_damage(999)
	check(not swing.is_attacking() and not swing._swing.visible, "lethal hit always clears committed swing and effects")
	check(not guard.take_damage(999), "guard death remains idempotent")
	var coins := world.get_children().filter(func(node): return node.get("source_id") != null)
	check(coins.size() == 1 and coins[0].amount == 14, "one guard death creates exactly one balanced coin drop")
	guard.queue_free()
	await frames()
	var boss := early_actor("res://scenes/bosses/RuinGatekeeper.tscn")
	check(boss.hp == 40 and boss.charge_damage == 3 and boss.get_node("MeleeAttack").attack_damage == 3 and boss.gold_reward == 55, "first boss real scene matches balance")
	check(boss.charge_windup == 1.0 and boss.recovery_duration == 1.0, "first boss tells and punish window retained")
	boss.queue_free()
	await frames()
	for path in ["res://scenes/enemies/RuinCrawler.tscn", "res://scenes/enemies/RuinSentinel.tscn"]:
		var spider := early_actor(path)
		var id := "silk_spider" if spider.attack_kind == 0 else "brood_spider"
		var entry := config(id)
		check(spider.hp == entry.hp and spider.move_speed == entry.speed and spider.gold_reward == entry.gold, id + " actual scene matches catalog despite legacy overrides")
		check(is_equal_approx(spider._cooldown, entry.reaction), id + " improved initial reaction")
		spider._cooldown = 0
		spider._update_pursuit(0)
		check(spider._charging, id + " starts windup")
		var windup: float = spider._remaining
		spider.take_damage(1)
		check(spider._charging and spider._remaining == windup, id + " ordinary hits cannot suppress windup")
		spider.apply_control(0.5)
		check(not spider._charging and spider._recovering > 0, id + " control cancels and retains recovery")
		spider._control_remaining = 0
		spider._hurt_remaining = 0
		spider._release()
		var recovery: float = spider._recovering
		spider.take_damage(1)
		check(spider._recovering == recovery, id + " ordinary hits do not erase recovery")
		if spider.attack_kind == 0:
			var shots := get_nodes_in_group("creature_hazards")
			check(shots.size() == 1 and shots[0].hit_damage == 2, "real silk projectile inherits new damage")
		check(spider.brood_wave_size == 2 and spider.brood_alive_limit == 4, id + " encounter-wide cap and two-spider window")
		spider.cancel_combat()
		spider.queue_free()
		for shot in get_nodes_in_group("creature_hazards"): shot.queue_free()
		await frames()
	var scorpion := early_actor("res://scenes/bosses/RuinColossus.tscn")
	check(scorpion.hp == 64 and scorpion.shock_damage == 4 and scorpion.energy_damage == 3 and scorpion.combo_damage == 3 and scorpion.gold_reward == 90, "second boss has distinct heavy and ranged damage")
	scorpion.queue_free()
	await frames()

func check_committed_later_attacks() -> void:
	for path in ["res://addons/ziyuan_level03/enemy.gd", "res://addons/ziyuan_level04/spore_guard.gd"]:
		var actor: CharacterBody3D = load(path).new()
		actor.bind_target(target)
		world.add_child(actor)
		actor.set_encounter_active(true)
		actor.set_physics_process(false)
		if actor.has_method("begin_attack"): actor.begin_attack()
		else: actor._pursue(0)
		check(actor.state == actor.State.WINDUP, path + " starts windup")
		var duration: float = actor._remaining
		actor.take_damage(1)
		check(actor.state == actor.State.WINDUP and actor._remaining == duration, path + " hit leaves committed windup intact")
		actor.state = actor.State.RECOVER
		actor._remaining = 0.8
		actor.take_damage(1)
		check(actor.state == actor.State.RECOVER and actor._remaining == 0.8, path + " hit preserves full punish window")
		actor.apply_control(0.5)
		check(actor.state == actor.State.HURT, path + " explicit control still works")
		actor.queue_free()
		await frames()

func check_real_lock_on() -> void:
	var player: CharacterBody3D = load("res://scenes/player/Player.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	player.position = Vector3(10, 0, 0)
	var guard := early_actor("res://scenes/enemies/MeleeEnemy.tscn")
	guard.position = Vector3(11.25, 0, 0)
	player.visuals.rotation.y = 0
	await frames()
	var loadout: Node = player.get_node("WeaponLoadout")
	check(loadout.try_attack(), "actual player starts attack from non-facing direction")
	check((-player.visuals.global_basis.z).dot(Vector3.RIGHT) > 0.99, "auto lock still turns toward enemy")
	await frames(24)
	check(guard.hp == 5, "locked base sword hit deals one damage to new health")
	await frames(10)
	# 保持同一个真实目标，逐次重置其被击退后的位置，让 10 次挥剑都命中且不提前击杀。
	guard.max_hp = 50
	guard.hp = 50
	Profile.weapon_upgrades.traveler = {"level":3}
	loadout.refresh_upgrades()
	for level in [0, 3]:
		Profile.character_upgrades.knight = {"attack":level}
		var start: int = guard.hp
		for n in 10:
			guard.position = Vector3(11.25, 0, 0)
			await frames(2)
			check(loadout.try_attack(), "升级旅人短剑实际发起第 %d 次攻击" % (n+1))
			await frames(32)
			var expected := n + 1 + floori((n+1) * (0.1 if level == 0 else 0.3))
			check(start - guard.hp == expected, "第 %d 次命中累计伤害符合百分比与 30%% 上限" % (n+1))
		print("旅人短剑满级，角色攻击等级 %d，十次物理命中合计 %d 点" % [level, start - guard.hp])
	Profile.character_upgrades = {}
	for id in Rules.WEAPONS:
		Profile.weapon_upgrades[id] = {"level":3}
		var stats := Weapons.definition(id)
		loadout.slots[0].definition = stats
		for level in [0, 1, 2, 3]:
			Profile.character_upgrades.knight = {"attack":level}
			var damage := 0
			for n in 10: damage += player.get_attack_damage(stats.damage)
			check(damage == stats.damage * (10 + mini(3, 1+level)), id + " 使用实际角色伤害函数验证各级累计伤害与上限")
		# 满级伤害按累积小数逐击取整。连续清十只，比较相同生命和基础武器下的总次数。
		for enemy in ["ruin_guard", "bone_axe", "sun_puppet", "palace_maid", "lightless_king"]:
			var hp: int = Codex.stats(enemy).hp
			var before := ceili(float(hp) / stats.damage) * 10
			var hits := 0
			for count in 10:
				var remaining := hp
				while remaining > 0 and hits <= before:
					remaining -= player.get_attack_damage(stats.damage)
					hits += 1
			check(hits < before, id + " 角色和武器满级后对十只 " + enemy + " 的总命中次数减少")
	Profile.character_upgrades = {}
	Profile.weapon_upgrades = {}
	player.queue_free()
	guard.queue_free()
	await frames()

func run() -> void:
	for chapter in range(1,8):
		check(Motion.level_hp(6, chapter) == 5+chapter and Motion.level_hp(0, chapter) == 0, "第 %d 章生命线性增加，召唤物保留固定判定" % chapter)
	check_upgrades()
	world = Node3D.new()
	root.add_child(world)
	target = Target.new()
	target.name = "Target"
	target.position = Vector3(0, 0, -1.2)
	world.add_child(target)
	await check_early_combat()
	await check_committed_later_attacks()
	await check_real_lock_on()
	world.queue_free()
	await frames()
	print("ENEMY_BALANCE_RESULT checks=%d failed=%d" % [checks, failures])
	quit(1 if failures else 0)
