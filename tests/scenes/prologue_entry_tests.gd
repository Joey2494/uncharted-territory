extends SceneTree
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
const ACTORS = preload("res://scenes/player/character_catalog.gd")
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()
func frames(n := 8) -> void:
	for i in n: await process_frame
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ",label)
func key(code: Key, pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	event.echo = echo
	root.push_input(event)
func click(button: Button) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = button.get_global_rect().get_center()
	event.pressed = true
	root.push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event, true)
func ui_geometry(host: Node) -> Dictionary:
	var result := {}
	var generated_names := RegEx.new()
	generated_names.compile("@([A-Za-z0-9_]+)@[0-9]+")
	for button: Button in host._hud.find_children("*","Button",true,false):
		var stable_path := generated_names.sub(str(host._hud.get_path_to(button)),"@$1",true)
		result[stable_path] = [button.size,button.position,button.scale,button.anchor_left,button.anchor_top,button.anchor_right,button.anchor_bottom]
	return result
func run() -> void:
	var token := str(Time.get_ticks_usec())
	PROFILE.override_path = "user://prologue-entry-"+token+"-profile.cfg"
	PROGRESS.override_path = "user://prologue-entry-"+token+"-campaign.cfg"
	ACTORS.selected_id = "knight"
	ACTORS.start_pending = false
	change_scene_to_file("res://Main.tscn")
	await frames(12)
	var host: Node = current_scene
	var nav: Node = host.get_node("MenuNavigation")
	var original_size := root.size
	var original_stretch := root.content_scale_size
	var original_transform: Transform2D = host.get_node("UILayer").transform
	host._start_screen.start_button.pressed.emit()
	await frames(3)
	check(is_instance_valid(nav._opening) and not nav.character_select.visible,"fresh player starts the six-act prologue")
	var opening: CanvasLayer = nav._opening
	var reel_ref: WeakRef = weakref(opening._reel)
	var viewport_ref: WeakRef = weakref(opening._reel._viewport)
	check(opening._reel.start_with_kingdom and opening._reel.include_aftermath,"full reel includes kingdom and subsequent acts")
	var skip_button := opening.get_node_or_null("%SkipPrologueButton") as Button
	check(skip_button != null and skip_button.is_visible_in_tree(), "the skip button is visible during playback")
	key(KEY_ENTER, true, true)
	key(KEY_ENTER, false)
	await frames(3)
	check(reel_ref.get_ref() != null, "repeated Enter and key release do not skip the sequence")
	var handoffs := [0]
	opening.ready_to_enter_level.connect(func() -> void: handoffs[0] += 1)
	key(KEY_ENTER, true)
	key(KEY_KP_ENTER, true)
	key(KEY_ENTER, false)
	key(KEY_KP_ENTER, false)
	for i in 180:
		await process_frame
		if current_scene != host and current_scene != null and current_scene.is_node_ready(): break
	host = current_scene
	await frames(6)
	check(host.level_id == 1 and host.get_run_state() == host.RunState.PLAYING and handoffs[0] == 1,
		"Enter skips the prologue and starts the first level exactly once")
	check(reel_ref.get_ref()==null and viewport_ref.get_ref()==null,"cinematic reel and exclusive SubViewport are fully released")
	check(root.size==original_size and root.content_scale_size==original_stretch and host.get_node("UILayer").transform==original_transform,"handoff preserves window, viewport scaling and CanvasLayer transform")
	for i in 12: await physics_frame
	var after_prologue := ui_geometry(host)
	await create_timer(.7).timeout
	check(not is_instance_valid(opening),"the outgoing frame is released after handoff")
	check(host.get_node("MenuNavigation").progress.has_played(&"level1") and host._story.has_evidence("field_note_1"),
		"skipping records level entry and grants the opening story note")
	# Compare with the same native run entered through the pre-existing route.
	ACTORS.start_pending = true
	change_scene_to_file("res://Main.tscn")
	await frames(12)
	host = current_scene
	for i in 12: await physics_frame
	check(host.get_run_state()==host.RunState.PLAYING,"native run fixture uses the existing start handoff")
	var native_geometry := ui_geometry(host)
	for path: String in after_prologue:
		if native_geometry.get(path)!=after_prologue[path]: print("UI_GEOMETRY_DIFF ",path," prologue=",after_prologue[path]," native=",native_geometry.get(path))
	check(native_geometry==after_prologue,"HUD button sizes, positions, anchors and scales match a native run")
	ACTORS.start_pending = false
	change_scene_to_file("res://Main.tscn")
	await frames(12)
	for i in 12: await physics_frame
	host = current_scene
	nav = host.get_node("MenuNavigation")
	host._start_screen.start_button.pressed.emit()
	await frames(4)
	check(nav.character_select.visible and not is_instance_valid(nav._opening),"existing campaign opens the original character selection")
	nav._back_to_menu()
	host._start_screen.get_node("%NewUserTestButton").pressed.emit()
	await frames(3)
	check(is_instance_valid(nav._opening) and not nav.character_select.visible,"temporary new-user action forces the whole prologue")
	var clickable := nav._opening.get_node_or_null("%SkipPrologueButton") as Button
	if clickable != null:
		click(clickable)
	await frames(8)
	check(host.get_run_state() == host.RunState.PLAYING and not is_instance_valid(nav._opening),
		"clicking the skip button starts the first level and dismisses the prologue")
	reel_ref = null
	viewport_ref = null
	current_scene.queue_free()
	await frames(4)
	root.get_node("MusicManager").stop_music()
	print("PROLOGUE_ENTRY_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
