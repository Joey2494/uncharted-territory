extends RefCounted
## 潮井与观测站的文献。读物留在可回访处，获取主线信息也可直接走正式出口。

func setup(story: Node) -> void:
	var world: Node3D = story.world
	if story.host.level_id == 3:
		story.add_record("tide_ruler", world, Vector3(-2.3, 0, -1.1), "stone")
		story.add_page("shore_shift", "metal")
		story.add_record("half_list", world, Vector3(-22.9, 0, -25), "paper")
		story.add_record("salt_tree", world, Vector3(48, 0, -25.4), "paper")
		story.add_page("workshop_alarm", "metal")
		world.pressure_released.connect(func() -> void:
			story.update_record("tide_ruler", "released")
			story.discover("shore_shift"))
		return

	var layout = world.layout
	story.add_record("wing_sign", world, layout.room_center("C") + Vector3(0.9, 0, -2.7), "wood")
	story.add_record("mirror_log", world, layout.room_center("A") + Vector3(2.4, 0, -1.9), "paper")
	story.add_record("habitat", world, layout.room_center("I") + Vector3(-4.8, 0, 6.0), "stone")
	story.add_page("coast_projection", "glass")
	story.add_page("fourth_portrait", "paper")
	story.add_page("lamp_lit", "metal")
	world.puzzles.progress_changed.connect(func() -> void:
		if world.puzzles.calibrated:
			story.discover("coast_projection")
		if world.puzzles.film_claimed:
			story.discover("fourth_portrait"))
	world.needle_folded.connect(func() -> void: story.discover("lamp_lit"))
