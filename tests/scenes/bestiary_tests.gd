extends SceneTree
const PROFILE := preload("res://scripts/integration/player_profile.gd")
const PROGRESS := preload("res://scripts/integration/campaign_progress.gd")
const DATA := preload("res://scenes/ui/bestiary_data.gd")
var checks := 0
var failures := 0
var capture_enabled := false
var state_events: Array = []

func _initialize() -> void:
	PROFILE.override_path = "user://bestiary-cards-profile.cfg"
	PROGRESS.override_path = "user://bestiary-cards-progress.cfg"
	capture_enabled = "--capture" in OS.get_cmdline_user_args()
	run.call_deferred()

func frames(n := 8) -> void:
	for i in n: await process_frame

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ",message)

func digest(path: String) -> String:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "absent"

func capture(label: String) -> void:
	if not capture_enabled: return
	await frames(15)
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(OS.get_environment("GODOT_TEST_OUTPUT_DIR").path_join(label+".png")) == OK,"Capture "+label)

func click(control: Control) -> void:
	await frames(2)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = control.get_global_rect().get_center()
	event.pressed = true
	root.push_input(event)
	await frames(2)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
	await frames()

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	await frames(2)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
	await frames()

func eyes_face_camera(view: Node) -> bool:
	# Regression evidence comes from actual eye geometry, not just a yaw constant.
	var eyes: Array[Node] = view.model.find_children("Eye*","MeshInstance3D",true,false)
	if eyes.is_empty(): return false
	var eye_position := Vector3.ZERO
	for eye: MeshInstance3D in eyes:
		eye_position += eye.global_transform * eye.get_aabb().get_center()
	eye_position /= eyes.size()
	var head: Node3D = view.model.get_node_or_null("Body/Head")
	if head == null: head = view.model.get_node("Body")
	var facing := eye_position-head.global_position
	facing.y = 0
	var to_camera: Vector3 = view.camera.global_position-head.global_position
	to_camera.y = 0
	return facing.normalized().dot(to_camera.normalized()) > 0.7

func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	change_scene_to_file("res://Main.tscn")
	await frames(25)
	var host: Node = current_scene
	var nav: Node = host.get_node("MenuNavigation")
	var menu: Control = host._start_screen
	var page: Control = preload("res://scenes/ui/bestiary_screen.tscn").instantiate()
	host.get_node("UILayer").add_child(page)
	page.hide()
	page.back_requested.connect(func():
		page.hide()
		menu.show_menu()
		menu.get_node("%BestiaryButton").grab_focus.call_deferred())
	var originals := [digest(PROFILE.override_path),digest(PROGRESS.override_path),host._player.hp,host._player.max_hp,PROFILE.coins]
	menu.hide()
	page.show_bestiary()
	await frames()
	check(page.visible and not menu.visible,"Menu entry opens the collection")
	check(page.cards.size() == 12 and not page.detail_overlay.visible,"Eight existing monsters and four reserved slots appear without opening details")
	var actual: Array = page.entries.filter(func(record): return not record.get("reserved",false))
	var reserved: Array = page.entries.filter(func(record): return record.get("reserved",false))
	check(actual.size() == 8 and actual.all(func(record): return record.state > 0 and DATA.MODELS.has(record.model_key)),"Exactly eight existing resources are initially unlocked")
	var expected_names := {"crypt_spider":"墓穴猎蛛","venom_spider":"蚀毒哨蛛","dread_scorpion":"灾厄巨蝎"}
	for id in ["bone_axe","bone_spike","tomb_sword","chain_jailer","sand_king"]:
		expected_names[id] = preload("res://addons/ziyuan_level03/catalog.gd").ENEMIES[id].name
	check(actual.all(func(record): return expected_names.get(record.id) == record.name),"All eight names match existing project monsters")
	check(reserved.size() == 4 and reserved.all(func(record): return not record.has("name") and not record.has("lore") and not record.has("attacks") and DATA.MODELS.has(record.model_key)),"Reserved slots contain no invented monster name or information")
	check("08 / 08" in page.summary.text and "04" in page.summary.text,"Reserved slots are excluded from the actual monster collection total")
	check(page._category_buttons.size() == 4 and page._category_buttons.map(func(button): return button.text) == ["全部","普通敌人","精英敌人","首领 Boss"],"Exactly four requested category tabs are visible")
	await capture("01-collection")
	page.discovery_state_changed.connect(func(id,state): state_events.append([id,state]))
	for record: Dictionary in page.entries:
		var card: Button = page.cards[record.id]
		check(card.viewer.model != null and card.viewer.model.find_children("*","CollisionObject3D",true,false).is_empty(),"Card uses visual geometry without an actor: "+record.id)
		check(eyes_face_camera(card.viewer),"Actual eyes face the portrait camera: "+record.id)
		check(card.viewer.pivot.process_mode == Node.PROCESS_MODE_DISABLED and card.viewer.viewport.render_target_update_mode != SubViewport.UPDATE_ALWAYS,"Card portrait stays still without continuous rendering: "+record.id)
		if record.state == 0:
			check(card.question.text == "?" and card.title_label.text == "未解锁" and card.disabled and card.tooltip_text == "预留卡位","Reserved slot is unnamed, locked and not interactive")
			check(card.viewer.model.find_children("*","MeshInstance3D",true,false).all(func(mesh): return mesh.material_override != null and mesh.material_override.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED and mesh.material_override.albedo_color.v < 0.05),"Locked card uses a black silhouette")
		else:
			check(card.title_label.text == record.name and card.question.text.is_empty(),"Unlocked card shows name and front portrait")
	# Clicking the portrait itself must reach the card Button through the decorative children.
	await click(page.cards["crypt_spider"].viewer)
	check(page.detail_overlay.visible and page.detail_name.text == "墓穴猎蛛","Clicking a card portrait opens the matching details")
	check(eyes_face_camera(page.model_view),"Detail viewer starts from the same front-facing pose")
	check(page.cards.values().all(func(card): return card.focus_mode == Control.FOCUS_NONE),"Detail sheet excludes covered cards from keyboard focus")
	check(page.detail_overlay.find_children("*","Button",true,false).size() == 1,"Details contain only the return action, without a restore-front button")
	check(not page.model_view.has_method("reset_view"),"Public restore-front action is removed; front pose is automatic")
	await key(KEY_TAB)
	check(root.gui_get_focus_owner() == page.detail_back,"Tab cycles inside the detail sheet without reaching covered cards")
	await capture("02-front-detail")
	await key(KEY_ESCAPE)
	check(page.visible and not page.detail_overlay.visible and root.gui_get_focus_owner() == page.cards["crypt_spider"],"First Escape returns to the selected card")
	await key(KEY_ENTER)
	check(page.detail_overlay.visible,"Keyboard confirmation opens card details")
	await click(page.detail_back)
	check(not page.detail_overlay.visible and page.visible,"Detail return button restores the collection")
	check(not page.select_entry("reserved_slot_01") and not page.detail_overlay.visible,"Reserved slot never opens fabricated monster details")
	check(not page.set_discovery_state("reserved_slot_01",2),"Reserved slot cannot become an invented unlocked monster")
	page.apply_unlock_snapshot({"reserved_slot_01":2})
	check(page.cards["reserved_slot_01"].disabled and page.cards["reserved_slot_01"].question.text == "?","Unlock snapshots leave empty slots locked")
	page.collection_scroll.scroll_vertical = 10000
	check(page.cards.size() == 12,"All tab retains existing monsters and reserved slots")
	await capture("03-reserved-slots")
	page.collection_scroll.scroll_vertical = 0
	page.select_category("全部")
	page.select_entry("tomb_sword")
	check(page.detail_name.text == "长剑墓卫" and eyes_face_camera(page.model_view),"Existing tomb guard is now unlocked and front facing")
	page.close_details()
	page.select_entry("venom_spider")
	check(page.detail_name.text == "蚀毒哨蛛" and page.detail_attacks.text == page.entries[1].attacks and page.detail_weakness.text != page.entries[1].weakness,"Discovered card reveals basic details and keeps weakness locked")
	page.close_details()
	var filters := [
		{"index":1,"ids":["crypt_spider","bone_axe","bone_spike"],"label":"04-normal"},
		{"index":2,"ids":["venom_spider","tomb_sword","chain_jailer"],"label":"04-elite"},
		{"index":3,"ids":["dread_scorpion","sand_king"],"label":"04-boss"},
	]
	for filter in filters:
		await click(page._category_buttons[filter.index])
		check(page.cards.size() == filter.ids.size() and page.cards.keys().all(func(id): return id in filter.ids),"Actual tab click filters the exact project-defined enemy IDs: "+filter.label)
		check(page._category_buttons.filter(func(button): return button.button_pressed).size() == 1 and page._category_buttons[filter.index].button_pressed,"Only the active dark-gold tab is selected")
		check(page.cards.values().all(func(card): return not card.disabled),"Unclassified reserved silhouettes are excluded from combat tiers")
		await capture(filter.label)
	check(not page.select_entry("crypt_spider"),"Filtered card IDs cannot open stale details")
	await click(page._category_buttons[0])
	check(page.cards.size() == 12,"All tab restores all eight monsters and four reserved slots")
	page.select_category("预留卡位")
	check(page.selected_category == "全部","Unsupported legacy category does not replace the four valid filters")
	page.select_entry("sand_king")
	page.set_discovery_state("sand_king",0)
	check(page.cards["sand_king"].question.text == "?" and page.detail_name.text == "尚未辨明","A real monster can still be relocked by the external data interface")
	page.set_discovery_state("sand_king",1)
	check(page.detail_name.text == "沙缚王" and page.cards["sand_king"].question.text.is_empty(),"External discovery updates both the card and its open detail sheet")
	page.apply_unlock_snapshot({"sand_king":2})
	check(page.detail_weakness.text == page.entries[7].weakness and state_events.size() == 3,"Defeated snapshot unlocks the full record")
	page.close_details()
	page.set_entries(DATA.mock_entries())
	await frames()
	await capture("05-all-fronts-top")
	page.collection_scroll.scroll_vertical = 10000
	await capture("06-all-fronts-bottom")
	page.set_entries(DATA.mock_entries())
	page.collection_scroll.scroll_vertical = 0
	for resolution in [Vector2i(1920,1080),Vector2i(1024,768),Vector2i(900,600),Vector2i(720,1080)]:
		root.size = resolution
		await frames(15)
		check(page.card_grid.size.x <= page.size.x-40,"No horizontal card overflow at "+str(resolution))
		check(page.categories.columns == 4 and page._category_buttons.all(func(button): return is_equal_approx(button.global_position.y,page._category_buttons[0].global_position.y)),"Four category tabs stay in one horizontal row at "+str(resolution))
		check(page.cards.values().all(func(card): return card.size.x >= 210 and card.size.y >= 286),"Cards keep readable dimensions at "+str(resolution))
		await capture("07-collection-%dx%d" % [resolution.x,resolution.y])
		page.select_entry("bone_axe")
		await frames()
		check(page.detail_grid.size.x <= page.size.x-40,"Detail sheet fits at "+str(resolution))
		page.close_details()
	root.size = Vector2i(1280,720)
	await frames()
	var fixture := [{"id":"bone_axe","name":"骨斧斥候","category":"不死守卫","model_key":"bone_axe","state":1,"attributes":{"生命":"服务输入"},"lore":"外部描述","attacks":"外部招式","weakness":"外部弱点"}]
	page.set_data_provider(func(): return {"entries":fixture,"states":{"bone_axe":2}})
	check(page.cards.size() == 1 and page.cards["bone_axe"].title_label.text == "骨斧斥候","Provider replaces the collection using an existing monster")
	check(page.entries[0].category == "普通敌人" and page._category_buttons.size() == 4,"Provider records use project-defined tier and never add arbitrary tabs")
	page.select_entry("bone_axe")
	check(page.detail_weakness.text == "外部弱点","Provider unlock snapshot applies to details")
	fixture[0].name = "mutated"
	check(page.entries[0].name == "骨斧斥候","Input records are copied")
	page.set_data_provider(Callable())
	page.set_entries([])
	check(page.cards.is_empty() and not page.detail_overlay.visible and page.model_view.model == null and page.empty_label.visible,"Empty data clears stale cards, details and model")
	check(not page.set_discovery_state("missing",2) and not page.select_entry("missing"),"Unknown IDs are rejected")
	page.set_entries([{"id":"valid","model_key":"invalid","attributes":null},{"id":"valid"},{"name":"no-id"}])
	check(page.cards.size() == 1 and page.cards["valid"].viewer.model == null,"Invalid models and duplicate IDs are safe")
	page.set_entries(DATA.mock_entries())
	await key(KEY_ESCAPE)
	check(menu.visible and not page.visible and root.gui_get_focus_owner() == menu.get_node("%BestiaryButton"),"Escape from collection returns to its menu entry")
	check(page.cards.values().all(func(card): return card.viewer.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED),"Closing the collection disables every portrait viewport")
	menu.get_node("%ShopButton").pressed.emit()
	check(host._commerce.view == host._commerce.View.SHOP,"Existing shop entry remains available")
	host._commerce.close_panel()
	menu.get_node("%BackpackButton").pressed.emit()
	check(host._commerce.view == host._commerce.View.BACKPACK,"Existing backpack entry remains available")
	host._commerce.close_panel()
	await frames()
	check(originals == [digest(PROFILE.override_path),digest(PROGRESS.override_path),host._player.hp,host._player.max_hp,PROFILE.coins],"Collection and unlock inputs do not modify saves, wallet or combat stats")
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames()
	var file := FileAccess.open(OS.get_environment("GODOT_TEST_OUTPUT_DIR").path_join("verification.json"),FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify({"checks":checks,"failures":failures,"captures":capture_enabled},"  "))
	print("BESTIARY_CARDS_RESULT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
