extends RefCounted

static func close_run(tree: SceneTree) -> void:
	tree.paused = false
	if is_instance_valid(tree.current_scene): tree.current_scene.queue_free()
	await tree.process_frame
	tree.root.get_node("MusicManager").stop_music()
	# 固定帧率会加速游戏计时器，混音线程仍按真实时间回收战斗音效。
	OS.delay_msec(150)
	await tree.process_frame

static func press(tree: SceneTree, code: Key, repeat := false) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.echo = repeat
	key.pressed = true
	tree.root.push_input(key)
	key.pressed = false
	tree.root.push_input(key)

static func confirm(tree: SceneTree, host: Node) -> void:
	var reel: Node=host._dungeon.get_node_or_null("VictoryReel")
	if reel!=null and reel.playing: await reel.finished
	var story: Node = host._story
	var reader: Node = story.reader
	for i in 15:
		if reader.is_open(): break
		await tree.process_frame
	var id: String = story._battle_page
	tree.check(tree.paused and reader.required_read and reader.is_open() and id.begins_with("battle_"), "清场自动阅读 " + id)
	if not reader.is_open(): return
	press(tree, KEY_E)
	tree.check(reader.is_open(), "末次攻击与连按不跳过剧情")
	await tree.create_timer(0.55).timeout
	press(tree, KEY_ESCAPE)
	press(tree, KEY_E, true)
	tree.check(reader.is_open() and story._battle_page == id, "Esc 与长按不能放行")
	await finish_pages(tree, reader)
	tree.check(not tree.paused and not reader.is_open() and story._battle_page.is_empty() and story.evidence.get(id,{}).get("read", false), "确认末页后记为已读并恢复 " + id)
	await tree.process_frame

static func finish_pages(tree: SceneTree, reader: Node) -> void:
	for i in 12:
		press(tree, KEY_E)
		if not reader.is_open(): return
		await tree.create_timer(0.35).timeout
	tree.check(false, "翻至末页后仍无法确认")
