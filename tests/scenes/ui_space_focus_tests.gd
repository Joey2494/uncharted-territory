extends SceneTree
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
var host: Node
var dodges := 0
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()
func frames(n := 3) -> void:
	for i in n: await physics_frame
	await process_frame
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",message)
func key(code: Key, pressed: bool, echo := false, shift := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	event.echo = echo
	event.shift_pressed = shift
	root.push_input(event,true)
	await frames(2)
func tap(code: Key) -> void:
	await key(code,true)
	await key(code,false)
func click(button: Button) -> void:
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event,true)
		await frames(2)
func ready_dodge() -> void:
	await frames(60)
	check(host._player.is_on_floor(),"Dodge fixture stays grounded")
func battle_space(message: String) -> void:
	await ready_dodge()
	var before := dodges
	await tap(KEY_SPACE)
	check(dodges == before+1,message)

func run() -> void:
	PROFILE.override_path = "res://.godot/ui-space-profile.cfg"
	PROGRESS.override_path = "res://.godot/ui-space-progress.cfg"
	root.size = Vector2i(1280,720)
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.physical_keycode = KEY_SPACE
	check(InputMap.event_is_action(space,"ui_accept") and InputMap.event_is_action(space,"dodge"),"Space remains bound to both normal UI accept and dodge")
	for level in [1,2,3,4]:
		change_scene_to_file("res://Main.tscn" if level == 1 else "res://scenes/dungeon/Level%02dRun.tscn" % level)
		await frames(12)
		host = current_scene
		if level == 1:
			var menu_focus: Button = host._start_screen.start_button
			menu_focus.grab_focus()
			host._commerce.open_menu_shop()
			await frames()
			host._commerce.shop.get_node("%BackButton").grab_focus()
			await tap(KEY_SPACE)
			await frames()
			check(host._start_screen.visible and root.gui_get_focus_owner() == menu_focus,"Returning to title still restores valid keyboard menu focus")
		host._on_run_started()
		if level == 1: host.get_node("RunBindings").tutorial.skip()
		host._player._invulnerability_remaining = 100000
		host._player.dodge_started.connect(func(): dodges += 1)
		await frames(10)
		var tracker: Control = host._hud.get_node("LevelObjective")
		var history: Button = tracker.get_node("%HistoryToggle")
		var map_button: Button = tracker.get_node("%MapButton")
		check(history.focus_mode == Control.FOCUS_NONE and map_button.focus_mode == Control.FOCUS_NONE,"Battle HUD buttons cannot take keyboard focus in level %d" % level)
		await click(history)
		var expanded: bool = tracker._history_expanded
		check(expanded and root.gui_get_focus_owner() != history,"Mouse still expands history without retaining focus")
		await battle_space("Space after clicking history still dodges")
		check(tracker._history_expanded == expanded,"Space does not toggle task history")
		await click(map_button)
		var map: CanvasLayer = tracker.quest_map
		check(map.root.visible and paused,"Mouse map entry still opens a paused map")
		var before := dodges
		await tap(KEY_SPACE)
		check(map.root.visible and dodges == before,"Map consumes both Space edges without confirming or dodging")
		await click(map.close_button)
		check(not paused and root.gui_get_focus_owner() == null,"Closing map returns to combat without restoring HUD focus")
		await battle_space("Space after closing map dodges instead of reopening it")
		check(not map.root.visible,"Space cannot reopen the old map button")
	# Fourth level has only the shared M map; Tab remains UI focus navigation.
	await ready_dodge()
	var map: CanvasLayer = host._hud.get_node("LevelObjective").quest_map
	await tap(KEY_TAB)
	var before := dodges
	check(not map.root.visible and not paused,"Tab no longer opens the fourth-level map")
	await tap(KEY_M)
	check(map.root.visible and paused,"M opens the unified fourth-level map")
	await tap(KEY_ENTER)
	check(not map.root.visible and not paused and dodges == before,"Enter confirms modal map return without also dodging")
	await battle_space("Fresh Space after modal confirmation still dodges")
	# Restore a formerly focusable HUD button only as a stale-focus test fixture.
	var old_hud := Button.new()
	host._hud.add_child(old_hud)
	old_hud.grab_focus()
	host._commerce.open_shop()
	old_hud.focus_mode = Control.FOCUS_NONE
	await frames()
	host._commerce.shop.get_node("%BackButton").grab_focus()
	before = dodges
	await tap(KEY_SPACE)
	await frames()
	check(host._commerce.view == host._commerce.View.NONE and not paused and root.gui_get_focus_owner() == null and dodges == before,"Shop Space return never restores a stale HUD focus or triggers dodge")
	old_hud.queue_free()
	await battle_space("Fresh Space after shop still dodges")
	await ready_dodge()
	host.set_paused(true)
	await frames()
	host._commerce.open_shop()
	await frames()
	host._commerce.shop.get_node("%BackButton").grab_focus()
	before = dodges
	await tap(KEY_SPACE)
	await frames()
	check(paused and host._commerce.pause_menu.visible and root.gui_get_focus_owner() == host._commerce.pause_menu.get_node("%ResumeButton"),"Shop return to pause preserves normal focused keyboard navigation")
	await tap(KEY_SPACE)
	check(not paused and dodges == before,"Pause keyboard resume does not also trigger dodge")
	# Confirm on key-down deliberately, so the same event resumes before unhandled input.
	await ready_dodge()
	host.set_paused(true)
	await frames()
	var resume: Button = host._commerce.pause_menu.get_node("%ResumeButton")
	resume.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	resume.grab_focus()
	before = dodges
	await key(KEY_SPACE,true)
	check(not paused and dodges == before,"GUI key-down confirmation cannot leak into gameplay after resuming")
	await key(KEY_SPACE,false)
	check(dodges == before and root.gui_get_focus_owner() == null,"Release after key-down confirmation is consumed without a second action")
	resume.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	await battle_space("New Space is not swallowed after modal key-down return")
	await ready_dodge()
	host.set_paused(true)
	await frames()
	resume.grab_focus()
	before = dodges
	await key(KEY_SPACE,true)
	await tap(KEY_ESCAPE)
	await key(KEY_SPACE,true,true)
	await key(KEY_SPACE,false)
	check(not paused and dodges == before,"Closing with Esc while holding Space consumes leftover repeat/release")
	await battle_space("Next distinct Space works after holding Space through close")
	# Real instrument buttons retain both Enter and Space keyboard confirmation.
	var puzzles: Node = host._dungeon.puzzles
	check(host._dungeon.use_station(&"p_dial"),"Real exposure instrument opens")
	var first: Button = puzzles.bench.first_button
	await tap(KEY_TAB)
	check(root.gui_get_focus_owner() != first and puzzles.bench.actions.is_ancestor_of(root.gui_get_focus_owner()) and puzzles.modal_open() and not map.root.visible,"Tab still navigates instrument buttons without opening a map")
	await key(KEY_TAB,true,false,true)
	await key(KEY_TAB,false,false,true)
	check(root.gui_get_focus_owner() == first,"Shift-Tab still navigates back to the first instrument button")
	var exposure: int = puzzles.exposure
	before = dodges
	await tap(KEY_ENTER)
	check(puzzles.exposure == posmod(exposure-1,3) and paused,"Enter still operates the focused instrument button")
	exposure = puzzles.exposure
	await tap(KEY_SPACE)
	check(puzzles.exposure == posmod(exposure-1,3) and dodges == before and paused,"Space still operates instruments without passing through to dodge")
	await tap(KEY_ESCAPE)
	check(host._dungeon.use_station(&"p_photo"),"Photo modal opens with keyboard close button")
	await tap(KEY_SPACE)
	check(not puzzles.modal_open() and not paused and dodges == before,"Instrument Space close returns without also dodging")
	await battle_space("Fresh Space after instrument close still dodges")
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames()
	print("UI_SPACE_FOCUS_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
