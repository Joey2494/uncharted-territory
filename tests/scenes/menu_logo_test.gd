extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.content_scale_size = Vector2i.ZERO
	var screen := preload("res://scenes/ui/start_screen.tscn").instantiate()
	root.add_child(screen)
	for dimensions in [Vector2i(1280,720), Vector2i(900,720), Vector2i(1920,1080)]:
		root.size = dimensions
		for i in 10: await process_frame
		var logo: TextureRect = screen.get_node("%TitleLogo")
		assert(logo.texture.get_width() == 2040)
		assert(absf(logo.size.y - logo.size.x * 158.0 / 680.0) < 1.1)
		assert(logo.get_global_rect().end.y < screen.get_node("%Eyebrow").global_position.y)
		assert(screen.get_node("%Card").get_global_rect().end.y < screen.get_node("%SecondaryPanel").global_position.y)
		if "--capture" in OS.get_cmdline_user_args():
			await create_timer(1.1).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/menu-logo-%d.png" % dimensions.x)
	print("Menu logo layouts passed")
	screen.queue_free()
	await process_frame
	quit()
