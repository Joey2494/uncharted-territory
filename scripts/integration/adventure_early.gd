extends RefCounted
## 城堡与深矿的物证挂点沿用现有安全位置，剧情跟随真实的机关和出口事件。

func setup(story: Node) -> void:
	var world: Node3D = story.world
	if story.host.level_id == 1:
		story.add_record("castle_board", world, Vector3(1.7, 0, 2.45), "wood")
		var roster: Node3D = story.add_record("courtyard", world, Vector3(8.0, 0, -21.15), "paper")
		roster.set_available(false)
		var shrine: Node3D = story.add_record("castle_cliff", world.get_node("Regions/HiddenRewardRoom"), Vector3(2.75, 0, 0.8), "stone")
		shrine.set_available(false)
		world.get_node("RunePuzzle").solved.connect(shrine.set_available.bind(true))
		var orders: Node3D = story.add_record("castle_exit", world, Vector3(31.65, 0, -38.5), "metal")
		orders.set_available(false)
		world.room_completed.connect(func(id: StringName) -> void:
			if id == &"l1_crossroads":
				roster.set_available(true)
				story.discover("courtyard"))
		world.exit_unlocked.connect(func() -> void:
			orders.set_available(true)
			story.discover("castle_exit"))
		return

	story.add_record("cave_sign", world, Vector3(-7.4, 0, -30.65), "metal")
	var track: Node3D = story.add_record("relay", world, Vector3(30.2, 0, -32.0), "metal")
	track.set_available(false)
	var archive := world.get_node("Regions/Vault")
	var sample: Node3D = story.add_record("cave_sample", archive, Vector3(2.85, 0, 0.65), "stone")
	var letter: Node3D = story.add_record("cave_rescue_letter", archive, Vector3(-2.85, 0, 0.65), "paper")
	sample.set_available(false)
	letter.set_available(false)
	world.get_node("Gates/Vault").opened.connect(func(_id: StringName) -> void:
		sample.set_available(true)
		letter.set_available(true))
	var trace: Node3D = story.add_record("cave_nest", world, Vector3(16.0, 0, -55.0), "stone")
	var manifest: Node3D = story.add_record("cave_gauge", world, Vector3(15.8, 0, -83.55), "metal")
	trace.set_available(false)
	manifest.set_available(false)
	world.relay_powered.connect(func() -> void:
		story.update_record("cave_sign", "powered")
		track.set_available(true)
		story.discover("relay"))
	world.exit_unlocked.connect(func() -> void:
		trace.set_available(true)
		manifest.set_available(true)
		story.discover("cave_gauge"))
