extends "res://tests/playtest_fixes.gd"
## 用共用 HUD 与实际交互键检查三号岔脚下有金币时的优先级。
const Coins = preload("res://scenes/items/coin_pickup.gd")

func run() -> void:
	change_scene_to_file("res://scenes/dungeon/Level02Run.tscn")
	await scene_changed
	host = current_scene
	host._on_run_started()
	var world: Node = host._dungeon
	var player: CharacterBody3D = host._player
	var dispatch: Node = world.dispatch
	var bubbles: Node = host._hud.hint_dock.bubbles
	world.set_physics_process(false)
	dispatch.ticket = true
	var code := KEY_V
	var original := InputMap.action_get_events("interact")
	var mapped := InputEventKey.new()
	mapped.physical_keycode = code
	InputMap.action_erase_events("interact")
	InputMap.action_add_event("interact",mapped)
	for i in 3:
		var post: Node3D = dispatch.switch_points[i]
		post.enabled=true
		player.global_position=post.global_position+Vector3(0,0.04,1.13)
		var gold := Coins.spawn(world,player.global_position,12,"lever%d"%i)
		world.get_node("Camera3D").reset_follow()
		await frames(54)
		check(host._items.get_nearest_pickup()==gold,"脚边有可拾取的金币")
		for size in [Vector2i(1280,720),Vector2i(540,850)]:
			root.size=size
			await frames(8)
			check(bubbles.target==post and bubbles.interaction.visible and not host._hud.pickup_prompt.is_visible_in_tree(),"%d 号岔只显示共用气泡 %s" % [i+1,size])
			var copy: String = bubbles.interaction.get_meta("copy","")
			check(copy.contains("V") and copy.contains("%d 号岔"%(i+1)) and root.get_visible_rect().encloses(bubbles.interaction.get_global_rect()), "气泡响应改键且在画内")
		var before: int = host._items.gold
		await key(KEY_E)
		check(not dispatch.switches[i] and host._items.gold==before,"旧键不能切换或拾取")
		await key(code)
		check(dispatch.switches[i] and dispatch.signals[i].text.contains("已接通") and host._items.gold==before,"改键后一次只操作对应扳柄")
		await key(code)
		check(not dispatch.switches[i] and dispatch.signals[i].text.contains("已关闭"),"再次交互关闭")
		post.enabled=false
		await frames(3)
		await key(code)
		check(host._items.gold==before+12,"扳柄停用后拾取仍然可用")
	InputMap.action_erase_events("interact")
	for event in original: InputMap.action_add_event("interact",event)
	current_scene.queue_free()
	await frames(5)
	await root.get_node("MusicManager").stop_music_and_drain()
	print("MINE_SWITCH_INPUT ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
