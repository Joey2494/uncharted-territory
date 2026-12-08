extends SceneTree
## 对照截图的 16:10 以及窄窗。通过正式战役宿主触发首领面板。
const PROFILE := preload("res://scripts/integration/player_profile.gd")
const PROGRESS := preload("res://scripts/integration/campaign_progress.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	PROFILE.override_path = "user://boss-hud-%d.cfg" % OS.get_process_id()
	PROGRESS.override_path = "user://boss-progress-%d.cfg" % OS.get_process_id()
	root.mode = Window.MODE_WINDOWED
	for path: String in ["res://Main.tscn", "res://scenes/dungeon/Level02Run.tscn", "res://scenes/dungeon/Level03Run.tscn", "res://scenes/dungeon/Level04Run.tscn"]:
		change_scene_to_file(path)
		await settle()
		var host := current_scene
		host._on_run_started()
		var bar: Control = host._boss_bar
		for dimensions: Vector2i in [Vector2i(1440,900), Vector2i(1280,720), Vector2i(720,720), Vector2i(480,800)]:
			root.size = dimensions
			host._on_boss_battle_started()
			bar.update_hp(19,24)
			bar.update_state("冲锋")
			await settle()
			var rect := bar.get_global_rect()
			var viewport := root.get_visible_rect().size
			print("L%d %s viewport=%s boss=%s" % [host.level_id, dimensions, viewport,rect])
			check(rect.position.y <= 26 and rect.end.y <= viewport.y*0.20, "靠近顶边")
			check(rect.size.x <= viewport.x*0.50 and absf(rect.get_center().x-viewport.x/2) <= viewport.x*0.10, "在屏幕顶部中央且宽度受限")
			for other: Control in [host._hud.get_node("Panel"),host._hud.get_node("ResourcesPanel"),host._hud.get_node("LevelObjective"),host._commerce.shortcut]:
				check(not rect.intersects(other.get_global_rect()), "避开 "+other.name)
			check(bar.hp_label.text == "HP 19/24" and bar.state_label.text == "冲锋", "生命和招式完整")
			bar.update_state("守卫仍在或已达三批上限 · 改放脉冲种子")
			await settle()
			check(bar.get_global_rect().position.is_equal_approx(rect.position) and is_equal_approx(bar.size.x * bar.scale.x, rect.size.x), "阶段长文不挤移血条")
			bar.show_defeated()
			await settle()
			check(not bar.visible and host._hud.get_node("Panel").position.y <= 24.1, "退场复原")
	print("BOSS_HEADER %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func settle() -> void:
	for i in 8: await process_frame

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ",description)
