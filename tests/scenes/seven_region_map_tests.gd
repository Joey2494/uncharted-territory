extends SceneTree
const SELECTOR = preload("res://scenes/ui/level_select.tscn")
var checks := 0
var failures := 0
class History extends RefCounted:
	var path := "res://.godot/seven-map-fixture.cfg"
	var message := ""
	var finished := 0
	func is_unlocked(id: StringName) -> bool: return int(String(id).trim_prefix("level"))<=finished+1
	func has_played(_id: StringName) -> bool: return false
	func is_completed(id: StringName) -> bool: return int(String(id).trim_prefix("level")) <= finished
	func get_last_played_level() -> StringName: return &""
func _initialize() -> void: run.call_deferred()
func frames(n := 5) -> void:
	for i in n: await process_frame
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)
func capture(label: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args(): return
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png("res://.godot/seven-map-"+label+".png")
func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1280,720)
	var history := History.new()
	var menu := SELECTOR.instantiate()
	root.add_child(menu)
	var levels: Array[Dictionary] = []
	for i in 7: levels.append({"id":StringName("level%d" % (i+1)),"name":"fixture"})
	menu.configure(levels,history)
	menu.show_menu()
	await frames()
	check(menu._buttons.size() == 7,"seven independent entries")
	check(menu._revealed == PackedFloat32Array([1,0,0,0,0,0,0]),"sequential history conceals future regions")
	for i in range(1,7):
		var button: Button = menu.get_level_button(StringName("level%d" % (i+1)))
		check(not button.visible and button.disabled,"future entry and name concealed "+str(i+1))
	await capture("fresh")
	if "--capture" in OS.get_cmdline_user_args():
		menu._fog.hide()
		await frames()
		RenderingServer.force_draw(false)
		var rendered := root.get_texture().get_image()
		var blank: Image = menu._paper.material.get_shader_parameter("hidden_paper").get_image()
		for i in range(1,7):
			var uv: Vector2 = menu.REGION_CENTERS[i]
			var actual := rendered.get_pixelv(Vector2i(menu._paper.global_position+menu._paper.size*uv))
			var expected := blank.get_pixelv(Vector2i(Vector2(blank.get_size())*uv))
			var error := absf(actual.r-expected.r)+absf(actual.g-expected.g)+absf(actual.b-expected.b)
			check(error < .18,"future terrain absent even with clouds removed "+str(i+1))
		menu._fog.show()
	for completed in range(1,7):
		history.finished = completed
		menu.refresh_progress()
		await create_timer(.75).timeout
		check(menu._revealed[completed] > 0 and menu._revealed[completed] < 1,"clouds disperse gradually "+str(completed+1))
		await create_timer(1.8).timeout
		check(menu._revealed[completed] == 1 and menu.get_level_button(StringName("level%d" % (completed+1))).visible,"next landmark and name revealed "+str(completed+1))
		if completed < 6: check(menu._revealed[completed+1] == 0,"later region stays concealed")
		if completed == 4: await capture("five")
	check(not menu.get_level_button(&"level6").disabled and not menu.get_level_button(&"level7").disabled,"sixth and seventh use their actual unlocked entries")
	await capture("all")
	for dimensions in [Vector2i(1280,720),Vector2i(800,800),Vector2i(480,800)]:
		root.size = dimensions
		await frames()
		for button: Button in menu._buttons.values():
			check(menu._paper.get_global_rect().encloses(button.get_global_rect()),"entry stays on parchment "+str(dimensions))
		await capture(str(dimensions.x))
	menu.queue_free()
	await frames()
	root.get_node("MusicManager").stop_music()
	print("SEVEN_REGION_MAP: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
