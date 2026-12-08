extends SceneTree
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
const ITEMS = preload("res://data/item_catalog.gd")
var host: Node
var player: CharacterBody3D
var bars: CanvasLayer
var checks := 0
var failures := 0
var settlements := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ",message)
func frames(n := 5) -> void:
	for i in n: await physics_frame
func hidden() -> bool:
	return not bars.hp_bar.visible and not bars.energy_bar.visible and not bars.hp_text.visible and not bars.energy_text.visible
func shown() -> bool:
	return bars.hp_bar.visible and bars.energy_bar.visible and bars.hp_text.visible and bars.energy_text.visible
func boot() -> void:
	paused = false
	change_scene_to_file("res://Main.tscn")
	await frames(12)
	host = current_scene
	if host.has_node("EnemyCodexController"): host.get_node("EnemyCodexController")._auto_popup = false
	player = host._player
	bars = player.get_node("PlayerOverheadBars")
	check(hidden(),"main menu starts with all four overhead controls hidden")
	host._on_run_started()
	host.get_node("RunBindings").tutorial.skip()
	check(shown(),"run-start signal displays bars immediately before a process frame")
	await frames()
func lethal_hit() -> void:
	host._items.guard_active = false
	player.shield = 0
	player._invulnerability_remaining = 0.0
	player._dodge_invulnerability_remaining = 0.0
	bars.set_process(false)
	check(shown(),"live controls visible before lethal damage with processing stopped")
	check(player.take_direct_damage(999,player.global_position+Vector3.RIGHT),"actual lethal damage accepted")
	check(player.is_dead() and host.get_run_state()==host.RunState.DYING,"fatal hit starts original death animation")
	check(hidden(),"died signal hides both bars and both labels synchronously")
	check(not bars.is_processing() and not host._dungeon.can_process(),"hide survives disabled world and stopped overhead processing")
	await frames(8)
	check(hidden() and host.get_run_state()==host.RunState.DYING,"death presentation keeps controls hidden")
	for i in 180:
		if host.get_run_state()!=host.RunState.DYING: break
		await physics_frame
	check(host.get_run_state()==host.RunState.REVIVE and host._revive.panel.visible,"original death choice opens after animation")
	check(player.get_node("DeathAnimation")._completed and hidden(),"completed death animation and choice retain no overhead controls")
func go(at: Vector3) -> void:
	player.global_position = at
	await frames(12)
func run() -> void:
	var token := str(Time.get_ticks_usec())
	PROFILE.override_path = "user://overhead-lifecycle-"+token+".cfg"
	PROGRESS.override_path = "user://overhead-lifecycle-progress-"+token+".cfg"
	PROFILE.ensure_loaded()
	PROFILE.inventory[ITEMS.REVIVE_CARD] = 2
	PROFILE.coins = 1000
	PROFILE.save()
	await boot()
	var location := player.global_position
	await lethal_hit()
	player.energy = 7.5 # No energy signal: revived must pull the authoritative value itself.
	var count: int = host._items.get_revive_card_count()
	host._revive.request_use()
	check(host.get_run_state()==host.RunState.PLAYING and not player.is_dead(),"real revival service restores gameplay")
	check(shown(),"revived signal restores every control without waiting for _process")
	check(player.global_position.distance_to(location)<.2,"revival remains at original death position")
	check(host._items.get_revive_card_count()==count-1,"original service consumes one revival card")
	check(bars.hp_text.text=="%d/%d" % [player.hp,player.max_hp] and bars.hp_bar.value==float(player.hp)/player.max_hp,"revival synchronizes true health and maximum")
	check(bars.energy_text.text=="7.5/%s" % bars._number(player.max_energy) and is_equal_approx(bars.energy_bar.value,7.5/player.max_energy),"revival resynchronizes unsignalled magic value")
	player.spend_energy(1)
	check(bars.energy_text.text=="6.5/%s" % bars._number(player.max_energy),"normal resource updates continue after revival")
	await frames(8)
	check(shown(),"resumed frames keep revived controls visible")
	await lethal_hit()
	host._revive.abandon()
	check(host.get_run_state()==host.RunState.DEAD and hidden(),"abandoning death choice leaves bars and labels hidden")
	await boot()
	player._invulnerability_remaining = 100000
	await create_timer(1.1).timeout
	await go(Vector3(0,.05,-23))
	check(host._dungeon.get_node("MeleeEnemy").take_damage(999),"actual courtyard clear")
	await create_timer(1.1).timeout
	await go(Vector3(22,.05,-23))
	check(host._boss.take_damage(999),"actual boss defeat")
	await create_timer(1.2).timeout
	check(host._dungeon.is_exit_open(),"normal level exit opens")
	host.run_finished.connect(func() -> void: settlements += 1)
	bars.set_process(false)
	await go(Vector3(30,.05,-45))
	check(host.get_run_state()==host.RunState.VICTORY and host._hud.get_result_screen()!=null,"real exit reaches victory settlement")
	check(settlements==1 and hidden(),"settlement signal hides every overhead control despite disabled processing")
	player.hp_changed.emit(player.hp,player.max_hp)
	player.energy_changed.emit(player.energy,player.max_energy)
	check(hidden(),"late health or magic signals cannot redisplay settlement controls")
	player.revived.emit()
	check(hidden(),"late revival signal cannot revive ended-run controls")
	await frames(6)
	check(hidden(),"settlement presentation has no lingering bars or values")
	current_scene.queue_free()
	await frames()
	root.get_node("MusicManager").stop_music()
	print("OVERHEAD_LIFECYCLE_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
