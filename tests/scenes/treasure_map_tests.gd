extends SceneTree
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
const SELECTOR = preload("res://scenes/ui/level_select.tscn")
var checks := 0
var failures := 0
var selections: Array = []
var backs := 0
var menu: Control

# Exercises future sequential unlocking without modifying the test build's rules.
class GatedProgress extends RefCounted:
	var source: RefCounted
	var count := 1
	var path: String:
		get: return source.path
	var message: String:
		get: return source.message
	func _init(backing: RefCounted) -> void: source = backing
	func is_unlocked(id: StringName) -> bool:
		return int(String(id).trim_prefix("level")) <= count
	func has_played(id: StringName) -> bool: return source.has_played(id)
	func is_completed(id: StringName) -> bool: return source.is_completed(id)
	func get_last_played_level() -> StringName: return source.get_last_played_level()
	func complete(level: int) -> void:
		source.complete(level)
		count = mini(level+1,4)

func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ",label)
func frames(n := 4) -> void:
	for i in n: await process_frame
func capture(label: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/treasure-map-"+label+".png")
func click(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
		await frames(2)
func key(code: Key) -> void:
	for pressed: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		root.push_input(event, true)
		await frames(2)
func fixture(progress: RefCounted) -> void:
	menu = SELECTOR.instantiate()
	menu.hide()
	root.add_child(menu)
	var levels: Array[Dictionary] = []
	for i in 4: levels.append({"id":StringName("level%d" % (i+1)),"name":"fixture"})
	menu.configure(levels,progress)
	menu.level_selected.connect(func(id: StringName) -> void: selections.append(id))
	menu.back_requested.connect(func() -> void: backs += 1)
	menu.show_menu()
	await frames()

func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	var path := "res://.godot/atlas-fixture-%d.cfg" % Time.get_ticks_usec()
	var progress := PROGRESS.new(path)
	await fixture(progress)
	check(menu._revealed == PackedFloat32Array([1,1,1,1,0,0,0]),"all four unlocked test-build regions are fully clear on entry")
	check(menu._buttons.size()==4 and menu.REGION_CENTERS.size()==7,"four real entrances and seven fog regions")
	check(not FileAccess.file_exists(path),"opening fresh atlas never creates a campaign save")
	for i in 4:
		check(not menu.get_level_button(StringName("level%d" % (i+1))).disabled,"preserve existing test-build access")
	await verify_cloud_render()
	await capture("test-build")
	await click(menu.get_level_button(&"level2"))
	check(selections==[&"level2"],"mouse launches original stage id without changing access rules, got "+str(selections))
	menu.get_level_button(&"level1").grab_focus()
	await key(KEY_ENTER)
	check(selections==[&"level2",&"level1"],"native keyboard entry")
	await click(menu.start_button)
	await key(KEY_ESCAPE)
	check(backs==2,"original return action and Escape")
	menu.queue_free()
	await frames()
	var gated := GatedProgress.new(PROGRESS.new(path+"-gated"))
	await fixture(gated)
	check(menu._revealed == PackedFloat32Array([1,0,0,0,0,0,0]),"locked areas start under clouds")
	check(menu.get_level_button(&"level2").disabled,"cloud appearance does not unlock a locked entrance")
	await capture("fresh")
	gated.complete(1)
	var digest := FileAccess.get_sha256(gated.path)
	menu.refresh_progress()
	await create_timer(.9).timeout
	check(menu._revealed[1]>.05 and menu._revealed[1]<.95,"completion disperses fog gradually")
	await capture("revealing")
	await create_timer(1.7).timeout
	check(is_equal_approx(menu._revealed[1],1.0) and menu.get_level_button(&"level2").text.contains("星煤矿井"),"next terrain and name fully revealed")
	check(FileAccess.get_sha256(gated.path)==digest,"map animation never rewrites save")
	await capture("next-region")
	for dimensions in [Vector2i(1280,720),Vector2i(720,720),Vector2i(480,800),Vector2i(640,360)]:
		root.size = dimensions
		await frames(8)
		var bounds := menu.get_global_rect()
		for button: Button in menu._buttons.values():
			check(bounds.encloses(button.get_global_rect()),"entry stays inside viewport "+str(dimensions))
		check(bounds.encloses(menu.start_button.get_global_rect()),"footer fits "+str(dimensions))
		var paper: Rect2 = menu._paper.get_global_rect()
		check(paper.get_center().distance_to(bounds.get_center()) < 1., "atlas centred "+str(dimensions))
		check(bounds.encloses(paper) and absf(paper.size.aspect()-1.5)<.005, "atlas fits without distortion "+str(dimensions))
		check(menu.start_button.global_position.y > paper.end.y, "separate return action "+str(dimensions))
		check(menu._paper.size.is_equal_approx(menu._fog.size),"fog tracks map size "+str(dimensions))
		await capture("%dx%d" % [dimensions.x,dimensions.y])
	menu.queue_free()
	await frames()
	await fixture(gated)
	check(menu._revealed[1]==1.0 and menu._reveal_tweens.is_empty(),"scene recreation keeps seen frontier without replaying animation")
	check(FileAccess.get_sha256(gated.path)==digest,"reopening atlas preserves original save bytes")
	gated.complete(2)
	gated.complete(3)
	gated.complete(4)
	menu.refresh_progress()
	await create_timer(2.6).timeout
	check(menu._revealed==PackedFloat32Array([1,1,1,1,0,0,0]),"all real locations visible and final three positions remain fog")
	root.size = Vector2i(1280,720)
	await frames(8)
	await capture("explored")
	digest = FileAccess.get_sha256(gated.path)
	menu.queue_free()
	await frames()
	# A separate UI session using an existing save exposes visited places immediately.
	preload("res://scenes/ui/level_select.gd")._seen_by_save.clear()
	await fixture(PROGRESS.new(gated.path))
	check(menu._revealed==PackedFloat32Array([1,1,1,1,0,0,0]),"existing completed save loads without losing explored areas")
	check(FileAccess.get_sha256(gated.path)==digest,"legacy-save read is byte-preserving")
	menu.queue_free()
	await frames()
	root.get_node("MusicManager").stop_music()
	print("TREASURE_MAP_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func verify_cloud_render() -> void:
	if "--capture" not in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	var cloudy := root.get_texture().get_image()
	menu._fog.hide()
	await RenderingServer.frame_post_draw
	var clear := root.get_texture().get_image()
	menu._fog.show()
	var map_rect: Rect2 = menu._paper.get_global_rect()
	# Compare pixels in every illustration, including where future clouds overlap.
	for i in 4:
		var box: Vector4 = menu.CLEAR_RECTS[i]
		var delta := 0.0
		for dx in [-.65,0.0,.65]:
			for dy in [-.65,0.0,.65]:
				var uv := Vector2(box.x+box.z*dx,box.y+box.w*dy)
				var p := Vector2i(map_rect.position+uv*map_rect.size)
				var a := cloudy.get_pixelv(p)
				var b := clear.get_pixelv(p)
				delta = maxf(delta,Vector3(a.r-b.r,a.g-b.g,a.b-b.b).length())
		check(delta<.015,"unlocked illustration %d is not covered by neighbouring clouds" % (i+1))
	var sample_uv := menu.REGION_CENTERS[5] as Vector2
	var pixel := Vector2i(map_rect.position+sample_uv*map_rect.size)
	var dark := cloudy.get_pixelv(pixel)
	var paper := clear.get_pixelv(pixel)
	check(dark.get_luminance()<paper.get_luminance()-.1,"unavailable future terrain has a visible cloud volume")
	var changed := 0.0
	await create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	var later := root.get_texture().get_image()
	for y in 6:
		for x in 6:
			var uv := sample_uv+Vector2(x-3,y-3)*.012
			var p := Vector2i(map_rect.position+uv*map_rect.size)
			var a := cloudy.get_pixelv(p)
			var b := later.get_pixelv(p)
			changed += absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)
	check(changed>.03,"cloud layers drift and roll while the map remains still")
