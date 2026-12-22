extends RefCounted
## 把《拾火者》第五章放到真实的下潜入口、历史物件和王冠上。

func setup(story: Node) -> void:
	var world: Node3D = story.world
	world.story = story
	story.add_record("palace_memorial", world, Vector3(2.35, 0, 23.7), "metal")
	story.add_record("palace_toast", world, Vector3(-19.3, 0, 1.0), "wood")
	story.add_record("palace_order", world, Vector3(-23.6, 0, -11.3), "stone")
	story.add_record("palace_servant", world, Vector3(27.9, 0, -0.12), "paper")
	story.add_record("palace_echo_lesson", world, Vector3(2.8, 0, -15.5), "metal")
	story.add_record("palace_rehearsal", world, Vector3(-2.05, 0, -26.9), "paper")
	story.add_record("palace_casket",world, Vector3(5.04,0,-77.48),"metal")
	var diary: Node3D = story.add_record("palace_king", world, Vector3(6.6, 0, -77.2), "paper")
	diary.set_available(false)
	story.add_page("palace_verdict", "metal")
	if story.host._player.character_id == "iron": story.update_record("palace_verdict", "iron")
	world.inspect_verdict = story.inspect.bind("palace_verdict")
	world.ritual.completed.connect(func() -> void: diary.set_available(true))
	world.dialogue.connect(func(speaker: String, line: String) -> void:
		story.host._hud.show_item_message(line, 80, speaker))

func begin(story: Node) -> void:
	story.inspect.call_deferred("field_note_5")

func record_closed(story: Node, id: String) -> void:
	if id == "palace_servant":
		story.world.ritual.score = true
		story.world.progression_feedback.emit("收录寝殿灯谱 · 经东廊北端返回传灯前室")
	if id == "palace_verdict": story.world.confirm_revelation()
