extends SceneTree
## 独立物理试验。剧情与门的触发条件由 test_level02_integration 和 test_level02_route_walk 串行验证。
const MAP = preload("res://scenes/dungeon/level02/Level02.tscn")
const Projectile = preload("res://scenes/skills/creature_projectile.gd")
const Keys = preload("res://scripts/integration/game_controls.gd")
var checks := 0
var failures := 0
var world: Node3D
var player: CharacterBody3D
var weapons: Node3D

func _initialize() -> void:
	preload("res://scripts/integration/player_profile.gd").override_path = "user://mine-probe-%d.cfg" % OS.get_process_id()
	preload("res://scripts/integration/campaign_progress.gd").override_path = "user://mine-progress-%d.cfg" % OS.get_process_id()
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", label)

func frames(amount: int) -> void:
	for i in amount: await physics_frame

func place(point: Vector3) -> void:
	player.velocity = Vector3.ZERO
	player.global_position = point
	player.global_position.y = 0.025

func spawn_budget() -> void:
	var spawns = preload("res://scripts/rendering/frame_spawns.gd")
	var owner := Node.new()
	root.add_child(owner)
	var ticks := {}
	for i in 8:
		spawns.enqueue(root, func() -> void:
			var frame := Engine.get_process_frames()
			ticks[frame] = ticks.get(frame, 0) + 1)
	spawns.enqueue(owner, func() -> void: check(false, "销毁关卡后仍在创建模型"))
	owner.free()
	await frames(6)
	check(ticks.size() == 3 and ticks.values().max() == 3 and ticks.values().min() == 2, "动态模型八次请求分三帧执行，每帧上限 3 次")

func run() -> void:
	await spawn_budget()
	world = MAP.instantiate()
	root.add_child(world)
	check(world.begin_run(), "进入第二关")
	# 单独驱动遭遇，防止切换检查位置时其他房间参战。
	world.set_physics_process(false)
	player = world.player
	weapons = player.get_node("WeaponLoadout")
	await frames(5)
	for id in ["Relay1", "Relay2"]:
		var model := world.get_node("Enemies/" + id + "/Visuals/Model")
		var pieces := model.find_children("*", "MeshInstance3D", true, false)
		var surfaces := 0
		var original: Node = load(model.scene_file_path).instantiate()
		for piece in pieces:
			surfaces += piece.mesh.get_surface_count()
			var joint: Node = original.get_node(NodePath(String(piece.get_parent().name)))
			var expected := 0
			for source in joint.find_children("*", "MeshInstance3D", false, false):
				expected += source.mesh.get_faces().size()
			check(expected>0 and piece.mesh.get_faces().size()==expected, id+" 合批保留完整三角面 "+str(joint.name))
		original.free()
		print(id, " 战斗网格 ", pieces.size(), " 材质面 ", surfaces)
		check(pieces.size() == 9 and surfaces <= 15, id + " 保留八足和身体，合批限制绘制面数")
	await gate_matrix()
	await doorway()
	await brood()
	await pincer()
	await switches()
	await stones()
	world.queue_free()
	await frames(3)
	await root.get_node("MusicManager").stop_music_and_drain()
	print("MINE_PLAYTEST %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func gate_matrix() -> void:
	var gates := world.get_node("Gates").get_children()
	check(gates.size() == 14, "覆盖八间房共十四处门扇")
	var opens := {}
	for gate in gates:
		opens[gate.name] = 0
		gate.opened.connect(func(_id: StringName) -> void: opens[gate.name] += 1)
		check(gate.set_combat_locked(true), str(gate.name) + " 接受闭锁")
		if gate._progression_locked: check(gate.open_gate(), str(gate.name) + " 封场中暂存开门许可")
	await frames(62)
	for gate in gates:
		check(gate.state == gate.State.CLOSED and _both_sides(gate, true), str(gate.name) + " 关闭时双向阻挡")
		check(gate.set_combat_locked(false), str(gate.name) + " 解除封锁")
		# 只在完整打开时撤销碰撞。
		check(_both_sides(gate, true), str(gate.name) + " 抬升初帧双向阻挡")
	await frames(62)
	for gate in gates:
		check(gate.is_open() and _both_sides(gate, false), str(gate.name) + " 开门无残留")
		check(not gate.open_gate() and opens[gate.name] == 1, str(gate.name) + " 只开启一次")
		gate.set_combat_locked(true)
	await frames(1)
	for gate in gates:
		check(_both_sides(gate, true), str(gate.name) + " 战斗落锁首帧即生效")
		gate.set_combat_locked(false)
	await frames(62)
	for gate in gates:
		check(gate.is_open() and _both_sides(gate, false) and opens[gate.name] == 2, str(gate.name) + " 清场二次放行")

func _both_sides(gate: StaticBody3D, solid: bool) -> bool:
	for sign_dir in [-1.0, 1.0]:
		var axis: Vector3 = gate.global_basis.z * sign_dir
		var at := gate.global_position + Vector3.UP * 0.8
		var ray := PhysicsRayQueryParameters3D.create(at - axis, at + axis, 1)
		var hit := gate.get_world_3d().direct_space_state.intersect_ray(ray)
		if solid and hit.get("collider") != gate: return false
		if not solid and not hit.is_empty(): return false
		var from := Transform3D(Basis.IDENTITY, at - axis - Vector3.UP * 0.74)
		if player.test_move(from, axis * 2.0) != solid: return false
	return true

func awake(name: String) -> CharacterBody3D:
	var enemy := world.get_node("Enemies/" + name) as CharacterBody3D
	enemy.process_mode = Node.PROCESS_MODE_INHERIT
	enemy.set_physics_process(false)
	return enemy

func doorway() -> void:
	var gate := world.get_node("Gates/RelayWest")
	var mother := awake("Relay1")
	gate.set_combat_locked(true)
	await frames(2)
	var shots := []
	weapons.fired.connect(func(shot: Node3D) -> void:
		shot.impacted.connect(func(collider: Node) -> void: shots.append(collider)), CONNECT_ONE_SHOT)
	for side in [1.0, -1.0]:
		var axis: Vector3 = Vector3.RIGHT * side
		place(gate.global_position - axis * 0.98)
		player.visuals.rotation.y = -PI / 2.0 * side
		mother.global_position = gate.global_position + axis * 1.01 + Vector3.UP * 0.03
		await frames(3)
		var hp: int = mother.hp
		var vitality: int = player.hp + player.shield
		check(not mother._can_see_target() and mother.test_move(mother.global_transform, -axis * 2.0), "C 门阻挡敌人的视线与移动")
		check(weapons.try_attack(), "门外挥剑")
		var shot := Projectile.new()
		world.add_child(shot)
		shot.global_position = mother.global_position + Vector3.UP * 0.85
		shot.setup(mother, player, -axis, 0)
		await frames(35)
		check(mother.hp == hp and player.hp + player.shield == vitality, "隔门挥剑和蛛丝均不造成伤害")
		check(weapons.try_switch(), "切换短杖")
		await frames(15)
		check(weapons.try_attack(), "隔门发射短杖")
		await frames(52)
		check(mother.hp == hp, "隔门法术不掉血")
		check(weapons.try_switch(), "切回短剑")
		await frames(15)
	check(not shots.is_empty() and shots[0] == gate, "短杖弹体实际撞到 C 门")
	gate.set_combat_locked(false)
	await frames(60)

func brood() -> void:
	var mothers := [awake("Relay1"), awake("Relay2")]
	check(mothers[0].hp == 40 and mothers[1].hp == 40, "同场两只母蛛各 40 点生命")
	place(world.get_node("Devices/Relay").global_position + Vector3(-1.6, 0, 1))
	for i in 2:
		mothers[i].global_position = player.global_position + Vector3(6.5 if i else -6.5, 0, 0)
	check(weapons.try_switch() and weapons.current().name == "符文短杖", "实际装备短杖")
	var hits := [0]
	for i in 5:
		var baby := Projectile.new()
		world.get_node("Enemies").add_child(baby)
		baby.global_position = player.global_position + Vector3((i - 2) * 0.12, 0.22, -4)
		baby.setup(mothers[0], player, Vector3.BACK, 1)
		baby.died.connect(func() -> void: hits[0] += 1)
		await frames(36)
		check(baby._spell_target.collision_layer == 512 and is_equal_approx(baby._spell_target.get_child(0).shape.radius, 0.27), "专属法术球半径 0.27")
		check(weapons.try_attack(), "核心旁发射第 %d 发短杖" % (i+1))
		await frames(52)
	print("符文短杖命中幼蛛 %d/5" % hits[0])
	check(hits[0] >= 4, "五次迎面幼蛛至少四次真实击杀")
	check(weapons.try_switch(), "切回剑")
	await frames(18)
	# 让幼蛛停留现场，模拟没有及时清掉第一波的情况，独立推进两只母蛛的计时。
	var releases := []
	var peak := 0
	var overlap := false
	for i in 2:
		mothers[i]._cooldown = 0.0
	for tick in 260:
		for i in 2:
			var mother: Node = mothers[i]
			var was_charging: bool = mother._charging
			mother._physics_process(0.1)
			if was_charging and not mother._charging:
				releases.append([tick, i])
				check(mother._recovering >= 3.0, "召唤后完整三秒硬直")
				var old: int = mother.hp
				check(mother.take_blade_damage(1) and mother.hp == old - 1, "硬直时剑击对本体正常造成伤害")
			if mothers[0]._charging and mothers[1]._charging: overlap = true
		peak = maxi(peak, get_nodes_in_group("broodlings").size())
	print("母蛛释放记录（每步 0.1 秒） ", releases, " 同场峰值 ", peak)
	check(not overlap and peak == 4 and releases.size() == 2, "召唤不重叠且达到四只后停止")
	if releases.size() == 2:
		check(releases[0][1] != releases[1][1] and releases[1][0] - releases[0][0] >= 80, "两只母蛛交替且相隔至少八秒")
	var shell: Node = mothers[0]
	shell._recovering = 0.0
	var initial: int = shell.hp
	for strike in 3: shell.take_blade_damage(1)
	check(shell.hp == initial and shell._cracks == 3, "甲壳累计三次普通剑击")
	check(shell.take_blade_damage(1) and shell.hp == initial-1 and shell._cracks == 0,"第四击破甲")
	for cast in 3: shell.take_bolt_damage(2,"rune")
	check(shell.hp == initial-7 and shell._runes == 3, "前三发短杖正常伤害")
	check(shell.take_bolt_damage(2,"rune") and shell.hp == initial-11,"第四发短杖过载")
	shell.take_blade_damage(1)
	check(shell._runes == 0, "切回剑击解除蓄电")
	for mother in mothers:
		mother.cancel_combat()
		mother.process_mode = Node.PROCESS_MODE_DISABLED
	await frames(3)
	check(get_nodes_in_group("broodlings").is_empty(), "退出战斗立即清理幼蛛")

func pincer() -> void:
	var boss: CharacterBody3D = world.boss
	boss.process_mode = Node.PROCESS_MODE_INHERIT
	boss.set_physics_process(false)
	await frames(2)
	var original: int = boss.hp
	for claw in boss._claws:
		check(claw.take_hit_at(10, claw.global_position + Vector3.BACK) and claw._number.visible and claw._number.text == "−3.0", "左右钳均显示传导伤害")
	check(original - boss.hp == 6, "两钳各十点合计传导六点")
	var target: Node3D = boss._claws[0]
	var away := target.global_position - boss.global_position
	away.y = 0
	place(target.global_position + away.normalized() * 1.65)
	await frames(36)
	var hp: int = boss.hp
	check(weapons.try_attack(), "隔钳距离使用旅人短剑")
	await frames(16)
	check(boss.hp == hp - 1 and target.get_node("ClawDamage").visible, "挥剑命中钳子并即时扣血")
	check(boss.begin_attack(boss.Attack.PINCER), "双钳进入攻击前摇")
	place(boss.global_position + Vector3.FORWARD * 9)
	await frames(2)
	boss._physics_process(0.8)
	boss._tick_tail_strike(0.5)
	check(boss.state == boss.State.RECOVER and boss._remaining >= 0.6 and boss._strike_receivers.is_empty(), "双钳落空后至少 0.6 秒硬直")
	boss.process_mode = Node.PROCESS_MODE_DISABLED

func switches() -> void:
	var dispatch: Node3D = world.dispatch
	dispatch.ticket = true
	for i in 3:
		var post: Node3D = dispatch.switch_points[i]
		post.enabled = true
		place(post.global_position + Vector3.BACK)
		await frames(17)
		var material: BaseMaterial3D = dispatch._wall.get_node("CavernRock/RockFaceAndStalactites").get_active_material(0)
		check(is_equal_approx(material.albedo_color.a, 0.3), "%d 号岔前景不透明度 30%%" % (i+1))
		var prompt: String = post.get_interaction_prompt()
		check(post.has_meta("interaction_anchor") and post.get_meta("interaction_anchor").y > 2.5
			and prompt.contains(Keys.key("interact")) and prompt.contains("%d 号岔" % (i+1)), "真实交互目标提供道岔上方的按键与编号")
		check(dispatch.signals[i].text.contains("已关闭"),"接通前状态文字")
		for wall in dispatch._foreground_walls:
			if wall == dispatch._wall: continue
			var front: MeshInstance3D = wall.find_children("*","MeshInstance3D",true,false).front()
			check(is_zero_approx(front.get_active_material(0).albedo_color.a), "相邻岩顶让出视线")
		var before: Color = dispatch.outlines[i].albedo_color
		check(post.try_interact(player) and before != dispatch.outlines[i].albedo_color, "道岔交互后描边变色")
		check(dispatch.signals[i].text.contains("已接通"),"接通后状态文字")
	place(Vector3(14,0.05,-51))
	world.get_node("Camera3D").reset_follow()
	await frames(32)
	for wall in dispatch._foreground_walls:
		check(not wall.is_in_group("mine_switch_foreground"),"离开后解除道岔专用淡出")

func move(direction: Vector3) -> void:
	for key in ["move_forward","move_backward","move_left","move_right"]: Input.action_release(key)
	if absf(direction.x) > 0.01: Input.action_press("move_right" if direction.x > 0 else "move_left")
	if absf(direction.z) > 0.01: Input.action_press("move_backward" if direction.z > 0 else "move_forward")

func stones() -> void:
	for id in ["Arrival", "Hub"]:
		var outcrops := world.get_node("Regions/" + id + "/Geometry/Outcrops")
		var fragments := 0
		for rock: StaticBody3D in outcrops.get_children():
			check((rock.collision_layer & player.collision_mask) != 0, "石块与角色同一阻挡层")
			if not rock.has_node("Footprint"): continue
			fragments += 1
			for i in 8:
				var axis := Vector3.RIGHT.rotated(Vector3.UP, i * PI / 4)
				var probe := PhysicsRayQueryParameters3D.create(rock.global_position + axis, rock.global_position, 1)
				check(rock.get_world_3d().direct_space_state.intersect_ray(probe).get("collider") == rock, "地表岩石八方向可碰撞")
		check(fragments > 0, id + " 地表大石已绑定凸包")
	for name in ["West", "East"]:
		var center: Vector3 = world.get_node("Cover/" + name).global_position
		center.y = 0.025
		for i in 8:
			var axis := Vector3.RIGHT.rotated(Vector3.UP, i * PI / 4)
			for dodge in [false, true]:
				place(center + axis * 2.4)
				await frames(6)
				move(-axis)
				if dodge:
					player._dodge_cooldown_remaining = 0
					check(player.try_dodge(), "真实触发翻滚")
				var nearest := INF
				for frame in 28:
					await physics_frame
					nearest = minf(nearest, player.global_position.distance_to(center))
				move(axis)
				await frames(16)
				move(Vector3.ZERO)
				check(nearest > 1.0 and player.global_position.distance_to(center) > 1.9, "%s 第 %d 向%s不穿入并可原路离开" % [name, i+1, "翻滚" if dodge else "走入"])
	# 紧贴南侧岩沿持续输入，超过 0.5 秒后至少触发一次安全退让。
	place(Vector3(0, 0.025, 0.1))
	await frames(6)
	move(Vector3.BACK)
	var freed := false
	for i in 62:
		await physics_frame
		world._recovery.step(world, player, 1.0/60.0)
		if world._recovery.displaced: freed = true
	move(Vector3.ZERO)
	check(freed and world.get_current_room_id() == world.ARRIVAL, "贴岩壁停滞 0.5 秒后仍在原房间脱困")
