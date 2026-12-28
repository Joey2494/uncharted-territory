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
	opening._finish()
	for i in 180:
		await process_frame
		if current_scene != host and current_scene != null and current_scene.is_node_ready(): break
	host = current_scene
	await frames(6)
	check(host.level_id==1 and host.get_run_state()==host.RunState.PLAYING,"sixth-act handoff enters the original first-level run")
	check(reel_ref.get_ref()==null and viewport_ref.get_ref()==null,"cinematic reel and exclusive SubViewport are fully released")
	check(root.size==original_size and root.content_scale_size==original_stretch and host.get_node("UILayer").transform==original_transform,"handoff preserves window, viewport scaling and CanvasLayer transform")
	for i in 12: await physics_frame
	var after_prologue := ui_geometry(host)
	await create_timer(.7).timeout
	check(not is_instance_valid(opening),"black veil finishes fading in and is released")
	var lesson := host.get_node("RunBindings/TutorialController")
	check(lesson._lesson == "move" and host._hud.get_node("%TutorialPrompt").is_visible_in_tree(), "first playable frame after the veil has a movement cue")
	check(host.get_node("MenuNavigation").progress.has_played(&"level1"),"first real entry records actual play history")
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
	check(host._start_screen.get_node_or_null("%NewUserTestButton") == null,"public menu omits test-only action")
	nav._start_game(true)
	await frames(3)
	check(is_instance_valid(nav._opening) and not nav.character_select.visible,"temporary new-user action forces the whole prologue")
	reel_ref = null
	viewport_ref = null
	current_scene.queue_free()
	await frames(4)
	await root.get_node("MusicManager").stop_music_and_drain()
	print("PROLOGUE_ENTRY_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
