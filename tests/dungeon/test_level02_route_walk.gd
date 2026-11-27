extends SceneTree
## 从出生点连续用方向键走完三条路线，不穿门传送；只用伤害接口隔离战斗难度。
const RUN := "res://scenes/dungeon/Level02Run.tscn"
const Profile := preload("res://scripts/integration/player_profile.gd")
const Campaign := preload("res://scripts/integration/campaign_progress.gd")
const MOVES := [&"move_left", &"move_right", &"move_forward", &"move_backward"]
var map: Node3D
var player: CharacterBody3D
var puzzle: Node3D
var feedback := ""
var power_events := 0
var exit_events := 0
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	Profile.override_path = "user://cave-walk-profile-%d.cfg" % Time.get_ticks_usec()
	Campaign.override_path = "user://cave-walk-campaign-%d.cfg" % Time.get_ticks_usec()
	root.size = Vector2i(720, 720)
	for route in ["主线直通", "先探断电档案室", "回环修复领奖"]:
		var host: Node = load(RUN).instantiate()
		root.add_child(host)
		map = host.get_node("DungeonTest")
		player = map.get_node("Player")
		puzzle = map.get_node("EnergyRelayPuzzle")
		power_events = 0
		exit_events = 0
		map.feedback.connect(func(message: String) -> void: feedback = message)
		map.relay_powered.connect(func() -> void: power_events += 1)
		map.exit_reached.connect(func() -> void: exit_events += 1)
		host._on_run_started()
		player._invulnerability_remaining = 1000
		await walk(0, -20)
		await defeat(["Enemies/Hub1", "Enemies/Hub2"])
		await walk(0, -26)
		await visible_from_here("Devices/WestPanel/Caption")
		if route == "先探断电档案室":
			await walk(-7, -26)
			await interact("Devices/WestPanel")
			check(feedback.contains("东线") and not map.relay_activated, "西口可检查东线来源")
			await walk(-28, -26)
			await walk(-31, -24.6)
			await interact("EnergyRelayPuzzle/CoreRack")
			check(feedback.contains("东侧") and puzzle.get_core_count(&"rack") == 2, "提前到达可原路撤回")
			await walk(-30, -26)
		await walk(23, -26)
		await defeat(["Enemies/Relay1", "Enemies/Relay2"])
		await walk(28, -27.65)
		await visible_from_here("Signs/CoreReturnLine")
		await interact("Devices/Relay")
		await frames(4)
		var lit: Material = map.get_node("Paths/Vault").material_override
		check(map.get_node("WestFeeder/CoreElbow").material_override == lit and map.get_node("Paths/Archive").material_override != lit, "回线由近及远供电")
		await frames(65)
		await interact("Devices/Relay")
		check(power_events == 1 and map.get_node("RouteBeacons/ArchiveApproach/Lamp").material_override == lit, "撤回演示能源保持西口亮灯且不重发")
		await walk(29.25, -27.65)
		await walk(29.25, -31.1)
		await walk(28, -33)
		await walk(28, -45)
		await walk(21, -45)
		await defeat(["Enemies/Antechamber1", "Enemies/Antechamber2", "Enemies/Antechamber3"])
		if route == "回环修复领奖":
			await walk(8, -45)
			await walk(8, -44.25)
			await visible_from_here("Signs/AntechamberFork")
			await interact("Devices/Shortcut")
			check(map.shortcut_unlocked, "回环由前厅实际拉开")
			await walk(7, -45)
			await walk(0, -45)
			await walk(0, -41.9)
			await interact("Supplies/ReturnLoopPotion")
			await walk(0, -26)
			await walk(-7, -26)
			await interact("Devices/WestPanel")
			check(feedback.contains("已通电"), "西口回访能辨认供电")
			await walk(-28, -26)
			await visible_from_here("EnergyRelayPuzzle/CoreRack/Core1")
			await visible_from_here("EnergyRelayPuzzle/ReceiverA/Signal")
			await visible_from_here("EnergyRelayPuzzle/ReceiverB/Signal")
			await repair_and_claim()
			await walk(-34, -34)
			await walk(-34, -29)
			await walk(-34, -26)
			await walk(0, -26)
			await walk(0, -45)
		await walk(14, -45)
		await walk(14, -60)
		await defeat(["Boss"])
		# 门体升起后走入 Area3D，首次触及出口便会冻结角色。
		await walk(14, -90, true)
		check(exit_events == 1 and host.get_run_state() == host.RunState.VICTORY, route + " 真实出口结算一次并进入胜利界面")
		if route != "回环修复领奖":
			check(puzzle.get_state() == puzzle.State.READY, "可跳过整条奖励支线")
		print("LEVEL02_WALK ", route, " exit=", exit_events, " puzzle=", puzzle.get_state())
		host.queue_free()
		paused = false
		await process_frame
	root.get_node("MusicManager").stop_music()
	print("LEVEL02_ROUTE_WALK: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

## 错配两把锁后回收一枚走临时桥；沿独立步道返回，满包后再用同一个奖励点重试。
func repair_and_claim() -> void:
	await walk(-31, -24.6)
	await interact("EnergyRelayPuzzle/CoreRack")
	await walk(-31, -30)
	await walk(-35.55, -30)
	await interact("EnergyRelayPuzzle/ReceiverA")
	await walk(-32.45, -30)
	await interact("EnergyRelayPuzzle/ReceiverB")
	check(feedback.contains("接头仍分离") and not puzzle.is_maintenance_connected(), "双锁错配指出物理断点")
	var lead := puzzle.get_node("Circuit/ReceiverLead") as MeshInstance3D
	var tail := puzzle.get_node("Circuit/GateLead") as MeshInstance3D
	check(lead.material_override != tail.material_override, "检修断点前侧带电、背侧熄灭")
	await walk(-35.55, -30)
	await interact("EnergyRelayPuzzle/ReceiverA")
	await walk(-34.8, -27.42)
	await interact("EnergyRelayPuzzle/BridgeSocket")
	await walk(-34.8, -26.22)
	await walk(-40.45, -26.22)
	await walk(-40.45, -28.2)
	await interact("EnergyRelayPuzzle/Lever")
	await walk(-40.45, -21.85)
	await walk(-34.8, -21.85)
	await walk(-34.8, -27.42)
	await interact("EnergyRelayPuzzle/BridgeSocket")
	check(feedback.contains("步道仍可通行") and not puzzle.get_node("PoweredPassage/Deck").visible and puzzle.get_node("MechanicalPassage/Deck").visible, "断电的桥旁仍有独立机械步道")
	await visible_from_here("EnergyRelayPuzzle/PassageLabels/BridgeState")
	await visible_from_here("EnergyRelayPuzzle/PassageLabels/WalkwayState")
	await walk(-35.55, -30)
	await interact("EnergyRelayPuzzle/ReceiverA")
	await frames(65)
	check(lead.material_override == tail.material_override and map.get_node("Gates/Vault").is_open(), "检修接通点亮下游并开启档案门")
	await walk(-34, -30)
	await walk(-34, -50.65)
	var inventory = player.get_node("ItemInventory")
	inventory.energy_potion_count = inventory.Catalog.MAX_STACK
	await interact("EnergyRelayPuzzle/Reward")
	check(feedback.contains("空间不足") and puzzle.get_state() == puzzle.State.OPEN, "满包保留整份奖励")
	inventory.energy_potion_count = 0
	await interact("EnergyRelayPuzzle/Reward")
	check(puzzle.get_state() == puzzle.State.CLAIMED and inventory.rune_count == 1, "回收容量后可在原地领奖")

func defeat(paths: Array) -> void:
	await frames(3)
	for path: String in paths:
		check(map.get_node(path).take_damage(999), "真实伤害结束战斗 " + path)
	await frames(65)

func interact(path: String) -> void:
	var control: Node3D = map.get_node(path)
	check(player.get_node("ItemInventory")._get_nearest_interaction_target() == control, "最近可达的交互目标 " + path)
	# 满包也会经过正式的 E 键选择；此处不把拒绝入包当作测试失败。
	var event := InputEventAction.new()
	event.action = &"interact"
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)
	await frames(2)

## 以角色停下后的正式镜头核验可见性，实体墙与门均参与遮挡射线。
func visible_from_here(path: String) -> void:
	await frames(28)
	var camera: Camera3D = map.get_node("Camera3D")
	var target: Node3D = map.get_node(path)
	var point := target.global_position
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, point, 1, [player.get_rid()])
	var hit := map.get_world_3d().direct_space_state.intersect_ray(query)
	check(target.is_visible_in_tree() and camera.is_position_in_frustum(point) and hit.is_empty(), "方窗现场视线 " + path + " " + str(hit.get("collider", "")))

func walk(x: float, z: float, stop_at_exit := false) -> void:
	var goal := Vector2(x, z)
	for frame in 900:
		var offset := goal - Vector2(player.position.x, player.position.z)
		if offset.length() < 0.14 or (stop_at_exit and exit_events > 0):
			stop_walking()
			await frames(2)
			return
		stop_walking()
		var direction := offset.normalized()
		if absf(direction.x) > 0.03:
			Input.action_press(&"move_right" if direction.x > 0 else &"move_left", absf(direction.x))
		if absf(direction.y) > 0.03:
			Input.action_press(&"move_backward" if direction.y > 0 else &"move_forward", absf(direction.y))
		await physics_frame
	stop_walking()
	check(false, "无法实走至 %s，停在 %s" % [goal, player.position])
	quit(1)

func stop_walking() -> void:
	for action: StringName in MOVES:
		Input.action_release(action)

func frames(count: int) -> void:
	for frame in count:
		await physics_frame

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", message)
