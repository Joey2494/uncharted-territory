extends SceneTree
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
var host: Node
var failures := 0
var checks := 0
var lines: Array[String] = []
var captures := false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	captures = "--capture" in OS.get_cmdline_user_args()
	var roles := ["iron"] if captures else ["knight", "lan", "astra", "iron"]
	for role: String in roles:
		var token := "%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
		PROFILE.override_path = "user://gatekeeper-story-%s.cfg" % token
		PROGRESS.override_path = "user://gatekeeper-progress-%s.cfg" % token
		PROFILE.set_coins(1000)
		if role != "knight":
			PROFILE.unlock_character(role)
		PROFILE.set_selected_character(role)
		change_scene_to_file("res://Main.tscn")
		await scene_changed
		await frames(8)
		host = current_scene
		host._on_run_started()
		host._player._invulnerability_remaining = 100000.0
		host.get_node("RunBindings").tutorial.skip()
		var presentation: Node = host._story.get_node("GatekeeperStory")
		presentation.set_process(false)
		lines.clear()
		presentation.line_started.connect(func(_speaker: String, text: String) -> void: lines.append(text))
		var watch: Node3D = host._dungeon.watch
		await go(watch.station.global_position + Vector3(0, 0.05, 1.1))
		watch._answer(3)
		await go(Vector3(0, 0.05, -23))
		check(host._dungeon.get_node("MeleeEnemy").take_damage(999), "MeleeEnemy can be defeated")
		await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
		await create_timer(1.0).timeout
		await go(watch.seal.global_position + Vector3(0, 0.05, 1.1))
		watch._take_order()
		await go(Vector3(0, 0.05, -45))
		check(lines == [presentation.CHALLENGE], role + " hears the entry challenge once")
		check(presentation.subtitle.size.x <= 490.0 and presentation.subtitle.get_theme_font_size("font_size") == 17, "Boss subtitle matches the compact traveler speech size")
		var box: Rect2 = presentation.subtitle.get_global_rect()
		check(box.size.y <= 100 and box.end.y < host._hud.hotbar.get_global_rect().position.y, "守门者首句已按实际行高收紧，物品栏完整可见")
		presentation._challenge()
		check(lines.size() == 1, "repeated encounter signals do not repeat the challenge")
		var boss: CharacterBody3D = host._boss
		var stats: Dictionary = preload("res://data/enemy_balance.gd").ENEMIES.gatekeeper
		check(boss.max_hp == stats.hp and boss.move_speed == stats.speed and boss.charge_damage == stats.damage and boss.charge_windup == 1.0
			and boss.get_node("MeleeAttack").attack_damage == stats.damage, "authored combat stats and attack timing preserved")
		await advance(presentation, 6.0)
		check(boss.take_damage(boss.max_hp), "lethal damage uses the existing defeat")
		check(boss.is_dead() and not boss.get_node("MeleeAttack").can_process(), "defeated actor cannot attack")
		var original_actor: WeakRef = weakref(boss)
		var death: Node = boss.get_node("DeathAnimation")
		check(death._started and boss.get_node("Visuals").visible and death._animator.assigned_animation == &"death/Death_A", "original visible actor immediately plays Death_A")
		check(host._dungeon.get_node("ExitGate")._combat_locked, "封锁保持到最后一页")
		await preload("res://tests/dungeon/battle_reader_check.gd").confirm(self, host)
		await frames(3)
		check(host._dungeon.is_exit_opening() or host._dungeon.is_exit_open(), "normal defeat unlocks the existing exit")
		check(not host._dungeon.has_node("GatekeeperFarewell") and host._dungeon.has_node("BossRemains"), "original corpse presentation replaces the standing farewell")
		var remains: Node3D = host._dungeon.get_node("BossRemains")
		check(remains.find_children("*", "CollisionObject3D", true, false).is_empty(), "remains have no gameplay collision")
		if captures:
			await capture("death_animation", remains)
		await create_timer(1.0).timeout
		check(original_actor.get_ref() == null and is_instance_valid(remains), "original actor is released after completing its death animation and leaves its corpse")
		var corpse_animation: AnimationPlayer = remains.find_child("AnimationPlayer", true, false)
		check(corpse_animation.assigned_animation == &"death/Death_A"
			and is_equal_approx(corpse_animation.current_animation_position, corpse_animation.get_animation(&"death/Death_A").length), "corpse retains the original final fallen pose")
		presentation._on_defeated()
		await advance(presentation, 0.1)
		check(lines.count(presentation.DEFEAT) == 0, "强攻分支不播放交令台词")
		var remaining: float = presentation._remaining
		host.set_paused(true)
		presentation._process(1.0)
		check(presentation._remaining == remaining and not presentation.subtitle.visible, "pause suspends the dialogue clock")
		host.set_paused(false)
		await advance(presentation, 12.0 if role == "iron" else 3.5)
		var expected: Array = [presentation.CHALLENGE]
		if role == "iron":
			expected.append("教官，我还是慢了一步。")
		check(lines == expected, role + " uses the correct complete dialogue branch")
		await advance(presentation, 6.0)
		check(is_instance_valid(remains) and not host._dungeon.has_node("GatekeeperFarewell"), "corpse stays fallen after all dialogue")
		check(not presentation.subtitle.visible, "finished dialogue releases the subtitle")
		presentation._challenge()
		presentation._on_defeated()
		await advance(presentation, 0.2)
		check(lines == expected, "repeated callbacks do not restart the dialogue or departure")
		# 独立检查签名交令的对白。交令成功时没有尸体，不能与上面的强攻结局混为一次。
		var signed_story := preload("res://scripts/integration/gatekeeper_story.gd").new()
		signed_story.story = host._story
		signed_story.host = host
		var signed_lines: Array[String] = []
		signed_story.line_started.connect(func(_speaker: String, text: String) -> void: signed_lines.append(text))
		watch.handed_over = true
		signed_story._on_defeated()
		signed_story._on_defeated()
		watch.handed_over = false
		var expected_signed := [presentation.DEFEAT]
		if role == "iron": expected_signed.append_array([presentation.IRON_RELEASE, presentation.IRON_REPLY])
		check(signed_lines == expected_signed and signed_lines.count(presentation.DEFEAT) == 1, role + " 交令分支对白仅触发一次")
		signed_story.free()
		if captures:
			await capture("fallen", remains)
		var count := lines.size()
		host.get_node("RunBindings").return_to_menu()
		while current_scene == host or current_scene == null or root.has_node("LoadingScreen"):
			await process_frame
		await frames(4)
		check(current_scene._run_state == current_scene.RunState.MENU and lines.size() == count, "returning to the menu cancels presentation cleanly")
		root.get_node("MusicManager").stop_music()
	current_scene.queue_free()
	await frames(4)
	print("GATEKEEPER_STORY_RESULT %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func advance(presentation: Node, seconds: float) -> void:
	for tick in ceili(seconds * 20):
		presentation._process(0.05)
		await process_frame

func go(point: Vector3) -> void:
	host._player.global_position = point
	host._player.velocity = Vector3.ZERO
	for i in 12:
		await physics_frame
	for frame in 90:
		if not host._player.has_meta("arrival_protection"): break
		await physics_frame
	await frames(3)
	var codex: Node = host.get_node("EnemyCodexController")
	if codex.is_open():
		codex.screen.back_requested.emit()
		await frames(3)

func capture(shot_name: String, remains: Node3D) -> void:
	var camera: Camera3D = host._dungeon.get_node("Camera3D")
	var saved := camera.global_transform
	var labels: Array[Node] = host._dungeon.find_children("*", "Label3D", true, false).filter(func(label: Node3D) -> bool: return label.visible)
	for label: Node3D in labels:
		label.hide()
	host.get_node("UILayer").hide()
	host._commerce.hide()
	host._player.hide()
	camera.set_physics_process(false)
	camera.set_process(false)
	camera.position = remains.global_position + Vector3(-3.5, 3.0, 4.5)
	camera.look_at(remains.global_position + Vector3.UP * 0.4)
	await frames(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/gatekeeper_%s.png" % shot_name)
	camera.global_transform = saved
	for label: Node3D in labels:
		label.show()
	host._player.show()
	host._commerce.show()
	host.get_node("UILayer").show()
	camera.set_physics_process(true)
	camera.set_process(true)

func frames(count: int) -> void:
	for i in count:
		await process_frame

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)
