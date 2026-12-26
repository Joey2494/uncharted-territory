extends SceneTree
const PLAYER = preload("res://scenes/player/Player.tscn")
const CATALOG = preload("res://scenes/player/character_catalog.gd")
const WEAPONS = preload("res://scenes/weapons/weapon_catalog.gd")
var checks := 0
var failures := 0
var world: Node3D

class Target:
	extends CharacterBody3D
	var hp := 100
	var active := true
	func is_dead() -> bool: return hp <= 0
	func is_encounter_active() -> bool: return active
	func take_damage(amount: int) -> bool:
		hp -= amount
		return true

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", message)
func frames(count: int) -> void:
	for i in count: await physics_frame
func target(at: Vector3) -> Target:
	var enemy := Target.new()
	enemy.collision_layer = 4
	enemy.collision_mask = 0
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.8
	capsule.radius = 0.3
	shape.shape = capsule
	shape.position.y = 0.9
	enemy.add_child(shape)
	world.add_child(enemy)
	enemy.position = at
	return enemy
func facing(player: Node3D, direction: Vector3) -> bool:
	return (-player.visuals.global_basis.z).dot(direction.normalized()) > 0.999
func materials(player: Node3D) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for mesh in player.visuals.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.is_visible_in_tree(): continue
		for surface in mesh.mesh.get_surface_count():
			var material: Material = mesh.get_active_material(surface)
			if material is BaseMaterial3D:
				result.append({"mesh":mesh, "surface":surface, "material":material, "alpha":material.albedo_color.a})
	return result
func opacity_matches(bindings: Array[Dictionary], transparent: bool) -> bool:
	if bindings.is_empty(): return false
	for binding in bindings:
		var current: Material = binding.mesh.get_active_material(binding.surface)
		if not is_equal_approx(binding.material.albedo_color.a,binding.alpha): return false
		if transparent:
			if current == binding.material or not current is BaseMaterial3D: return false
			if current.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA: return false
			if not is_equal_approx(current.albedo_color.a,binding.alpha*0.45): return false
		elif current != binding.material: return false
	return true
func run() -> void:
	world = Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	world.add_child(floor_body)
	floor_body.position.y = -0.5
	var hud := preload("res://scenes/ui/hud.tscn").instantiate()
	root.add_child(hud)
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	var expected := {"knight":10, "lan":10, "iron":12, "astra":8}
	for id in CATALOG.IDS:
		var player := PLAYER.instantiate()
		player.character_id = id
		world.add_child(player)
		await frames(4)
		check(player.hp == expected[id] and player.max_hp == expected[id], id+" doubled full health")
		hud.update_hp_bar(player.hp, player.max_hp)
		check(hud.hp_bar.max_value == expected[id] and hud.hp_bar.value == expected[id], id+" HUD full range")
		player.shield = 0
		check(player.take_direct_damage(2, Vector3(0,0,-2), "week12", false), id+" enemy damage accepted")
		check(player.hp == expected[id]-2, id+" absolute enemy damage unchanged")
		hud.update_hp_bar(player.hp, player.max_hp)
		check(hud.hp_bar.value == expected[id]-2, id+" HUD damage synchronized")
		check(player.heal(100) == 2 and player.hp == expected[id], id+" healing clamps to doubled cap")
		# HUD accepts a changing maximum without retaining the old base cap.
		hud.update_hp_bar(player.hp+2, player.max_hp+2)
		check(hud.hp_bar.value == expected[id]+2 and hud.hp_bar.max_value == expected[id]+2, id+" HUD accepts increased maximum")
		player._invulnerability_remaining = 0
		var original_materials := materials(player)
		player.get_node("HitFlash").flash()
		check(player.try_dodge(), id+" Space dodge starts")
		check(not player.get_node("HitFlash").is_flashing(), id+" previous hit flash does not hide translucency")
		check(player.is_dodge_invulnerable(), id+" invulnerability starts immediately")
		check(opacity_matches(original_materials,true), id+" model becomes translucent without changing shared materials")
		check(not player.has_node("DodgeInvulnerabilityRing"), id+" no cyan ring")
		var dodge := player.get_node("DodgeAnimation")
		check(dodge._dodge_label.visible and dodge._dodge_label.text == "闪避", id+" overhead dodge text appears immediately")
		check(dodge._ghosts.size() == 1, id+" first afterimage appears immediately")
		var first_ghost: Node3D = dodge._ghosts[0].node
		var first_position := first_ghost.global_position
		var first_alpha: float = dodge._ghosts[0].materials[0].material.albedo_color.a
		check(first_ghost.find_children("*", "CollisionObject3D", true, false).is_empty() and first_ghost.find_children("*", "AnimationPlayer", true, false).is_empty(), id+" afterimage has no collision or animation playback")
		check(not player.take_damage(3) and not player.take_direct_damage(3, Vector3.BACK), id+" all damage blocked during dodge")
		check(not player.try_dodge(), id+" repeated dodge rejected")
		player._physics_process(0.1)
		dodge._physics_process(0.1)
		check(player.is_dodge_invulnerable(), id+" middle of window remains invulnerable")
		check(dodge._ghosts.size() == 2 and first_ghost.global_position.is_equal_approx(first_position) and not first_position.is_equal_approx(player.global_position), id+" trail stays at sampled positions along movement path")
		check(dodge._ghosts[0].materials[0].material.albedo_color.a < first_alpha, id+" older afterimage gradually fades")
		check(opacity_matches(original_materials,true), id+" model remains translucent inside window")
		player._physics_process(0.101)
		check(not player.is_dodge_invulnerable() and not player.is_dodging(), id+" window ends")
		check(opacity_matches(original_materials,false), id+" original materials restored at dodge end")
		check(not dodge._dodge_label.visible, id+" text disappears at dodge end")
		dodge._physics_process(0.3)
		check(dodge._ghosts.is_empty(), id+" all afterimages expire without extending invulnerability")
		check(not player.try_dodge(), id+" recovery gap rejects chained dodge")
		check(player.take_damage(1) and player.hp == expected[id]-1, id+" damage resumes after window")
		player._physics_process(0.6)
		await frames(2)
		check(player.try_dodge(), id+" next dodge allowed after cooldown")
		player._physics_process(0.21)
		check(opacity_matches(original_materials,false), id+" repeated dodge restores opacity")
		# A shorter invulnerability window must restore opacity before movement ends.
		player._dodge_cooldown_remaining = 0
		player.dodge_invulnerability = 0.08
		check(player.try_dodge(), id+" short window starts")
		player._physics_process(0.09)
		player.get_node("DodgeAnimation")._physics_process(0.09)
		check(player.is_dodging() and not player.is_dodge_invulnerable() and opacity_matches(original_materials,false), id+" opacity follows shorter invulnerability window")
		check(not dodge._dodge_label.visible, id+" text follows shorter invulnerability window")
		player._finish_dodge()
		player._dodge_cooldown_remaining = 0
		player.dodge_invulnerability = 0.2
		check(player.try_dodge(), id+" interrupted dodge starts")
		player._finish_dodge()
		check(opacity_matches(original_materials,false), id+" interruption restores opacity")
		player.position = Vector3.ZERO
		player.set_physics_process(false)
		var loadout := player.get_node("WeaponLoadout")
		for slot in [0,1]:
			loadout.active = slot
			loadout.action_remaining = 0
			loadout.slots[slot].cooldown = 0
			player.get_node("MeleeAttack")._cooldown_remaining = 0
			player.get_node("MeleeAttack").cancel_attack()
			var reach: float = loadout.current().range
			var enemy := target(Vector3(reach+0.01,0,0))
			await frames(2)
			player.visuals.rotation.y = 0
			loadout._aim_at_nearest_enemy(reach)
			check(facing(player,Vector3.FORWARD), id+" current weapon range enforced "+str(slot))
			enemy.position.x = minf(reach-0.1,4)
			await frames(2)
			player.visuals.rotation.y = 0
			check(loadout.try_attack(), id+" fires with target "+str(slot))
			check(facing(player, Vector3.RIGHT), id+" aims behind original facing "+str(slot))
			await frames(26)
			check(enemy.hp < 100, id+" acquired target actually hit "+str(slot))
			player.get_node("MeleeAttack").cancel_attack()
			if slot == 0 and loadout.current().melee:
				# Snapshot attack direction is aligned with the acquired enemy.
				check((-player.get_node("MeleeAttack").global_basis.z).dot(Vector3.RIGHT)>0.999, id+" melee snapshot aligned")
			enemy.free()
			await frames(2)
			loadout.action_remaining = 0
			loadout.slots[slot].cooldown = 0
			player.get_node("MeleeAttack")._cooldown_remaining = 0
			player.visuals.rotation.y = 0
			check(loadout.try_attack() and facing(player,Vector3.FORWARD), id+" empty room allows forward attack "+str(slot))
			player.get_node("MeleeAttack").cancel_attack()
		loadout.action_remaining = 0
		player._dodge_cooldown_remaining = 0
		check(player.try_dodge(), id+" cleanup scenario starts dodge")
		player.died.emit()
		check(dodge._ghosts.is_empty() and not dodge._dodge_label.visible and opacity_matches(original_materials,false), id+" death signal clears afterimages, text and opacity")
		player.free()
		for child in world.get_children():
			if child.get("weapon_id") != null: child.queue_free()
		await frames(2)
	# Acquisition filters and reacquisition after a death, using actual physics queries.
	var player := PLAYER.instantiate()
	world.add_child(player)
	await frames(4)
	player.set_physics_process(false)
	var loadout := player.get_node("WeaponLoadout")
	var near := target(Vector3(1,0,0))
	var far := target(Vector3(0,0,-2))
	await frames(2)
	loadout._aim_at_nearest_enemy(2.2)
	check(facing(player,Vector3.RIGHT), "nearest visible enemy selected")
	near.hp = 0
	loadout._aim_at_nearest_enemy(2.2)
	check(facing(player,Vector3.FORWARD), "dead target replaced immediately")
	near.hp = 100
	near.active = false
	loadout._aim_at_nearest_enemy(2.2)
	check(facing(player,Vector3.FORWARD), "inactive target excluded")
	near.active = true
	near.position.x = 2.21
	await frames(2)
	loadout._aim_at_nearest_enemy(2.2)
	check(facing(player,Vector3.FORWARD), "out of range center excluded")
	near.position.x = 1.5
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(0.2,3,1)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	world.add_child(wall)
	wall.position = Vector3(0.75,1,0)
	await frames(2)
	loadout._aim_at_nearest_enemy(2.2)
	check(facing(player,Vector3.FORWARD), "wall occludes nearer enemy")
	hud.free()
	world.free()
	print("WEEK12_RESULT checks=%d failures=%d" % [checks,failures])
	quit(0 if failures == 0 else 1)
