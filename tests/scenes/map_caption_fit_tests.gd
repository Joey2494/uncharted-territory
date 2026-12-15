extends SceneTree
const MAP = preload("res://scenes/ui/level_select.tscn")
const HISTORY = preload("res://tests/scenes/seven_region_map_tests.gd").History
var checks := 0
var failures := 0
func _initialize() -> void: run.call_deferred()
func frames() -> void:
	for i in 6: await process_frame
func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",description)
func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.content_scale_size = Vector2i.ZERO
	var menu := MAP.instantiate()
	root.add_child(menu)
	var history := HISTORY.new()
	history.path = "res://.godot/map-caption-fit.cfg"
	history.finished = 7
	var levels: Array[Dictionary] = []
	for i in 7: levels.append({"id":StringName("level%d" % (i+1)),"name":"fixture"})
	menu.configure(levels,history)
	menu.show_menu()
	check(menu.get_node_or_null("Map/OriginLabel") == null,"no extra town marker")
	check(menu._paper.texture.resource_path.ends_with("firebearer_unified_atlas.png"),"seven landmarks share one engraved atlas")
	check(menu._paper.get_node_or_null("SunkenCityIllustration")==null,"no separate palace illustration overlay")
	check(menu._paper.find_children("*","Control",true,false).size()==1,"route lines only; no mismatched procedural building overlays")
	for dimensions in [Vector2i(320,640),Vector2i(480,800),Vector2i(800,800),Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = dimensions
		await frames()
		var rects: Array[Rect2] = []
		var reference: Button = menu.get_level_button(&"level1")
		for i in 7:
			var button: Button = menu.get_level_button(StringName("level%d" % (i+1)))
			var font := button.get_theme_font("font")
			var font_size := button.get_theme_font_size("font_size")
			var text_size := font.get_multiline_string_size(button.text,HORIZONTAL_ALIGNMENT_CENTER,-1,font_size)
			var frame := button.get_theme_stylebox("normal")
			check(font == reference.get_theme_font("font") and font_size == reference.get_theme_font_size("font_size"),"all seven use identical font and size "+str(i+1))
			check(button.flat and frame is StyleBoxEmpty and button.get_theme_stylebox("disabled") is StyleBoxEmpty,"no additional caption panel in any state "+str(i+1))
			check(button.size.x <= menu._paper.size.x*.235+.1 and button.size.y <= menu._paper.size.y*.22+.1,"ink stays within reserved parchment area "+str(i+1))
			check(button.get_theme_color("font_focus_color") == button.get_theme_color("font_disabled_color"),"first focused entry and future entries use the same ink "+str(i+1))
			check(button.visible and button.text.replace("\n"," · ") == menu.LANDMARKS[i],"complete caption "+str(i+1)+" "+str(dimensions))
			check(not button.clip_text and button.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING,"no clipping or ellipsis "+str(i+1))
			check(button.size.x+.1 >= text_size.x+frame.get_minimum_size().x and button.size.y+.1 >= text_size.y+frame.get_minimum_size().y,"all lines fit padded label "+str(i+1)+" "+str(dimensions))
			var rect := button.get_global_rect()
			check(menu._paper.get_global_rect().encloses(rect),"caption stays on parchment "+str(i+1))
			for previous in rects: check(not previous.intersects(rect),"captions do not overlap "+str(dimensions))
			rects.append(rect)
		if "--capture" in OS.get_cmdline_user_args():
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_png("res://.godot/map-caption-fit-%d.png" % dimensions.x)
	menu.queue_free()
	await frames()
	root.get_node("MusicManager").stop_music()
	print("MAP_CAPTION_FIT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
