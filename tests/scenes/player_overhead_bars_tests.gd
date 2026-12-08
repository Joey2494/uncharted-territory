extends SceneTree
## 玩家头顶小 Boss 样式红蓝条与旁侧数值、实时更新及镜头跟随。
const PROFILE = preload("res://scripts/integration/player_profile.gd")
var host: Node
var player: CharacterBody3D
var bars: CanvasLayer
var failures := 0

func _initialize() -> void:
	PROFILE.override_path = "user://player-overhead-bars-%d.cfg" % Time.get_ticks_usec()
	preload("res://scripts/integration/campaign_progress.gd").override_path = "user://player-overhead-progress-%d.cfg" % Time.get_ticks_usec()
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func frames(n := 8) -> void:
	for i in n: await physics_frame

func run() -> void:
	change_scene_to_file("res://Main.tscn")
	for i in 20: await process_frame
	host = current_scene
	host._on_run_started()
	await frames(6)
	player = host._player
	bars = player.get_node("PlayerOverheadBars")
	check(bars != null, "玩家接入头顶悬浮条")
	if bars == null:
		quit(1); return
	check(bars.get_child_count() == 4, "上下两条与各自的数值标签")
	var hp: ProgressBar = bars.hp_bar
	var energy: ProgressBar = bars.energy_bar
	check(hp is ProgressBar and energy is ProgressBar, "使用与Boss血条一致的进度条填充")
	var hp_fill: StyleBoxFlat = hp.get("theme_override_styles/fill") as StyleBoxFlat
	var energy_fill: StyleBoxFlat = energy.get("theme_override_styles/fill") as StyleBoxFlat
	check(hp_fill.bg_color == Color("ed3e38") and energy_fill.bg_color == Color(0.22, 0.58, 0.94, 1.0), "生命采用小 Boss 红色、魔力采用蓝色")
	check(hp_fill.get_corner_radius(0) == 3 and energy_fill.get_corner_radius(0) == 3, "红蓝填充采用圆角矩形")
	for bar: ProgressBar in [hp, energy]:
		var background: StyleBoxFlat = bar.get_theme_stylebox("background")
		check(background.bg_color == Color("111519") and background.border_color == Color.WHITE
			and background.border_width_left == 1 and background.get_corner_radius(0) == 4, "深色圆角底槽与白色边框")
	check(hp.position.y < energy.position.y and is_equal_approx(hp.size.x, energy.size.x), "两条上下排列且等宽")
	check(bars.hp_text.text == "%d/%d" % [player.hp,player.max_hp] and bars.energy_text.text == "%s/%s" % [bars._number(player.energy),bars._number(player.max_energy)], "首次显示真实当前值与上限")
	check(bars.hp_text.position.x >= hp.get_rect().end.x and bars.energy_text.position.x >= energy.get_rect().end.x, "数值在各条右侧且不压住填充")
	check(not bars.hp_text.get_rect().intersects(bars.energy_text.get_rect()), "上下数值不重叠")
	check(is_equal_approx(hp.value, 1.0) and is_equal_approx(energy.value, 1.0), "满值时填充完整")

	check(player.take_direct_damage(1, player.global_position + Vector3.RIGHT), "真实受伤改变生命")
	check(is_equal_approx(hp.value, float(player.hp) / float(player.max_hp)), "生命条随真实生命实时更新")
	check(bars.hp_text.text == "%d/%d" % [player.hp,player.max_hp], "真实受伤后生命数值同步")
	check(player.spend_energy(2.0), "真实消耗魔力")
	check(is_equal_approx(energy.value, player.energy / player.max_energy), "魔力条随真实魔力实时更新")
	check(bars.energy_text.text == "%s/%s" % [bars._number(player.energy),bars._number(player.max_energy)], "真实消耗后魔法数值同步")
	player.energy_changed.emit(12.5,75.25)
	check(bars.energy_text.text == "12.5/75.25", "小数魔法值及上限正确显示")
	player.energy_changed.emit(0.0,75.25)
	check(energy.value == 0.0 and bars.energy_text.text == "0/75.25", "魔法耗尽仍显示空槽及零值")
	player.energy_changed.emit(player.energy,player.max_energy)

	var before_move := hp.position
	player.global_position += Vector3(3, 0, 0)
	await frames(3)
	check(hp.position != before_move, "角色移动时悬浮条跟随头部位置")

	var camera: Camera3D = host._dungeon.get_node("Camera3D")
	camera.set_process(false)
	var before_camera := hp.position
	camera.global_position += Vector3(0, 8, 0)
	await frames(3)
	check(hp.position != before_camera, "镜头变化时悬浮条保持在角色头部投影位置")
	var far_width := hp.size.x
	camera.global_position -= Vector3(0, 14, 0)
	await frames(3)
	check(hp.size.x > far_width, "镜头靠近时条形按距离放大")
	var enemy_label := preload("res://scenes/ui/enemy_health_label_3d.gd").new()
	check(far_width >= enemy_label.minimum_width * 1.25 and hp.size.x <= enemy_label.maximum_width * 1.25, "按小 Boss 投影尺寸放大25%，保持紧凑范围")
	enemy_label.free()
	camera.set_physics_process(false)
	camera.global_position = player.global_position + Vector3(0,2,10)
	camera.look_at(camera.global_position + Vector3.BACK)
	await frames(3)
	check(not hp.visible and not energy.visible and not bars.hp_text.visible and not bars.energy_text.visible, "人物在镜头背后时条与数值同时隐藏")
	camera.set_process(true)

	if FileAccess.file_exists(PROFILE.override_path): DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE.override_path))
	print("PLAYER_OVERHEAD_BARS: ", failures, " failures")
	current_scene.queue_free()
	await frames(3)
	root.get_node("MusicManager").stop_music()
	quit(1 if failures else 0)
