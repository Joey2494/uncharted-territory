extends SceneTree
## 实走仪仗路和遮光路。对照抽光、密室奖励、王冠与出口状态。

const SCENE := "res://scenes/dungeon/level05/Level05Whitebox.tscn"
const MOVES := [&"move_left", &"move_right", &"move_forward", &"move_backward"]
var world: Node3D
var player: CharacterBody3D
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not ResourceLoader.exists(SCENE):
		push_error("缺少可独立运行的第五关场景")
		quit(1)
		return
	root.size = Vector2i(1280, 800)
	for east in [true, false]:
		world = load(SCENE).instantiate()
		root.add_child(world)
		player = world.get_node("Player")
		await walk(0, 16.1)
		await use()
		check(world._message.contains("未找到生还者"), "搜救碑交代失踪者的线索")
		await walk(0, 8.5)
		check(world.room_at_player() == &"B", "从搜救碑步行进入分岔")
		await walk(0, 6.0)
		await use()
		check(world.lamp_lit, "E 点燃引路灯")
		await walk(0, 8.5)
		if east:
			await capture("01-courtyard")
			await walk(13, 8.5)
			await use()
			check(world.gallery.target_x == 17, "南端绞盘移至外侧轨道")
			await walk(17, 8.5)
			var vitals: int = player.hp + player.shield
			await walk(17, 2.5)
			await capture("03-gallery")
			await frames(270)
			check(player.hp + player.shield == vitals, "沿移动闸的投影通过抽光区不受伤")
			check(not world._west_started, "走东路不会激活西厅战斗")
			await walk(15, 2.5)
			await frames(270)
			check(player.hp + player.shield < vitals, "离开闸影时真实抽光扣血")
			await walk(17, 2.5)
			await walk(21, 2.5)
			await walk(21, 3.7)
			await use()
			check(world.gallery.target_x == 13, "进入救援龛换轨，越过北侧落石")
			await walk(21, 1.6)
			await use()
			await use()
			var cache := get_nodes_in_group("item_pickups").filter(func(item: Node) -> bool:
				return item.get_meta("reward_source", "") == "l5_rescue_cache")
			check(world.cache_opened and cache.size() == 1, "救援龛可从侧向绕入，重复交互不重复发奖")
			await walk(21, 2.5)
			await walk(17, 2.5)
			await walk(13, 2.5)
			await walk(13, -8.7)
			await walk(13, -12.5)
		else:
			await walk(-16, 8.5)
			await walk(-16, 4)
			check(is_instance_valid(world.guard), "只有西路唤醒仪仗厅守卫")
			await capture("02-west")
			var guard: Node = world.guard
			guard.take_damage(999)
			await physics_frame
			await walk(-13, 4)
			await walk(-13, -5)
			await walk(-14, -5)
			await walk(-14, -13)
		await walk(-2.5, -12.5)
		check(world.room_at_player() == &"D", "两条路单独通到合流厅")
		if east:
			await walk(-14, -11)
			await use()
			check(not is_instance_valid(world._west_gate) and not world._west_started, "东路抵达后可从反面开西闸，无需补打西厅")
			await walk(-2.5, -12.5)
		await walk(-2.5, -23)
		await use()
		await walk(-2.5, -24)
		check(world.throne.target_x == -2.5, "王座厅把遮光闸拉到王冠下方")
		await walk(-2.5, -31)
		if east: await capture("04-throne")
		await use()
		check(world.crown_broken, "在闸影中拆毁王冠")
		await walk(-0.85, -31)
		await walk(-0.85, -35.5)
		await walk(-2.5, -37)
		check(world.finished, "走进夜炉出口后结算")
		world.queue_free()
		await process_frame
	print("LEVEL05_WHITEBOX %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func capture(label: String) -> void:
	var output := OS.get_environment("LEVEL05_CAPTURE_DIR")
	if output.is_empty():
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output.path_join(label + ".png")) == OK, label)

func frames(count: int) -> void:
	for frame in count: await physics_frame

func walk(x: float, z: float) -> void:
	var goal := Vector2(x, z)
	for frame in 550:
		var delta := goal - Vector2(player.position.x, player.position.z)
		if delta.length() < 0.13:
			_release()
			await physics_frame
			return
		_release()
		var direction := delta.normalized()
		if absf(direction.x) > 0.03:
			Input.action_press(&"move_right" if direction.x > 0 else &"move_left", absf(direction.x))
		if absf(direction.y) > 0.03:
			Input.action_press(&"move_backward" if direction.y > 0 else &"move_forward", absf(direction.y))
		await physics_frame
	_release()
	check(false, "可达 %s，停在 %s" % [goal, player.position])

func _release() -> void:
	for action: StringName in MOVES:
		Input.action_release(action)

func use() -> void:
	var event := InputEventAction.new()
	event.action = &"interact"
	event.pressed = true
	root.push_input(event)
	await physics_frame
	event.pressed = false
	root.push_input(event)
	await physics_frame

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", label)
