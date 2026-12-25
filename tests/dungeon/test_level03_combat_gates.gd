extends SceneTree
## 在真实关卡里验证封门两侧的物理移动、视线、弹道和中途重试。
const SCENE = preload("res://scenes/dungeon/level03/Level03Preview.tscn")
const Bolt = preload("res://addons/ziyuan_level03/bone_projectile.gd")
var failures := 0
var checks := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func frames(count: int) -> void:
	for tick in count: await physics_frame

func run() -> void:
	var level := SCENE.instantiate()
	var player: CharacterBody3D = level.get_node("Player")
	root.add_child(level)
	var previous := 0
	for frame in 10:
		var count := level.get_node("Enemies").get_child_count()
		check(count-previous <= 3,"单帧最多预热三名守卫")
		previous = count
		await process_frame
	check(previous == 20,"五个战斗房的名单均已准备")
	for encounter in level._encounters:
		for guard in encounter.get_encounter_enemies():
			check(not guard.is_encounter_active() and guard.is_in_group("enemies"),"未进场的守卫休眠且可被入场保护统一冻结")
			for gate in encounter._gates:
				check(gate in guard.get_collision_exceptions(),"战斗封门不阻碍守卫 "+guard.name+" / "+gate.name)

	player.set_physics_process(false)
	player.global_position = Vector3(-25,0.05,3)
	await frames(3)
	var room: Node = level._encounters[0]
	var gate: StaticBody3D = level.get_node("CombatGates/C1")
	var scout: CharacterBody3D = level.get_node("Enemies/C_Guard1")
	var archer: CharacterBody3D = level.get_node("Enemies/C_Guard3")
	for enemy in room.get_encounter_enemies(): enemy.set_physics_process(false)
	await frames(30)
	check(room._active and level.is_combat_active() and not gate.is_open(),"C 房真实入场并封门")
	var middle := Vector3(-16,0.05,0)
	var inside := middle + Vector3.LEFT*1.05
	var outside := middle + Vector3.RIGHT*1.05
	player.global_position = inside
	check(player.test_move(player.global_transform,outside-inside),"玩家仍然不能穿过战斗封门")
	player.global_position = outside
	scout.global_position = inside
	check(not scout.test_move(scout.global_transform,Vector3.RIGHT*1.25),"守卫可以越过同一扇关闭的门")
	check(scout._can_see(outside),"关闭的门不能截断敌人视线")
	scout.global_position = Vector3(-24,0.05,-3)
	archer.global_position = inside
	var bolt := Bolt.new()
	level.add_child(bolt)
	bolt.global_position = inside + Vector3.UP
	bolt.launch(archer,player,Vector3.RIGHT,2)
	var life: int = player.hp+player.shield
	await frames(15)
	check(player.hp+player.shield < life,"实弹穿过战斗封门击中玩家")
	scout.take_damage(999)
	var survivors: Array = room.get_encounter_enemies()
	check(survivors.size() == 3,"部分击杀仍保留战斗")
	var saved := Vector3(2,0.05,2)
	player.global_position = level.retry_checkpoint(saved)
	await frames(36)
	check(gate.is_open() and not level.is_combat_active() and not archer.is_encounter_active(),"回到检查点后释放封门并暂停敌人")
	player.global_position = Vector3(-25,0.05,3)
	await frames(4)
	check(level.is_combat_active() and archer.is_encounter_active() and survivors == room.get_encounter_enemies(),"重返 C 只恢复原先存活的守卫")
	for guard in survivors: guard.take_damage(999)
	await frames(35)
	check(gate.is_open() and level.get_node("Progress").is_complete(&"C"),"重试清场后门禁与任务同步完成")
	level.queue_free()
	await frames(3)
	print("LEVEL03_COMBAT_GATES: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
