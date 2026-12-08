extends SceneTree
const PROFILE := preload("res://scripts/integration/player_profile.gd")
const PROGRESS := preload("res://scripts/integration/campaign_progress.gd")
var checks := 0
var failures := 0
var requests := []
var completion := Callable()
func _initialize() -> void:
	PROFILE.override_path = "user://formal-upgrade-profile.cfg"
	PROGRESS.override_path = "user://formal-upgrade-progress.cfg"
	run.call_deferred()
func frames(n := 8) -> void:
	for i in n: await physics_frame
	await process_frame
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",message)
func saved() -> PackedByteArray:
	return FileAccess.get_file_as_bytes(PROFILE.override_path) if FileAccess.file_exists(PROFILE.override_path) else PackedByteArray()
func capture(label: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args(): return
	await frames(12)
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(OS.get_environment("GODOT_TEST_OUTPUT_DIR").path_join(label+".png")) == OK,"Capture "+label)
func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	change_scene_to_file("res://scenes/dungeon/Level04Run.tscn")
	await frames(14)
	var host: Node = current_scene
	var page: Control = host.get_node("MenuNavigation").character_select
	# Exercise the presentation contract without the production wallet adapter.
	page.growth.set_data_provider(Callable())
	page.growth.set_upgrade_handler(Callable())
	check(not host.has_node("UpgradeUI"),"No upgrade functionality is attached to battle HUD")
	page.show_selection("knight")
	await frames()
	var growth: Node = page.growth
	var rect: Rect2 = page.get_node("Preview").get_rect()
	var camera: Transform3D = page.get_node("%PreviewStage")._camera.transform
	var original_save := saved()
	var original_stats := [host._player.hp,host._player.max_hp,host._player.energy,host._player.max_energy,host._player.shield,PROFILE.coins]
	for id in ["knight","lan","iron","astra"]:
		page.show_selection(id)
		await frames()
		check(growth.character_id == id and growth.buttons.size() == 6,"Four attributes and two skill rows exist for "+id)
		check(growth.buttons.all(func(b): return b.disabled and b.text == "升级"),"Unconnected upgrade rows are safely unavailable for "+id)
		check(not growth.request_upgrade("attributes","attack"),"No placeholder upgrade can execute for "+id)
		var clean := true
		for view: Node in growth.find_children("*","Control",true,false):
			if view is Label or view is Button:
				for word in ["预览","演示","模拟"]:
					if word in view.text: clean = false
		check(clean and not growth.has_method("_demo_complete"),"Demo and preview flows are completely absent for "+id)
		check(page.get_node("Preview").get_rect() == rect and page.get_node("%PreviewStage")._camera.transform == camera,"Existing layout and camera remain unchanged for "+id)
		page._jump_to(growth)
		await capture(id+"-upgrade")
	for button: Button in growth.buttons:
		if button.get_meta("kind") == "skills":
			page.get_node("%InfoScroll").ensure_control_visible(button)
			await capture("skill-upgrades")
			break
	# Test fixture only: values below are supplied by an external service stub.
	var data := {"level_text":"Lv. 3","experience_text":"经验 12 / 80","experience_value":12,"experience_max":80,"context":{"revision":"test-only"},
		"attributes":[{"id":"attack","title":"攻击力","value_text":"等级 2","description":"外部提供的升级说明","cost_text":"外部提供的消耗","enabled":true}],
		"skills":[{"id":"active","title":"专属技能","value_text":"等级 1","enabled":true}]}
	check(growth.set_character_data("astra",data),"Authoritative snapshot input accepted")
	growth.upgrade_requested.connect(func(token, character, kind, upgrade, context): requests.append([token,character,kind,upgrade,context]))
	growth.buttons[0].pressed.emit()
	var token: String = growth.request_id
	await frames()
	check(not token.is_empty() and requests.size() == 1 and growth.buttons[0].text == "升级中…","A single click immediately submits an upgrade request")
	check(not growth.request_upgrade("skills","active"),"Pending request prevents duplicate submission")
	check(growth.request_id == token,"UI never fabricates successful results without a service")
	check(not growth.resolve_request("stale",{"success":true}),"Mismatched responses cannot complete an upgrade")
	check(growth.resolve_request(token,{"success":false,"message":"升级失败，请重试"}) and not growth.buttons[0].disabled,"Backend failure permits retry")
	growth.set_upgrade_handler(func(_token, _character, _kind, _upgrade, _context, done): completion = done)
	check(growth.request_upgrade("attributes","attack"),"Retry uses the same upgrade port")
	var avatar: Node3D = page.get_node("%PreviewStage")._avatar
	var elapsed: float = page.get_node("%PreviewStage")._elapsed
	completion.call({"success":true,"message":"外部确认已返回"})
	check(growth.buttons[0].text == "已升级" and growth.snapshot.level_text == "Lv. 3","Success is presented without locally calculating or changing level data")
	await frames()
	check(page.get_node("%PreviewStage")._avatar == avatar and page.get_node("%PreviewStage")._elapsed > elapsed,"Upgrade interactions preserve the same actor and running animation")
	check(not growth.request_upgrade("attributes","attack"),"Resolved request is not duplicated while awaiting refreshed data")
	growth.request_upgrade("skills","active")
	token = growth.request_id
	page._cycle(1)
	await frames()
	check(not growth.resolve_request(token,{"success":true}) and growth.character_id == "knight","Role switching invalidates the previous role's response")
	check(page.get_node("%PreviewStage")._elapsed >= 0,"Original animated preview remains active")
	check(saved() == original_save and original_stats == [host._player.hp,host._player.max_hp,host._player.energy,host._player.max_energy,host._player.shield,PROFILE.coins],"All UI requests preserve actual stats, wallet and save bytes")
	page.hide()
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames()
	print("CHARACTER_UPGRADE_RESULT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
