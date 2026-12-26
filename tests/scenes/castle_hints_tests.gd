extends SceneTree
## Real positions, visibility, collection, rune interaction and pause drive contextual hints.
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
var host: Node
var hints: Control
var shown: Array[String] = []
var checks := 0
var failures := 0
var captures := false
var output := "user://castle-context-captures"

func _initialize() -> void: run.call_deferred()
func run() -> void:
	PROFILE.override_path = "user://castle-context-profile.cfg"
	PROGRESS.override_path = "user://castle-context-campaign.cfg"
	captures = "--capture" in OS.get_cmdline_user_args()
	if not OS.get_environment("GODOT_TEST_OUTPUT_DIR").is_empty(): output = OS.get_environment("GODOT_TEST_OUTPUT_DIR")
	if captures: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	await boot()
	check(not hints.card.visible and hints._seen.is_empty(),"Menus do not display or consume proximity hints")
	await start()
	await go(Vector3(-2.4,0.05,-0.8))
	check(shown.is_empty() and not hints.card.visible and not hints.guide.visible, "接近补给不再弹说明卡或箭头")
	await capture("01-optional-supply")
	await verify_collected_anchor()
	await boot()
	await start()
	await go(Vector3(-2.4,0.05,0.5))
	var bubbles: Node = host._hud.hint_dock.bubbles
	check(not hints.card.visible and bubbles.interaction.visible and bubbles.target == host._dungeon.get_node("EntrancePotion"),"At collection range, the E bubble marks the actual potion")
	check(host._hud.pickup_prompt.text.contains("生命药剂 ×1"),"The original E prompt now includes the first-level supply's actual quantity")
	check(host._items.try_interact_nearest(),"The real potion pickup still uses its original interaction")
	await frames(3)
	check(not host._dungeon.has_node("EntrancePotion") and not hints.card.visible,"Collected supplies cannot leave stale floating hints")
	await go(host._dungeon.watch.station.global_position + Vector3(0,0.05,1.1))
	host._dungeon.watch._answer(3)
	await go(Vector3(0,0.05,-23))
	for tick in 120:
		if host._dungeon.get_node("MeleeEnemy").can_process(): break
		await physics_frame
	check(host._dungeon.watch.patrol and host._dungeon.get_node("MeleeEnemy").can_process() and not hints.guide.visible, "巡守战斗期间不显示补给指引")
	check(host._dungeon.get_node("MeleeEnemy").take_damage(999), "巡守激活后可清场")
	await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self,host)
	for point in [Vector3(-3,0.05,-23),Vector3(-12,0.05,-23),Vector3(-19.7,0.05,-18.5),Vector3(-26,0.05,-23)]:
		await go(point)
		check(not hints.guide.visible and not hints.card.visible and shown.is_empty(), "沿西侧通路进入机关室不重复弹卡片")
	var puzzle: Node3D = host._rune_puzzle
	check(puzzle.progress == 0 and puzzle.state == puzzle.State.READY, "接近机关不改变进度")
	check(not host._hud.get_node("LevelObjective").has_node("%QuestOptional"),"可选机关与主线目标分开")
	await go(puzzle.get_node("SunRune").global_position+Vector3(0,0.05,1.2))
	check(puzzle.activate_rune(0,host._player),"Actual wrong rune interaction triggers the original reset")
	host._hud.show_item_message("")
	await wait_hint("puzzle:retry")
	await frames(15)
	check(hints.card.visible and hints._active.get("key","") == "puzzle:retry" and hints.get_node("%HintBody").text.contains("交接簿"), "邻近符文不能挤掉输错后的纠正提示")
	var remaining: float = hints._remaining
	host.set_paused(true)
	await create_timer(0.12).timeout
	check(not hints.card.visible and is_equal_approx(remaining,hints._remaining), "暂停隐藏提示并冻结计时")
	host.set_paused(false)
	for dimensions in [Vector2i(720,720),Vector2i(480,800),Vector2i(640,360),Vector2i(1280,720)]:
		root.size = dimensions
		await frames(6)
		if hints.card.visible:
			verify_card()
			await capture("03-local-hint-%dx%d" % [dimensions.x,dimensions.y])
	check(hints.card.visible and shown.count("puzzle:retry") == 1 and hints._remaining < remaining, "恢复后继续倒计时且只显示一次")
	verify_no_spoiler()
	check(puzzle.progress == 0,"Retry guidance never reveals or applies a correct step")
	await capture("04-retry-observation")
	await create_timer(0.8).timeout
	await go(puzzle.get_node("MoonRune").global_position+Vector3(0,0.05,1.2))
	check(puzzle.activate_rune(1,host._player),"Actual correct rune interaction retains original gameplay")
	await frames(2)
	host._hud.show_item_message("")
	await frames(3)
	check(puzzle.progress == 1, "正确的首次操作推进了一个符文")
	if hints.get_node("%HintProgress").is_visible_in_tree():
		check(hints.get_node("%HintProgress").text.contains("1/3"),"Local mechanism progress follows a real successful input")
		verify_no_spoiler()
	await go(Vector3(0,0.05,2))
	check(not hints.card.visible,"Leaving a mechanism removes its local hint")
	await go(Vector3(28,0.05,-23))
	check(not hints.card.visible,"Boss combat does not show local observation or supply cards")
	await verify_supply_discovery()
	await boot()
	check(hints._seen.is_empty(),"A fresh run resets local hint deduplication")
	paused = false
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames(3)
	print("CASTLE_HINTS_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## 验证交互气泡不会继续引用已拾取的对象。
func verify_collected_anchor() -> void:
	await boot()
	await start()
	await go(Vector3(-2.4,0.05,-0.8))
	await go(Vector3(-2.4,0.05,0.5))
	check(host._hud.hint_dock.bubbles.interaction.visible, "拾取前显示对象交互气泡")
	var pickup: Node3D = host._dungeon.get_node("EntrancePotion")
	host._player.global_position = pickup.global_position + Vector3.FORWARD
	check(pickup.try_collect(host._player) and pickup.is_queued_for_deletion(), "在提示仍有效的同一帧拾取入口药剂")
	check(hints.get_active_anchor() == null, "帧末释放前 HUD 已停止定位被拾取的补给")
	await frames(3)
	check(not is_instance_valid(pickup) and not is_instance_valid(host._hud.hint_dock.bubbles.target), "补给已释放")
	check(hints.get_active_anchor() == null, "帧末释放后布局仍能安全查询锚点")
	host._hud.show_item_message("")
	await frames(4)
	check(hints._active.is_empty() and not hints.card.visible, "反馈结束后清除失效提示并继续运行")

func verify_supply_discovery() -> void:
	host._dungeon.get_node("SupplyPotion").quantity = 3
	host._dungeon.get_node("AttackRune").quantity = 2
	await go(Vector3(-24,0.05,-24.8))
	check(host._hud.pickup_prompt.text.contains("生命药剂 ×3"),"At interaction range the E prompt keeps the actual potion quantity")
	check(host._items.try_interact_nearest(),"The potion keeps its original pickup behavior")
	await frames(4)
	await go(host._dungeon.get_node("AttackRune").global_position + Vector3.BACK * 0.2)
	check(host._hud.pickup_prompt.text.contains("强化符文 ×2"),"At interaction range the E prompt keeps the actual rune quantity")
	check(host._items.try_interact_nearest(),"The rune keeps its original pickup behavior")
	await frames(4)
	for point in [Vector3(-19.7,0.05,-18.5),Vector3(-12,0.05,-23),Vector3(-3,0.05,-23)]:
		await go(point)
		check(not hints.guide.visible and hints._guide_candidate().is_empty(),"Collected supplies remove guidance from their room, passage and adjacent courtyard")
	var default_pickup: Area3D = load("res://scenes/items/item_pickup.gd").new()
	check(not default_pickup.show_prompt_quantity and default_pickup.get_interaction_prompt() == "[E] 拾取 生命药剂","Other levels retain their default pickup prompt wording")
	default_pickup.free()

func boot() -> void:
	paused = false
	change_scene_to_file("res://Main.tscn")
	await frames(8)
	host = current_scene
	hints = host._hud.get_node("CastleHints")
	shown.clear()
	hints.hint_shown.connect(func(_kind: String,key: String): shown.append(key))
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
func start() -> void:
	host._on_run_started()
	host._player.global_position = Vector3(6,0.05,5)
	host._player._invulnerability_remaining = 100000.0
	host.get_node("RunBindings").tutorial.skip()
	await frames(4)
	host._hud.show_item_message("")
func go(point: Vector3) -> void:
	host._player.global_position = point
	host._player.velocity = Vector3.ZERO
	await frames(8)
	for tick in 90:
		if not host._player.has_meta("arrival_protection"): break
		await physics_frame
	var codex: Node = host.get_node("EnemyCodexController")
	if codex.is_open():
		codex.screen.back_requested.emit()
		await frames(3)
	host._hud.show_item_message("")
	host._dungeon.get_node("Camera3D").reset_follow()
	await frames(4)
func wait_hint(key: String) -> void:
	var deadline := Time.get_ticks_msec()+12000
	while (not hints.card.visible or hints._active.get("key","") != key) and Time.get_ticks_msec() < deadline:
		await frames(2)

	var arrived: bool = hints.card.visible and hints._active.get("key","") == key
	if not arrived:
		print("HINT_DIAGNOSTIC "+JSON.stringify({"expected":key,"active":str(hints._active),"seen":hints._seen,"remaining":hints._remaining,"feedback":host._hud.item_message.text,"feedback_visible":host._hud.item_message.visible,"player":str(host._player.global_position),"camera":str(host._dungeon.get_node("Camera3D").global_position),"card":str(hints.card.get_global_rect()),"obstacles":str(host._hud.hint_dock.obstacles())}))
	check(arrived,"Expected local hint appears: "+key)
func verify_no_spoiler() -> void:
	var text: String = hints.get_node("%HintCategory").text+hints.get_node("%HintBody").text+hints.get_node("%HintProgress").text
	var journal: Dictionary = host._hud.get_node("LevelObjective")._snapshot
	for task in journal.optional: text += task.title+task.detail
	check(not text.contains("月→星→日") and not text.contains("月升") and not text.contains("星现") and not text.contains("日出"),"Added HUD guidance never prints the puzzle answer")
func verify_card() -> void:
	var rect: Rect2 = hints.card.get_global_rect()
	check(root.get_visible_rect().grow(1).encloses(rect),"Local card fits inside the viewport")
	var clear := true
	for obstacle in host._hud.hint_dock.obstacles():
		if rect.intersects(obstacle): clear = false
	check(clear,"Local card avoids HUD, player silhouette and the stone/rune inscriptions")
	check(hints.mouse_filter == Control.MOUSE_FILTER_IGNORE and hints.card.mouse_filter == Control.MOUSE_FILTER_IGNORE,"Local hints never capture combat input")
func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame
func capture(label: String) -> void:
	if not captures: return
	await process_frame
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(output.path_join(label+".png")) == OK,"Capture "+label)
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
