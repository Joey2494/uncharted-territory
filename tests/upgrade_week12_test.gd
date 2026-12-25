extends SceneTree
const P = preload("res://scripts/integration/player_profile.gd")
const R = preload("res://scripts/integration/upgrade_rules.gd")
const C = preload("res://scenes/player/character_catalog.gd")
const W = preload("res://scenes/weapons/weapon_catalog.gd")
var checks := 0
var failures := 0
class Target:
	extends CharacterBody3D
	var hp := 100
	var slow_duration := 0.0
	var slow_factor := 1.0
	func take_damage(amount: int) -> bool:
		hp -= amount
		return true
	func apply_slow(duration: float) -> void: slow_duration = duration
	func apply_weapon_slow(duration: float, factor: float) -> void:
		slow_duration = duration
		slow_factor = factor
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ",label)
func _initialize() -> void: run.call_deferred()
func run() -> void:
	P.override_path = "res://.godot/upgrade-test-%d.cfg" % Time.get_ticks_usec()
	var legacy := ConfigFile.new()
	legacy.set_value("profile","coins",10000)
	legacy.set_value("profile","characters",["lan"])
	legacy.set_value("profile","inventory",{0:2,8:1})
	legacy.set_value("profile","defeated_enemies",[P.EnemyCodex.IDS[0]])
	legacy.set_value("profile","selected_character","lan")
	if legacy.save(P.override_path) != OK:
		push_error("无法保存升级测试初始存档")
		quit(1)
		return
	P.ensure_loaded()
	check(P.coins == 10000 and P.owns("lan") and P.get_selected_character() == "lan","legacy wallet and ownership")
	check(P.character_level("knight","hp") == 0 and P.weapon_level("rune") == 0,"legacy defaults")
	var migrated := ConfigFile.new()
	migrated.load(P.override_path)
	check(migrated.get_value("profile","upgrade_version",0) == 1,"migration persisted")
	check(FileAccess.file_exists(P.override_path+".bak"),"pre-migration backup")
	check(P.discovered_enemies.has(P.EnemyCodex.IDS[0]) and P.inventory.get(8) == 1,"migration preserves codex and revival card")
	check(not P.purchase_upgrade("character","knight","hp",0) and P.coins == 10000,"combat/menu guard")
	P.upgrade_menu_open = true
	var reentrant := []
	var on_change := func(_balance: int) -> void: reentrant.append(P.purchase_upgrade("weapon","pistol","level",0))
	P.events.changed.connect(on_change)
	check(P.purchase_upgrade("character","knight","hp",0) and P.coins == 9970,"charge health")
	P.events.changed.disconnect(on_change)
	check(reentrant == [false] and P.weapon_level("pistol") == 0,"shared transaction rejects reentrant purchase")
	check(not P.purchase_upgrade("character","knight","hp",0) and P.coins == 9970,"repeated confirmation ignored")
	check(C.definition("knight").hp == 11 and C.definition("lan").hp == 10,"character independence")
	check(P.weapon_level("rune") == 0,"weapon ledger untouched")
	var hp_ledger := P.character_upgrades.duplicate(true)
	check(P.purchase_upgrade("weapon","rune","level",0) and P.coins == 9910,"weapon shared wallet charge")
	check(P.character_upgrades == hp_ledger,"character ledger untouched")
	check(W.definition("rune").cost == 4,"rune energy upgrade")
	P.set_coins(0)
	check(not P.purchase_upgrade("weapon","rune","level",1) and P.weapon_level("rune") == 1 and P.coins == 0,"insufficient funds no mutation")
	P.set_coins(100000)
	for id in R.CHARACTERS:
		for stat in R.COSTS:
			for step in range(P.character_level(id,stat),R.COSTS[stat].size()):
				var level := P.character_level(id,stat)
				var before := P.coins
				check(P.purchase_upgrade("character",id,stat,level),"character purchase "+id+stat)
				check(before-P.coins == R.COSTS[stat][level],"exact character price")
			var before := P.coins
			check(not P.purchase_upgrade("character",id,stat,R.COSTS[stat].size()) and P.coins == before,"max character refusal")
			check(C.definition(id)[stat] == C.DATA[id][stat]+R.COSTS[stat].size()*R.GAINS[stat],"character hard cap")
	for id in R.WEAPONS:
		for step in range(P.weapon_level(id),3):
			var level := P.weapon_level(id)
			var before := P.coins
			check(P.purchase_upgrade("weapon",id,"level",level),"weapon purchase "+id)
			check(before-P.coins == R.weapon_cost(id,level),"exact weapon price")
		var before := P.coins
		check(not P.purchase_upgrade("weapon",id,"level",3) and P.coins == before,"max weapon refusal")
		check(W.definition(id).damage == W.DATA[id].damage and W.definition(id).damage_percent == 10,"weapon damage cap")
	check(W.definition("traveler").range == 2.5 and W.definition("guard").knockback == 0.24,"sword cap")
	check(W.definition("pistol").magazine == 10 and W.definition("pistol").reload == 1.2,"pistol cap")
	check(W.definition("practice").speed == 15.0 and W.definition("practice").interval == 0.45,"practice cap")
	check(W.definition("coil").cost == 0 and W.definition("coil").magazine == 8,"coil cap stays ammo-only")
	check(W.definition("frost").slow_factor == 0.6 and W.definition("frost").slow_duration == 2.5,"frost cap")
	check(W.definition("fire").ember_damage == 1 and W.definition("fire").ember_delay == 0.75 and W.definition("fire").effect.contains("0.75秒") and W.energy_cost("fire","astra") == 2,"ember and astra passive")
	var saved_coins := P.coins
	var saved_path := P.override_path
	P._loaded_path = ""
	P.ensure_loaded()
	check(P.coins == saved_coins and P.character_level("astra","hp") == 5 and P.weapon_level("fire") == 3,"reload progress and wallet")
	# Force the actual ConfigFile write to fail using a nonexistent parent directory.
	P.weapon_upgrades.rune.level = 0
	P._loaded_path = "res://.godot/missing-upgrade-dir/profile.cfg"
	P.override_path = P._loaded_path
	var before := P.coins
	check(not P.purchase_upgrade("weapon","rune","level",0) and P.coins == before and P.weapon_level("rune") == 0,"write failure rolls back")
	P.character_upgrades.knight.hp = 0
	check(not P.purchase_upgrade("character","knight","hp",0) and P.coins == before and P.character_level("knight","hp") == 0,"character write failure rolls back")
	P.override_path = saved_path
	P.ensure_loaded()
	var clean := P._clean_upgrades({"knight":{"hp":999,"energy":-1,"shield":"bad"},"unknown":{"hp":5}},true)
	check(clean.knight == {"hp":5,"energy":0,"shield":0,"attack":0} and not clean.has("unknown"),"sanitize corrupt and unknown fields")
	var reread := ConfigFile.new()
	reread.load(saved_path)
	reread.save("res://.godot/upgrade-readback.cfg")
	var world := Node3D.new()
	root.add_child(world)
	var player := preload("res://scenes/player/Player.tscn").instantiate()
	world.add_child(player)
	await physics_frame
	player.set_physics_process(false)
	check(player.max_hp == 15 and player.hp == 15 and player.max_energy == 75 and player.max_shield == 5,"effective player stats")
	var observed := []
	player.hp_changed.connect(func(hp: int, maximum: int) -> void: observed.assign([hp,maximum]))
	player.hp = 1
	player.energy = 1
	player.shield = 0
	player.refresh_upgrade_stats()
	check(observed == [15,15] and player.energy == 1 and player.shield == 0,"menu health signal and no free shield/energy")
	var loadout := player.get_node("WeaponLoadout")
	check(loadout.current().damage == 1 and loadout.current().damage_percent == 10 and player.get_node("MeleeAttack").attack_range == 2.5,"upgraded combat sword shape")
	loadout.active = 1
	check(not loadout.try_attack() and player.energy == 1,"insufficient upgraded energy rejects")
	player.energy = 20
	loadout.slots[1].cooldown = 0
	loadout.action_remaining = 0
	var shots := []
	loadout.fired.connect(func(bolt: Node3D) -> void: shots.append(bolt))
	check(loadout.try_attack() and player.energy == 16,"upgraded energy actually consumed")
	check(shots.size() == 1 and shots[0]._damage == 2 and shots[0].weapon_stats.damage_percent == 10 and shots[0].weapon_stats.level == 3,"projectile snapshots damage")
	for shot in shots: shot.queue_free()
	await physics_frame
	# Clear the first player's physics so only these swept projectile hits are measured.
	player.position.x = 30
	for weapon in ["frost","fire"]:
		var target := Target.new()
		target.collision_layer = 4
		var shape := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 0.4
		shape.shape = sphere
		target.add_child(shape)
		world.add_child(target)
		target.position = Vector3(0,1,-2)
		for shot in 2:
			var bolt := preload("res://scenes/skills/EnergyBolt.tscn").instantiate()
			world.add_child(bolt)
			bolt.position.y = 1
			bolt.weapon_id = weapon
			bolt.weapon_stats = W.definition(weapon)
			bolt.launch(Vector3.FORWARD,3,18,10,player)
		for i in 16: await physics_frame
		check(target.hp == 94,"upgraded direct impacts "+weapon)
		if weapon == "frost":
			check(target.slow_duration == 2.5 and target.slow_factor == 0.6,"actual upgraded slow")
		else:
			check(target.get_child_count() == 2,"ember nonstacking")
			for i in 64: await physics_frame
			check(target.hp == 93,"actual upgraded delayed ember")
		target.queue_free()
		await physics_frame
	var enemy := preload("res://scenes/enemies/MeleeEnemy.tscn").instantiate()
	world.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.apply_weapon_slow(2.5,0.6)
	check(is_equal_approx(enemy.weapon_speed_factor(1.0),0.6),"real enemy upgraded speed factor")
	enemy._weapon_slow_remaining = 0
	check(enemy.weapon_speed_factor(1.0) == 1.0,"weapon slow expires")
	enemy.add_to_group("bosses")
	enemy.apply_weapon_slow(2.5,0.6)
	check(enemy._weapon_slow_remaining == 0,"boss slow immunity")
	var lan := preload("res://scenes/player/Player.tscn").instantiate()
	lan.character_id = "lan"
	world.add_child(lan)
	lan.position.x = 50
	lan.set_physics_process(false)
	var guns := lan.get_node("WeaponLoadout")
	guns.active = 1
	lan.get_node("CharacterAbility").prepared_remaining = 5
	var enhanced := []
	guns.fired.connect(func(bolt: Node3D) -> void: enhanced.append(bolt))
	check(guns.try_attack() and enhanced.size() == 1 and enhanced[0]._damage == 3,"Lan preparation adds to upgraded damage")
	check(lan.energy == lan.max_energy and guns.slots[1].ammo == 7,"upgraded coil consumes only ammo")
	world.queue_free()
	await process_frame
	print("UPGRADE_WEEK12: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

