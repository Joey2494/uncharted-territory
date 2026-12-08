extends SceneTree
## Actual first-level combat, puzzle and E input unlock and read the four reused sites.
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
const COPY = preload("res://scripts/integration/expedition_text.gd")
var host: Node
var checks := 0
var failures := 0
var captures := false

func shares_run(a: String, b: String, length: int) -> bool:
	for i in range(a.length() - length + 1):
		var piece := a.substr(i, length)
		if piece.strip_edges() == piece and b.contains(piece): return true
	return false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var token := "%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	PROFILE.override_path = "user://royal-ruin-profile-%s.cfg" % token
	PROGRESS.override_path = "user://royal-ruin-progress-%s.cfg" % token
	captures = "--capture" in OS.get_cmdline_user_args()
	change_scene_to_file("res://Main.tscn")
	await scene_changed
	await frames(8)
	host = current_scene
	host._on_run_started()
	host._player._invulnerability_remaining = 10000.0
	host.get_node("RunBindings").tutorial.skip()
	await frames(6)
	var world: Node3D = host._dungeon
	var board: Node3D = world.get_node("castle_board")
	var ledger: Node3D = world.get_node("courtyard")
	var shrine: Node3D = world.get_node("Regions/HiddenRewardRoom/castle_cliff")
	var edict: Node3D = world.get_node("castle_exit")
	for id: String in COPY.AT_BOARD:
		check(not shares_run(String(COPY.AT_BOARD[id]), COPY.PAGES.castle_board[1], 4), "动员令角色自语与告示无整句重复：" + id)
	check(not COPY.REACTIONS.has("castle_cliff") and not COPY.REACTIONS.has("castle_exit"), "灯龛与禁令不添加复述式自语")
	check(not shares_run(String(COPY.REACTIONS.courtyard), COPY.PAGES.courtyard[1], 4), "交接簿自语只作判断，不复述名册")
	check(board.position == Vector3(1.7, 0, 2.45) and ledger.position == Vector3(8, 0, -21.15)
		and shrine.position == Vector3(2.75, 0, 0.8) and edict.position == Vector3(31.65, 0, -38.5), "all four original attachment positions retained")
	check(not ledger.visible and not shrine.visible and not edict.visible, "existing encounter, puzzle and exit locks retained")
	check(board.has_node("RoyalNoticeBacking/OldParchment/RoyalWaxSeal"), "mobilization order is a parchment with a royal seal")
	check(ledger.has_node("DutyDeskTop") and ledger.has_node("LedgerLeatherCover"), "handover ledger rests on a modeled duty desk")
	check(shrine.has_node("EmptyStoneLampBasin") and shrine.has_node("ColdAshBed") and shrine.has_node("VacantWickSocket")
		and not shrine.has_node("Panel") and not shrine.has_node("Face"), "lamp shrine is a hollow stone basin with ash and an empty socket")
	check(edict.has_node("StoneEdict") and edict.has_node("RoyalCrest"), "gate edict is a stone plaque bearing royal arms")
	for site: Node3D in [board, ledger, shrine, edict]:
		var footprint: CollisionShape3D = site.get_node("Footprint")
		check(footprint.shape.size == Vector3(0.72, 1.14, 0.34) and footprint.position == Vector3(0, 0.57, 0), "original interaction collision retained for " + site.name)
	await read_site(board, "[E] 查看告示", ["日蚀", "矿石", "机件", "留守"])
	await go(Vector3(0, 0.05, -23))
	check(world.get_node("MeleeEnemy").take_damage(999), "original courtyard guard defeated through real damage")
	await create_timer(1.1).timeout
	check(ledger.visible, "guard completion reveals the ledger")
	await read_site(ledger, "[E] 查看记录", ["十二名近卫", "最后一次换岗记录", "十二号"])
	var puzzle: Node3D = world.get_node("RunePuzzle")
	for entry: Array in [["MoonRune", 1], ["StarRune", 2], ["SunRune", 0]]:
		var rune: Node3D = puzzle.get_node(entry[0])
		await go(rune.global_position + Vector3(0, 0.05, 1.2))
		check(host._items.try_interact_nearest(), "original E interaction activates " + str(entry[0]))
		await create_timer(0.25).timeout
	await create_timer(1.1).timeout
	check(puzzle.is_solved() and shrine.is_visible_in_tree() and not host._story.has_evidence("castle_cliff"), "rune solution opens the original secret room without auto-reading the shrine")
	await read_site(shrine, "[E] 检查灯龛", ["灯芯已移"])
	await frames(30)
	check(not host._story.speech.spoken.has("castle_cliff"), "读完灯龛后没有复述式自语")
	check(host._story.records.castle_cliff.body == "灯芯已移", "shrine body contains only its plot statement")
	await go(Vector3(28, 0.05, -23))
	check(host._boss.take_damage(999), "original boss defeated through real damage")
	await create_timer(1.3).timeout
	check(world.is_exit_open() and edict.visible, "original boss completion opens the exit and reveals its edict")
	await read_site(edict, "[E] 查看禁令", ["没有命令，谁也不许过"])
	await frames(30)
	check(not host._story.speech.spoken.has("castle_exit"), "读完禁令后没有复述式自语")
	check(host._story.records.castle_exit.body == "没有命令，谁也不许过", "edict body contains only its actual order")
	check(world.get_node("Regions").get_child_count() == 12 and world.get_node("RoomProgress").get_total_enemies(&"l1_crossroads") == 1
		and world.get_node("RoomProgress").get_total_enemies(&"l1_boss") == 1, "room roster and combat rosters retain the original map")
	for id: String in ["field_note_1", "castle_board", "courtyard", "castle_cliff", "castle_exit"]:
		var old := {"id": id, "kind": "wood", "level": 1, "title": "旧记录", "body": "羊皮纸、王室印章、石刻、氧化痕迹、破损、灰烬", "read": true}
		var updated := COPY.refresh_saved(old)
		check(updated.id == id and updated.read and updated.title == COPY.PAGES[id][0] and updated.body == COPY.body(id), "legacy journal ID remains valid for " + id)
		for phrase: String in ["羊皮", "王室印章", "石刻", "氧化", "破损", "灰烬", "余温", "皮封", "旧桌", "石质", "暗金", "字痕", "擦痕", "边角"]:
			check(not updated.body.contains(phrase), "visual description removed from " + id + ": " + phrase)
		host._story.reader.open_journal([updated], id)
		await frames(2)
		check(host._story.reader._heading.text == updated.title and host._story.reader._page_text == updated.body and not host._story.reader._tag.visible, "legacy journal displays only title and plot without a material label")
		host._story.reader.close()
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames(4)
	print("ROYAL_RUIN_STORY_RESULT %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func read_site(site: Node3D, prompt: String, phrases: Array) -> void:
	check(site.get_interaction_prompt() == prompt, "authored prompt for " + site.name)
	await go(site.global_position + Vector3(0, 0.05, 1.1))
	check(host._items._get_nearest_interaction_target() == site, "nearest-target E arbitration reaches " + site.name)
	if captures:
		await capture(site.name + "_world")
		await capture_prop(site)
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	root.push_input(event)
	var released := event.duplicate() as InputEventAction
	released.pressed = false
	root.push_input(released)
	await frames(3)
	check(host._story.reader.is_open() and paused, "E opens the existing paused reader for " + site.name)
	check(host._story.reader._heading.text == site.title and not host._story.reader._tag.visible, "first-level reader displays the title without a material label")
	check(host._story.evidence.get(site.record_id, {}).get("read", false), "inspection marks the same journal ID as read")
	for phrase: String in phrases:
		check(host._story.reader._page_text.contains(phrase), "reader displays " + phrase)
	if captures:
		await capture(site.name + "_reader")
	host._story.reader.close()
	await frames(3)
	check(not paused and host._run_state == host.RunState.PLAYING, "closing the reader resumes the original gameplay")

func capture(label_text: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/royal_ruin_%s.png" % label_text)

func capture_prop(site: Node3D) -> void:
	var camera: Camera3D = host._dungeon.get_node("Camera3D")
	var original := camera.global_transform
	var original_fov := camera.fov
	camera.set_physics_process(false)
	camera.set_process(false)
	host.get_node("UILayer").hide()
	host._commerce.hide()
	host._player.hide()
	var camera_offset := Vector3(-1.1, 1.8, 1.5)
	if site.record_id == "castle_cliff":
		camera_offset.x = 1.1
	camera.position = site.global_position + camera_offset
	camera.look_at(site.global_position + Vector3.UP * 0.60)
	camera.fov = 40
	await frames(3)
	await capture(site.name + "_prop")
	camera.global_transform = original
	camera.fov = original_fov
	camera.set_physics_process(true)
	camera.set_process(true)
	host._player.show()
	host._commerce.show()
	host.get_node("UILayer").show()
	await frames(3)

func go(point: Vector3) -> void:
	host._player.global_position = point
	host._player.velocity = Vector3.ZERO
	for i in 12:
		await physics_frame
	await frames(4)
	var codex: Node = host.get_node("EnemyCodexController")
	if codex.is_open():
		codex.screen.back_requested.emit()
		await frames(3)

func frames(count: int) -> void:
	for i in count:
		await process_frame

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)
