extends SceneTree
## 从出生点连续用方向键走完三条路线，不穿门传送；只用伤害接口隔离战斗难度。
const Dispatch = preload("res://tests/dungeon/dispatch_steps.gd")
const SurveySteps = preload("res://tests/dungeon/archive_survey_steps.gd")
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
var walk_ticks := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(720, 720)
	for route in ["主线直通", "先探断电档案室", "回环勘验领奖"]:
		# Each route covers a first visit. A previous settlement would suppress its four required pages.
		var prefix := "user://cave-walk-%d-%d-" % [OS.get_process_id(),Time.get_ticks_usec()]
		Profile.override_path = prefix + "profile.cfg"
		Campaign.override_path = prefix + "campaign.cfg"
		var host: Node = load(RUN).instantiate()
		root.add_child(host)
		map = host.get_node("DungeonTest")
		player = map.get_node("Player")
		puzzle = map.get_node("EnergyRelayPuzzle")
		power_events = 0
		exit_events = 0
		walk_ticks = 0
		map.feedback.connect(func(message: String) -> void: feedback = message)
		map.relay_powered.connect(func() -> void: power_events += 1)
		map.exit_reached.connect(func() -> void: exit_events += 1)
		host._on_run_started()
		player._invulnerability_remaining = 1000
		check(player.global_position.distance_to(map.get_node("Gates/Arrival").global_position) < 3.0, "出生就能看见入口门与补给")
		await walk(0, -20)
		await defeat(["Enemies/Hub1", "Enemies/Hub2"])
		await walk(0, -26)
		await visible_from_here("Devices/WestPanel/Caption")
		if route == "先探断电档案室":
			await walk(-7, -26)
			await interact("Devices/WestPanel")
			check(feedback.contains("东线") and not map.relay_activated, "西口可检查东线来源")
			await walk(-28, -26)
			await walk(-29, -25.4)
			await walk(-34, -25.4)
			await interact("EnergyRelayPuzzle/SurveyBench")
			check(feedback.contains("东侧") and puzzle.get_state() == puzzle.State.SUPPLY_OFF and not puzzle.is_modal_open(), "断电时读到勘验台供电线索并可原路撤回")
			await walk(-29, -25.4)
		await walk(23, -26)
		await defeat(["Enemies/Relay1", "Enemies/Relay2"])
		await walk(24, -23.1)
		await interact(str(map.get_path_to(map.dispatch.nest)))
		await walk(28, -27.65)
		await visible_from_here("Signs/CoreReturnLine")
		await interact("Devices/Relay")
		check(Dispatch.wire(map),"转动三块残片试通电")
		await frames(4)
		var lit: Material = map.get_node("Paths/Vault").material_override
		check(map.get_node("WestFeeder/CoreElbow").material_override == lit and map.get_node("Paths/Archive").material_override != lit, "回线由近及远供电")
		await frames(65)
		await interact("Devices/Relay")
		check(power_events == 1 and feedback.contains("供电稳定") and map.get_node("RouteBeacons/ArchiveApproach/Lamp").material_override == lit, "再次检查导能核心，西口灯保持点亮且供电事件只发一次")
		if route == "回环勘验领奖":
			await walk(28, -33)
			await walk(28, -45)
			await walk(21, -45)
			await defeat(["Enemies/Antechamber1", "Enemies/Antechamber2", "Enemies/Antechamber3"])
			check(not map.get_node("Gates/AntechamberNorth").is_open(),"无调度单前厅北门仍锁")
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
		else:
			await walk(27,-26)
			await walk(0,-26)
		await walk(-7, -26)
		await interact("Devices/WestPanel")
		check(feedback.contains("取样灯已亮"), "西口回访能辨认供电")
		await walk(-28, -26)
		await survey_and_claim(route == "回环勘验领奖")
		await walk(-32.3, -50.65)
		await walk(-32.3, -53.6)
		await walk(-34, -53.6)
		await interact(str(map.get_path_to(map.dispatch.cabinet)))
		check(Dispatch.issue(map),"调配末班出库量")
		await walk(-32.3, -53.6)
		await walk(-32.3, -52)
		await walk(-22.5, -52)
		await walk(-22.5, -45)
		await walk(7, -45)
		if route != "回环勘验领奖":
			await defeat(["Enemies/Antechamber1", "Enemies/Antechamber2", "Enemies/Antechamber3"])
		await walk(14,-45)
		await walk(14,-41.2)
		await interact(str(map.get_path_to(map.dispatch.switch_points[1])))
		await walk(14,-50.36)
		await interact(str(map.get_path_to(map.dispatch.terminal)))
		check(map.dispatch.checked,"持票核验道岔后开门")
		await walk(14, -60)
		await defeat(["Boss"])
		# 门体升起后走入 Area3D，首次触及出口便会冻结角色。
		await walk(14, -90, true)
		check(exit_events == 1 and host.get_run_state() == host.RunState.VICTORY, route + " 真实出口结算一次并进入胜利界面")
		if route != "回环勘验领奖":
			check(puzzle.get_state() == puzzle.State.OPEN, "可跳过样本库补给")
		print("LEVEL02_WALK ", route, " exit=", exit_events, " puzzle=", puzzle.get_state(), " walking_ticks=", walk_ticks)
		host.queue_free()
		paused = false
		await process_frame
	await root.get_node("MusicManager").stop_music_and_drain()
	print("LEVEL02_ROUTE_WALK: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

## 真实 E 读取铸牌、展开勘验台；试错后选取样层，再穿过库门检验满包重领。
func survey_and_claim(claim: bool) -> void:
	await walk(-29, -23)
	await walk(-35.5, -21.8)
	await visible_from_here("EnergyRelayPuzzle/SurveyPlate/Caption")
	await interact("EnergyRelayPuzzle/SurveyPlate")
	check(feedback.contains("井口到井底"), "铸牌给出排样方向")
	await walk(-34, -25.4)
	await visible_from_here("EnergyRelayPuzzle/SurveyBench/Signal")
	await interact("EnergyRelayPuzzle/SurveyBench")
	check(puzzle.is_modal_open(), "台前按 E 打开岩芯勘验面板")
	check(not puzzle.test_fit() and not puzzle.get_survey_status().bad_joints.is_empty(), "错位试接标出实际断口")
	check(SurveySteps.align(puzzle), "换位和翻面后可接通两道纹理")
	check(not puzzle.choose_drawer(0) and puzzle.is_modal_open() and not map.get_node("Gates/Vault").is_open(), "错取浅层仍可重选，实体库门保持关闭")
	check(puzzle.choose_drawer(1) and not puzzle.is_modal_open(), "中层留样匹配后收起面板")
	await frames(65)
	check(puzzle.get_state() == puzzle.State.OPEN and map.get_node("Gates/Vault").is_open(), "升门完成后才允许进入样本库")
	await walk(-31, -25.4)
	await walk(-31, -30)
	await walk(-34, -30)
	await walk(-34, -50.65)
	if not claim: return
	var inventory = player.get_node("ItemInventory")
	inventory.guard_count = inventory.Catalog.MAX_STACK
	await interact("EnergyRelayPuzzle/Reward")
	check(feedback.contains("空间不足") and puzzle.get_state() == puzzle.State.OPEN, "满包保留整份奖励")
	inventory.guard_count = 0
	await interact("EnergyRelayPuzzle/Reward")
	check(puzzle.get_state() == puzzle.State.CLAIMED and inventory.guard_count == 1, "回收容量后可在原地领奖")

func defeat(paths: Array) -> void:
	await frames(3)
	for i in 90:
		if not player.has_meta("arrival_protection"): break
		await physics_frame
	await physics_frame
	for path: String in paths:
		check(map.get_node(path).take_damage(999), "真实伤害结束战斗 " + path)
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, map.get_parent())
	await frames(65)

func interact(path: String) -> void:
	var control: Node3D = map.get_node(path)
	var nearby: Node = player.get_node("ItemInventory")._get_nearest_interaction_target()
	check(nearby == control, "最近可达的交互目标 %s，实际为 %s" % [path, nearby])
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
		walk_ticks += 1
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
