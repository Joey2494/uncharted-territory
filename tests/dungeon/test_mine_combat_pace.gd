extends SceneTree
## 从 C 西门起计。以基础骑士实战，不加无敌，不修改 C 房血量，不跳过移动或武器冷却。
const Map = preload("res://scenes/dungeon/level02/Level02.tscn")
const STEP := 60
var world: Node3D
var player: CharacterBody3D
var attacks := 0
var dodges := 0
var shots := 0
var rolls := []
var elapsed := 0
var peak := 0
var kite := OS.get_cmdline_user_args().has("--kite")
# 三种打法都记录时长和输出窗口。--kite 在短杖充能冷却时使用旅人的战斗补给。
var mixed := not kite and not OS.get_cmdline_user_args().has("--rush")

func _initialize() -> void:
	preload("res://scripts/integration/player_profile.gd").override_path = "user://pace-%d.cfg" % OS.get_process_id()
	preload("res://scripts/integration/campaign_progress.gd").override_path = "user://pace-run-%d.cfg" % OS.get_process_id()
	run.call_deferred()

func move(axis: Vector3) -> void:
	for action in ["move_forward", "move_backward", "move_left", "move_right"]: Input.action_release(action)
	if absf(axis.x) > 0.01: Input.action_press("move_right" if axis.x > 0 else "move_left", absf(axis.x))
	if absf(axis.z) > 0.01: Input.action_press("move_backward" if axis.z > 0 else "move_forward", absf(axis.z))

func drive() -> void:
	var gear := player.get_node("WeaponLoadout")
	var next := Vector3.ZERO
	var nearest := INF
	var danger := false
	var baby := false
	var exposed := false
	for actor in world.get_node("Enemies").get_children():
		if not actor is CharacterBody3D or not actor.can_process() or actor.is_dead(): continue
		var offset: Vector3 = actor.global_position - player.global_position
		offset.y = 0
		var distance := offset.length()
		if actor.collision_layer == 0: continue
		if distance < nearest:
			nearest = distance
			next = offset.normalized()
			baby = actor.is_in_group("broodlings")
			exposed = actor.get("_recovering") != null and actor._recovering > 0.0
		var swing := actor.get_node_or_null("MeleeAttack")
		if swing and swing.is_attacking() and distance < 2.0 and swing._elapsed < swing.windup_duration and swing._elapsed + .2 >= swing.windup_duration:
			danger = true
	if not is_finite(nearest):
		move(Vector3.ZERO)
		return
	if danger:
		move(next.rotated(Vector3.UP, PI/2))
		if player.try_dodge():
			dodges += 1
			return
	# 压到近战距离后挥剑，迎面幼蛛或距离较远时切换短杖，法力不足自动靠近。
	if player.energy < 5.0 and gear.replenishment_block_reason().is_empty():
		gear.try_replenish()
	if kite and player.energy < 5.0:
		player.get_node("CharacterAbility").try_activate()
	var ranged: bool = (baby or nearest > 3.6) and player.energy >= 5.0
	var heading := next if nearest > 1.6 else Vector3.ZERO
	if kite or (mixed and not exposed):
		# 远程打法围绕目标走位，法力不足且被贴身时用短剑自保。
		ranged = player.energy >= 5.0 or nearest > 2.2
		var side := next.rotated(Vector3.UP, PI/2)
		var push := clampf((nearest - 4.5) / 1.5, -1.0, 1.0)
		heading = (next * push + side * 0.65).normalized()
	move(heading)
	if gear.active != int(ranged): gear.try_switch()
	if nearest <= gear.current().range and player.energy >= gear.cost() and gear.try_attack():
		attacks += 1
		if gear.active == 1: shots += 1

func run() -> void:
	world = Map.instantiate()
	root.add_child(world)
	player = world.player
	world.begin_run()
	player.global_position = Vector3(0, .05, -26)
	for i in 5: await physics_frame
	for id in ["Hub1", "Hub2"]: world.get_node("Enemies/" + id).take_damage(999)
	for i in 60: await physics_frame
	for id in ["Relay1", "Relay2"]:
		world.get_node("Enemies/" + id).attack_resolved.connect(func(kind: int, _index: int) -> void:
			if kind == 1: rolls.append(elapsed))
	player.global_position = Vector3(18.6, .05, -26)
	player.velocity = Vector3.ZERO
	var quiet := 0
	var last_end := -1000
	var windows := 0
	var missing := 0
	while elapsed < 240 * STEP and not player.is_dead() and not world.is_room_complete(world.RELAY):
		await physics_frame
		elapsed += 1
		if elapsed % 6 == 0: drive()
		var size := get_nodes_in_group("broodlings").size()
		peak = maxi(peak, size)
		quiet = quiet + 1 if size <= 2 else 0
		if quiet >= 3 * STEP: last_end = elapsed
		if elapsed >= 10 * STEP:
			windows += 1
			# 一段完整 3 秒的连续窗口需结束在最近 7 秒内。
			if last_end < elapsed - 7 * STEP: missing += 1
		if elapsed % (20 * STEP) == 0:
			print("C %d s position=%s hp=%d shield=%d attacks=%d enemies=%d" % [
				elapsed / STEP, player.global_position, player.hp, player.shield, attacks, world.progress.get_remaining_enemies(world.RELAY)])
	move(Vector3.ZERO)
	var clear: bool = world.is_room_complete(world.RELAY)
	var timed := elapsed >= 120 * STEP and elapsed <= 180 * STEP
	print("MINE_PACE mixed=",mixed," kite=%s clear=%s seconds=%.2f 120-180s=%s hp=%d shield=%d attacks=%d staff=%d dodge=%d peak=%d rolling_windows=%d missed=%d releases=%s" % [
		kite, clear, elapsed / float(STEP), timed, player.hp, player.shield, attacks, shots, dodges, peak, windows, missing, rolls])
	world.queue_free()
	for i in 4: await physics_frame
	await root.get_node("MusicManager").stop_music_and_drain()
	quit(0 if clear and peak <= 8 else 1)
