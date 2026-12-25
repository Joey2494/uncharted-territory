extends SceneTree
## 在正式第三关验证四职业按键、敌人受击、奖励、暂停和首领生命周期。
const Profile = preload("res://scripts/integration/player_profile.gd")
const Progress = preload("res://scripts/integration/campaign_progress.gd")
const Catalog = preload("res://addons/ziyuan_level03/catalog.gd")
var host: Node3D
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()
func frames(n := 8) -> void:
	for i in n: await physics_frame
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", message)
func go(point: Vector3) -> void:
	host._player.global_position = point
	host._player.velocity = Vector3.ZERO
	await frames()
	for frame in 80:
		if not host._player.has_meta("arrival_protection") or paused: break
		await physics_frame

## 从窗口派发物理按键，让正式 InputMap 和玩家的输入处理器决定执行哪个动作。
func key_event(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	root.push_input(event)

func tap(key: Key) -> void:
	key_event(key, true)
	key_event(key, false)

func run() -> void:
	if "--capture" in OS.get_cmdline_user_args():
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280, 720)
	var token := "%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	Profile.override_path = "user://tide-enemy-profile-" + token + ".cfg"
	Progress.override_path = "user://tide-enemy-progress-" + token + ".cfg"
	Profile.ensure_loaded()
	Profile.discovered_enemies.assign(preload("res://data/enemy_codex.gd").IDS)
	change_scene_to_file("res://scenes/dungeon/Level03Run.tscn")
	await frames()
	host = current_scene
	var map: Node3D = host._dungeon
	check(host._player.max_hp == 10 and host._player.max_energy == 50, "正式入口保持翻倍后的角色属性，不采用原型实验室属性")
	check(map.get_node("Enemies").get_child_count() == 20, "五个混编战斗房登记二十名正式敌人")
	for room in map.ENEMY_ROSTER:
		var species: Dictionary = {}
		for entry in map.ENEMY_ROSTER[room]: species[entry[0]] = true
		check(species.size() >= 2 and map.ENEMY_ROSTER[room].size() >= 4, "每个战斗房至少四人两种敌人：" + String(room))
	var ids: Array = []
	for enemy in map.get_node("Enemies").get_children():
		ids.append(enemy.enemy_id)
		check(enemy.hp == Catalog.definition(enemy.enemy_id).hp + (0 if enemy.is_boss() else 2) and not enemy.is_encounter_active() and not enemy.take_damage(1), "原始数值与休眠保护：" + enemy.name)
		var shape: CollisionShape3D = enemy.get_node("CollisionShape3D")
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape.shape
		query.transform = shape.global_transform
		query.collision_mask = 1
		check(enemy.get_world_3d().direct_space_state.intersect_shape(query).is_empty(), "出生不嵌入墙、掩体或交互台：" + enemy.name)
	check(Catalog.ENEMIES.keys().all(func(id: String) -> bool: return id in ids), "五种字远敌人均已接入正式地图")
	host._on_run_started()
	host._player._invulnerability_remaining = 1000
	await go(map.get_node("Rooms/C").global_position + Vector3(0, 0.05, 3))
	var axe: Node3D = map.get_node("Enemies/C_Guard1")
	var second: Node3D = map.get_node("Enemies/C_Guard2")
	check(axe.is_encounter_active() and second.is_encounter_active() and not map.get_node("Enemies/E_Guard1").is_encounter_active(), "入 C 只唤醒 C 名单，E 继续休眠")
	axe.apply_control(2.5)
	second.apply_control(2.5)
	await go(axe.global_position + Vector3(0, 0, 1.5))
	host._player.visuals.rotation.y = 0
	var before: int = axe.hp
	var weapons: Node = host._player.get_node("WeaponLoadout")
	var ability: Node = host._player.get_node("CharacterAbility")
	tap(KEY_J)
	check(weapons.slots[weapons.active].id == "traveler" and weapons.slots[weapons.active].cooldown > 0, "旅人按 J 挥短剑")
	await frames(24)
	check(axe.hp == before - 1, "短剑命中骨斧斥候")
	tap(KEY_I)
	check(weapons.slots[weapons.active].id == "rune", "旅人按 I 切至符文短杖")
	await frames(14)
	before = axe.hp
	# The shared loadout owns attacks; K replenishes resources in the current main.
	await frames(30)
	axe.apply_control(3.0)
	var loadout: Node = host._player.get_node("WeaponLoadout")
	check(loadout.slots[loadout.active].id == "rune", "真实 I 已切换至角色专属法杖")
	await frames(20)
	var energy: float = host._player.energy
	tap(KEY_J)
	check(host._player.energy == energy - 5, "符文短杖按 J 发射，基础消耗五点法力")
	await frames(15)
	check(axe.hp == before - 3 and not loadout._ember_ready, "短剑命中积攒余烬，符文弹造成二点基础伤害和一点额外伤害")
	tap(KEY_L)
	check(host._player.energy == host._player.max_energy and ability.cooldown_remaining == 12.0, "旅人按 L 战斗补给，回满所缺法力并进入十二秒冷却")
	# 为 K 补给准备可观察的缺口，和符文弹的独立耗蓝断言分开。
	host._items.add_item(preload("res://data/item_catalog.gd").ENERGY_POTION)
	host._player.spend_energy(25.0)
	energy = host._player.energy
	var potions: int = host._items.energy_potion_count
	tap(KEY_K)
	check(host._player.energy == energy and loadout.cast_lock > 0, "施法后 1.5 秒内不能使用 K 充能")
	await frames(80)
	energy = host._player.energy
	tap(KEY_K)
	check(host._player.energy == minf(energy+host._player.max_energy*0.5,host._player.max_energy) and host._items.energy_potion_count == potions and loadout.charge_remaining == 12.0, "法杖按 K 免费恢复一半法力，进入十二秒冷却")
	check(axe.take_damage(999) and not map.get_node("Progress").is_complete(&"C"), "只击败一名守卫不能提前清场")
	var coins := map.get_node("EnemyRewards").get_child_count()
	check(not axe.take_damage(999) and map.get_node("EnemyRewards").get_child_count() == coins, "重复伤害不会重复生成金币")
	var pickup: Node3D = map.get_node("EnemyRewards").get_child(0)
	await go(pickup.global_position + Vector3(0, 0, 0.8))
	var wallet: int = Profile.coins
	check(pickup.try_collect(host._player) and host._items.gold == 14 and Profile.coins == wallet, "拾取按新数值进入本局金币，永久钱包保持到出口再结算")
	for i in [3,4]: check(map.get_node("Enemies/C_Guard%d" % i).take_damage(999), "击倒混编守卫")
	check(second.take_damage(999) and map.get_node("Progress").is_complete(&"C"), "全部静态守卫死亡后 C 才完成")
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
	await go(map.get_node("Rooms/E").global_position + Vector3(0, 0.05, 3))
	var spike: Node3D = map.get_node("Enemies/E_Guard2")
	spike.apply_control(1)
	var frozen: Vector3 = spike.global_position
	var control: float = spike._control
	host.set_paused(true)
	await create_timer(0.15).timeout
	check(spike.global_position == frozen and spike._control == control and not spike.take_damage(1), "共享暂停冻结敌人、状态计时并拒绝伤害")
	host.set_paused(false)
	for actor in map.get_node("Enemies").get_children():
		if actor.get_meta("room",&"") == &"E" and not actor.is_dead(): actor.take_damage(999)
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
	map._storage = map.Storage.RELEASED
	map.devices.alarm_read = true
	map._refresh_world()
	await go(map.get_node("Rooms/G").global_position + Vector3(0, 0.05, 3))
	var boss: Node3D = host._boss
	check(boss.is_encounter_active() and host._boss_bar.visible and host._boss_bar.title_label.text == "沙缚王", "G 入场显示真实沙缚王血条")
	check(boss.take_damage(boss.max_hp / 2) and boss._phase_two and map._summons.is_empty() and map.get_node("Progress").get_total_enemies(&"G") == 4, "半血只加速招式，Boss 房剩余守卫仍计入清场")
	if "--capture" in OS.get_cmdline_user_args():
		# 测试刚从 E 定点移动到 G；截图从稳定构图开始。
		map.get_node("Camera3D").reset_follow()
		await frames(12)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/ziyuan_level03_boss.png")
	host._player.apply_level03_slow(0.3, 0.6)
	Input.action_press("move_right")
	await frames(2)
	check(is_equal_approx(host._player.velocity.x, host._player.walk_speed * 0.6), "正式角色沙咒减速使用六成移速")
	Input.action_release("move_right")
	var slow: float = host._player._sand_slow_remaining
	host.set_paused(true)
	await create_timer(0.15).timeout
	check(host._player._sand_slow_remaining == slow, "沙咒持续时间随暂停冻结")
	host.set_paused(false)
	await frames(24)
	check(host._player._sand_slow_remaining == 0 and host._player.walk_speed == 5, "减速结束恢复正常属性")
	for i in [2,3,4]: check(map.get_node("Enemies/G_Guard%d" % i).take_damage(999), "击倒沙王守卫")
	var reward_count: int = map.get_node("EnemyRewards").get_child_count()
	check(boss.take_damage(999), "正式首领可死亡")
	await frames(3)
	check(map._summons.is_empty(), "Boss 全程不产生异种援军")
	check(map.get_node("EnemyRewards").get_child_count() == reward_count + 1, "回收援军不额外掉钱，Boss 仅生成一次奖励")
	check(host._boss_defeated and map.get_node("Progress").is_complete(&"G") and not map.is_completion_ready(), "仅预置读毕警报不能绕过撬砖和取机")
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
	await frames(24)
	await go(map.get_node("Rooms/J").global_position)
	host._on_exit_reached()
	check(host.get_run_state() == host.RunState.PLAYING and not map.is_completion_ready(), "Boss 和守卫均死亡仍不能绕过撬砖取机和警报")
	map.stop_run()
	await frames(3)
	check(get_nodes_in_group("l3_hazards").is_empty() and get_nodes_in_group("l3_transient").is_empty(), "停止本局清理该关投射物与临时特效")
	check(map.get_node("Enemies").get_children().filter(func(n: Node) -> bool: return n.has_method("is_encounter_active") and n.is_encounter_active()).is_empty(), "停止本局停用全部存活敌人")
	host.queue_free()
	await frames(3)
	await verify_other_character_skills()
	root.get_node("MusicManager").stop_music()
	await create_timer(0.15).timeout
	print("LEVEL03_ENEMY_INTEGRATION: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

## 三名可解锁角色各自从正式存档选择进入第三关，对同一个已唤醒的敌人验证 L。
func verify_other_character_skills() -> void:
	Profile.set_coins(1000)
	for role: String in ["lan", "iron", "astra"]:
		check(Profile.unlock_character(role) and Profile.set_selected_character(role), role + " 可在隔离存档选择")
		change_scene_to_file("res://scenes/dungeon/Level03Run.tscn")
		await frames()
		host = current_scene
		host._on_run_started()
		check(host._player.character_id == role and host.get_run_state() == host.RunState.PLAYING, role + " 进入第三关")
		host._player._invulnerability_remaining = 1000
		var map: Node3D = host._dungeon
		await go(map.get_node("Rooms/C").global_position + Vector3(0, 0.05, 3))
		var target: Node3D = map.get_node("Enemies/C_Guard2")
		target.apply_control(4.0)
		await go(target.global_position + Vector3.BACK * (6.0 if role == "astra" else 1.5))
		host._player.visuals.rotation.y = 0
		var ability: Node = host._player.get_node("CharacterAbility")
		var weapons: Node = host._player.get_node("WeaponLoadout")
		var hp: int = target.hp
		match role:
			"lan":
				tap(KEY_L)
				check(ability.is_focused(), "游侠按 L 开启专注")
				tap(KEY_J)
				check(is_equal_approx(weapons.slots[0].cooldown, weapons.current().interval / 1.5), "专注提高当前手枪实际射速")
				await frames(12)
				check(target.hp == hp - 1, "专注期间的手枪命中骨斧斥候")
			"iron":
				key_event(KEY_L, true)
				check(ability.is_guarding(), "守卫按住 L 举盾")
				key_event(KEY_L, false)
				check(not ability.is_guarding() and target.hp == hp - 2 and ability.cooldown_remaining > 0, "松开 L 对前方斥候反击并进入冷却")
			"astra":
				tap(KEY_L)
				check(ability.is_casting(), "术士按 L 凝聚引力印记")
				await frames(22)
				check(not get_nodes_in_group("gravity_fields").is_empty() and ability.cooldown_remaining > 0, "凝聚后放置实际引力场并进入冷却")
				await frames(60)
				check(target.hp < hp, "第三关被引力场覆盖的斥候受到周期伤害")
		host.queue_free()
		await frames(3)
