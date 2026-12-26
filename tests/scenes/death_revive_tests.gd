extends SceneTree
const PROFILE := preload("res://scripts/integration/player_profile.gd")
const PROGRESS := preload("res://scripts/integration/campaign_progress.gd")
var checks := 0
var failures := 0
var cards := 0
var done := Callable()
var requests := 0
var host: Node
func _initialize() -> void:
	PROFILE.override_path = "user://death-choice-profile.cfg"
	PROGRESS.override_path = "user://death-choice-progress.cfg"
	run.call_deferred()
func frames(n := 8) -> void:
	for i in n: await process_frame
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ",label)
func start() -> void:
	change_scene_to_file("res://Main.tscn")
	await frames(20)
	host = current_scene
	host._on_run_started()
	await frames()
func kill() -> void:
	host._items.guard_active = false
	host._player.shield = 0
	host._player._invulnerability_remaining = 0.0
	host._player.take_damage(999)
func wait_death() -> void:
	for i in 240:
		if host._run_state != host.RunState.DYING: break
		await physics_frame
	await frames()
func capture(label: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args(): return
	await frames(12)
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(OS.get_environment("GODOT_TEST_OUTPUT_DIR").path_join(label+".png")) == OK,"Capture "+label)
func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	root.push_input(event)
	await frames(2)
func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	await start()
	kill()
	await wait_death()
	check(host._run_state == host.RunState.REVIVE and host._revive.panel.visible and host._revive.use_button.disabled,"No-card death still offers purchase and restart")
	check(host._player.get_node("DeathAnimation")._completed,"Original death animation completes before the existing settlement")
	await capture("01-no-card-death")
	await start()
	cards = 2
	host._revive.configure(func(): return cards,func(_token,_player,completion):
		requests += 1
		done = completion)
	host._items._change_gold(7)
	var gold: int = host._items.gold
	var position: Vector3 = host._player.global_position
	kill()
	check(host._run_state == host.RunState.DYING and not host._revive.panel.visible,"Original death animation finishes before the choice appears")
	await wait_death()
	var choice: Node = host._revive
	check(host._run_state == host.RunState.REVIVE and choice.panel.visible,"Card holder receives a death choice")
	check(choice.use_button.text == "使用复活卡" and choice.abandon_button.text == "重新开始" and "2" in choice.count_label.text,"Two choices and authoritative card count displayed")
	check(host._dungeon.process_mode == Node.PROCESS_MODE_DISABLED and not host.set_paused(true),"World is frozen and pause cannot stack")
	var elapsed: float = host._elapsed_seconds
	await frames(10)
	check(host._elapsed_seconds == elapsed,"Run clock stops while choosing")
	await key(KEY_SPACE,true)
	await key(KEY_SPACE,false)
	check(requests == 0 and choice.panel.visible,"Space down and up cannot accidentally use a card")
	await capture("02-revive-choice")
	root.size = Vector2i(720,1080)
	await capture("04-narrow-choice")
	root.size = Vector2i(1280,720)
	await frames()
	choice.use_button.pressed.emit()
	var token: String = choice._request
	check(requests == 1 and choice.use_button.disabled and choice.retry_button.disabled and choice.abandon_button.disabled and not host.retry_checkpoint(),"Use request locks both retry and restart")
	choice.use_button.pressed.emit()
	choice.abandon()
	check(requests == 1 and choice.panel.visible,"Pending use cannot duplicate or be abandoned mid-transaction")
	check(not choice.resolve_use("stale",true),"Stale callback is ignored")
	done.call(false,"使用失败，请重试")
	check(not choice.use_button.disabled and cards == 2 and "失败" in choice.feedback.text,"Failure allows retry without UI-side card consumption")
	await capture("03-use-failed")
	choice.use_button.pressed.emit()
	done.call(true)
	check(choice.panel.visible and host._run_state == host.RunState.REVIVE,"A success label without actual actor restoration cannot resume combat")
	choice.use_button.pressed.emit()
	# Test service fixture only: production module never modifies these actor values.
	cards -= 1
	host._player._dead = false
	host._player.hp = host._player.max_hp
	host._player.set_physics_process(true)
	var death: Node = host._player.get_node("DeathAnimation")
	death._started = false
	death._completed = false
	death._elapsed = 0.0
	done.call(true)
	await frames()
	check(host._run_state == host.RunState.PLAYING and not choice.panel.visible and cards == 1,"Authoritative consumption and actor restoration resume the same run")
	check(host._items.gold == gold and host._player.global_position.distance_to(position) < 2,"Revival does not reset the map or lose run wallet")
	check(not choice.resolve_use(token,true),"Old result cannot revive twice")
	kill()
	await wait_death()
	check(choice.panel.visible and "1" in choice.count_label.text,"Next death offers the remaining card again")
	await key(KEY_ESCAPE,true)
	await key(KEY_ESCAPE,false)
	check(choice.panel.visible and choice.retry_button.has_focus(),"Escape focuses checkpoint retry without spending resources")
	choice.abandon()
	check(host._run_state == host.RunState.DEAD and not choice.panel.visible and cards == 1,"Give up enters original death settlement without consuming a card")
	check(host._items.pending_gold() == 0,"Giving up discards the deferred run reward through the original failure path")
	await start()
	cards = 1
	host._revive.configure(func(): return cards)
	kill()
	cards = 0
	await wait_death()
	check(host._run_state == host.RunState.REVIVE and host._revive.use_button.disabled,"Card disappearing during animation keeps purchase and restart available")
	await start()
	cards = 1
	host._revive.configure(func(): return cards)
	kill()
	await wait_death()
	choice = host._revive
	choice.use_button.pressed.emit()
	check(choice.panel.visible and "尚未接入" in choice.feedback.text,"Missing service never fakes consumption or resurrection")
	cards = 0
	choice.use_button.pressed.emit()
	check(host._run_state == host.RunState.REVIVE and choice.panel.visible and choice.use_button.disabled,"Count is checked again before use; zero cards keep death choices")
	root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames()
	print("DEATH_REVIVE_RESULT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
