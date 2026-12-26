extends SceneTree
const P = preload("res://scripts/integration/player_profile.gd")
const W = preload("res://scenes/weapons/weapon_catalog.gd")
var checks := 0
var failures := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ",message)
func _initialize() -> void: run.call_deferred()
func run() -> void:
	P.override_path = "res://.review/week13-%d.cfg" % Time.get_ticks_usec()
	P.ensure_loaded()
	var world := Node3D.new()
	root.add_child(world)
	var ranges := {"pistol":8.0,"coil":9.0,"practice":6.0,"fire":7.0,"rune":7.0,"frost":7.0}
	for id in ranges:
		for level in 4:
			P.weapon_upgrades[id] = {"level":level}
			var expected: float = ranges[id]+(1.0 if level == 3 and id in ["pistol","practice","coil"] else 0.0)
			check(W.definition(id).range == expected,id+" reduced range at level "+str(level))
			if id in ["pistol","coil"]: check(W.energy_cost(id,"lan") == 0,id+" costs no mana at every level")
		P.weapon_upgrades[id] = {"level":0}
	var lan := preload("res://scenes/player/Player.tscn").instantiate()
	lan.character_id = "lan"
	world.add_child(lan)
	await physics_frame
	lan.set_physics_process(false)
	var guns := lan.get_node("WeaponLoadout")
	var ability := lan.get_node("CharacterAbility")
	guns.set_physics_process(false)
	ability.set_physics_process(false)
	var notices: Array[String] = []
	ability.feedback.connect(func(message: String) -> void: notices.append(message))
	ability._physics_process(1.51)
	check(notices == ["整备完成"] and ability.prepared_remaining == 5.0,"first preparation grants one bonus")
	ability._physics_process(30.0)
	ability._physics_process(30.0)
	check(notices.size() == 1 and ability.prepared_remaining == 0,"idle expiration never repeats preparation")
	for level in 4:
		for id in ["pistol","coil"]: P.weapon_upgrades[id] = {"level":level}
		guns.refresh_upgrades(true)
		for slot in 2:
			guns.active = slot
			guns.action_remaining = 0
			guns.slots[slot].cooldown = 0
			lan.energy = 0
			var ammo: int = guns.slots[slot].ammo
			check(guns.try_attack() and lan.energy == 0 and guns.slots[slot].ammo == ammo-1,"zero mana shot spends one round at level %d slot %d" % [level,slot])
			check(not guns.try_attack() and guns.slots[slot].ammo == ammo-1,"cadence failure spends no round")
	ability._physics_process(1.51)
	check(notices.size() == 2 and ability.prepared_remaining == 5.0,"successful shot permits a new preparation")
	check(ability.consume_prepared_shot() == 1 and not ability._preparation_label.visible,"bonus consumption immediately hides label")
	ability._physics_process(1.51)
	check(notices.size() == 2,"six second preparation cooldown still enforced")
	ability._physics_process(4.5)
	check(notices.size() == 3,"cooldown allows pending preparation once")
	ability._physics_process(30)
	ability._physics_process(30)
	check(notices.size() == 3,"renewed preparation also never loops while idle")
	guns.action_remaining = 0
	guns.slots[guns.active].cooldown = 0
	guns.slots[guns.active].ammo = 0
	check(not guns.try_attack() and lan.energy == 0,"empty gun cannot fire despite zero mana cost")
	world.queue_free()
	await physics_frame
	print("CHARACTER_WEEK13_RESULT checks=%d failed=%d" % [checks,failures])
	quit(1 if failures else 0)
