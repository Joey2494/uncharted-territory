extends Node
## 导出模板不接受 --script；测试包只允许白名单自检，不接受外部脚本路径。
const SUITES := ["test_s08_battle_page","contextual_tutorial_tests","test_level03_tomb_art",
	"test_enemy_traversal","test_combat_clearance","test_mine_switch_input","test_restart_choices",
	"room_frame_sample","playtest_fixes","test_mine_playtest","test_mine_combat_pace","test_level03_04_retry","test_depths_playtest","test_level03_tide","test_level04_story","test_level04_map_migration","test_level06_art","test_level05_atmosphere",
	"test_fire_night_connection","test_level07_victory_reel","test_level07_art","test_level07_echo","test_level04_enemy_integration",
	"test_level03_story","test_level02_story","test_depths_campaign","test_depths_access","test_v4_night","test_depths_attacks","test_early_routes","test_secret_door", "test_room_progress", "test_gate_lifecycle",
	"test_gate_integration", "test_level02_layout",
	"test_energy_relay", "test_level02_integration", "test_level02_navigation", "test_level02_spawn",
	"test_campaign_flow", "test_export_presentation", "capture_campaign",
	"test_level04_routes", "test_level04_combat", "test_level04_camera_run", "test_level04_menu",
	"test_level04_geometry", "test_level04_instruments", "test_level04_dome_visibility", "test_level04_campaign",
	"test_level04_campaign_routes", "test_campaign_story", "test_adventure_early", "adventure_reader_tests", "test_level02_route_walk", "continue_progress_tests",
	"test_level03_campaign", "test_level03_enemy_integration", "boss_header_tests", "interaction_bubble_tests",
	"test_level05_campaign", "test_level05_rehearsal", "test_level05_projectile_cover", "test_level03_projectile_occlusion"]

func _ready() -> void:
	_launch.call_deferred()

func _launch() -> void:
	var tree := get_tree()
	var args := OS.get_cmdline_user_args()
	var suite_flag := "--observatory-test" if args.has("--observatory-test") else "--week09-test"
	if args.has("--seven-v4-test"): suite_flag = "--seven-v4-test"
	if not args.has(suite_flag):
		if ProjectSettings.get_setting("application/playtest/direct_levels",false):
			var profile := preload("res://scripts/integration/player_profile.gd")
			profile.ensure_loaded()
			if not profile.has_saved_profile():
				profile.unlocked.assign(["knight","lan","iron","astra"])
				profile.save()
			preload("res://scripts/integration/menu_navigation.gd").pending_level_select = true
		var scene := "res://scenes/dungeon/Level04Practice.tscn" if args.has("--observatory") else "res://scenes/ui/LoadingEntry.tscn"
		var error := tree.change_scene_to_file(scene)
		if error != OK:
			push_error("无法加载 %s（%s）" % [scene, error_string(error)])
			tree.quit(1)
		return
	var index := args.find(suite_flag) + 1
	if index >= args.size() or (args[index] != "smoke" and not args[index] in SUITES):
		push_error("无效的测试包自检名称")
		tree.quit(2)
		return
	# 直接从测试包分派时，测试内部启动的正式菜单也应走正常开局。
	tree.set_meta("package_self_test_started", true)
	var path := "res://tools/export/package_smoke.gd" if args[index] == "smoke" else "res://tests/dungeon/%s.gd" % args[index]
	if args[index] in ["room_frame_sample","playtest_fixes"]:
		path = "res://tests/%s.gd" % args[index]
	if args[index] in ["contextual_tutorial_tests", "continue_progress_tests", "boss_header_tests", "adventure_reader_tests", "interaction_bubble_tests"]:
		path = "res://tests/scenes/%s.gd" % args[index]
	var script := load(path) as Script
	if script == null:
		push_error("测试资源加载失败：" + path)
		tree.quit(2)
		return
	# 复用源码的 SceneTree 验收脚本，避免维护两套断言。先移除启动场景。
	tree.current_scene = null
	queue_free()
	tree.set_script(script)
	tree.call("_initialize")
