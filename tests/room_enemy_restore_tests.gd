extends SceneTree
const Warning = preload("res://scenes/enemies/attack_warning.gd")
var checks := 0
var failures := 0
class Sample extends Node3D:
	var enemy_id := "bone_axe"
	var boss := false
	func is_boss() -> bool: return boss
func _initialize() -> void:
	preload("res://scripts/integration/player_profile.gd").override_path = "user://roster-restore.cfg"
	preload("res://scripts/integration/campaign_progress.gd").override_path = "user://roster-restore-progress.cfg"
	run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)
func frames(n: int) -> void:
	for i in n: await physics_frame
func ids(roster: Array) -> Array:
	var values := []
	for entry in roster: values.append(entry.id if entry is Dictionary else entry[0])
	return values
func run() -> void:
	var sample := Sample.new()
	root.add_child(sample)
	var zone := Warning.make(sample)
	Warning.show_sector(zone,Vector3.ZERO,Vector3.FORWARD,2.0)
	check(not zone.visible,"ordinary enemies have no ground attack warning")
	sample.set_meta("is_elite", true)
	Warning.show_sector(zone,Vector3.ZERO,Vector3.FORWARD,2.0)
	check(not zone.visible,"an elite tag alone does not add warnings outside the selected list")
	sample.enemy_id = "chain_jailer"
	Warning.show_sector(zone,Vector3.ZERO,Vector3.FORWARD,2.0)
	check(zone.visible and is_equal_approx(zone.material_override.albedo_color.a, Warning.OPACITY),"selected elite retains only faint warning")
	sample.enemy_id = "lightless_king"
	sample.boss = true
	Warning.show_lane(zone,Vector3.ZERO,Vector3.FORWARD,4.0,0.5)
	check(zone.visible and not zone.material_override.emission_enabled,"boss warning is faint and has no glow")
	sample.queue_free()
	for level in range(1,8):
		var scene := "res://Main.tscn" if level == 1 else "res://scenes/dungeon/Level%02dRun.tscn" % level
		var host: Node = load(scene).instantiate()
		root.add_child(host)
		var world: Node3D = host._dungeon
		world.process_mode = Node.PROCESS_MODE_INHERIT
		world.set_physics_process(false)
		host._player.set_physics_process(false)
		await frames(20)
		match level:
			1:
				for encounter in world._encounters:
					check(encounter.get_encounter_enemies().size() == 1,"castle retains its original single guard: "+str(encounter._room_id))
				check(not world.has_node("Patrol2") and not world.has_node("Reserve2"),"castle has no added ranged or mixed patrol")
			2:
				var expected := {world.HUB:2,world.RELAY:2,world.ANTECHAMBER:3,world.BOSS:1}
				for room in expected:
					check(world._encounters[room].get_encounter_enemies().size() == expected[room],"mine preserves original roster: "+str(room))
				check(world.get_node("Enemies").get_child_count() == 7,"mine contains only seven original room enemies")
				var mother: Node = world.get_node("Enemies/Relay1")
				check(not mother.has_method("_keep_distance") and not mother.has_method("take_blade_damage") and not mother.has_method("take_bolt_damage"),"mother has no retreat, armor-cracking or overload additions")
				mother.process_mode = Node.PROCESS_MODE_INHERIT
				mother.set_physics_process(false)
				mother._direction = Vector3.FORWARD
				mother._release()
				check(is_equal_approx(mother._recovering,1.1),"mother restores original post-summon recovery")
				check(mother._offspring.size() == 2,"mother summon difficulty changes only offspring quantity")
				for ref in mother._offspring:
					var child: Node3D = ref.get_ref()
					check(child.kind == 1 and child.global_position.distance_to(mother.global_position) < 1.9,"original local burrow summon pattern")
				mother.cancel_combat()
			3:
				var expected := {&"C":["bone_axe","bone_axe"],&"E":["bone_spike","bone_spike"],&"F":["tomb_sword","tomb_sword"],&"I":["chain_jailer"],&"G":["sand_king"]}
				for room in expected: check(ids(world.ENEMY_ROSTER[room]) == expected[room],"tomb original species and count: "+str(room))
				check(world.get_node("Enemies").get_child_count() == 8,"tomb restores all eight original guards")
			4:
				var expected := {"B":["dawn_shade","dawn_shade"],"D":["sun_puppet","sun_puppet"],"F":["iron_thistle","iron_thistle"],"H":["raven_roost"],"I":["witch","iron_thistle"]}
				for room in expected: check(ids(world.combat.ROSTERS[room]) == expected[room],"observatory original roster: "+room)
				check(world.combat._reinforcement_pool.H.enemy_id == "raven_roost","shutter room restores its raven reinforcement")
			5:
				var expected := {&"B":["palace_maid"],&"C":["headless_guard"],&"K":["headless_guard","crown_shadow"],&"O":["crown_shadow"],&"G":["lightless_king"]}
				for room in expected:
					check(ids(world.combat.ROSTERS[room]) == expected[room],"palace original roster: "+str(room))
					check(world.combat._encounters[room].actors.size() == expected[room].size(),"palace warms only original units: "+str(room))
			6:
				check(world.actors.size() == 3,"foundry original two feed enemies and boss")
				check(world.actors[0].enemy_id == "smelter" and world.actors[1].enemy_id == "slag", "foundry original feed species")
				for room in ["G","J"]: check(world.cycle.encounters[room].actors.size() == 1,"foundry side room original solo enemy: "+room)
			7:
				check(world.conflict.reserves.F.size() == 1 and world.conflict.reserves.F[0].enemy_id == "shadow_elder","echo cave restores solo shadow elder")
				check(world.conflict.reserves.B.is_empty(),"no added faceless shades in interception room")
				check(world.actors.size() == 2,"night retains eater and hollow actors")
		host.queue_free()
		await frames(4)
	root.get_node("MusicManager").stop_music()
	print("ROOM_ENEMY_RESTORE_RESULT ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
