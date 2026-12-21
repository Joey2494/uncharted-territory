extends "res://tests/dungeon/test_level04_campaign.gd"
## Verifies the observatory's story through the formal campaign route.
const COPY = preload("res://scripts/integration/expedition_text.gd")

func play_campaign() -> void:
	var story: Node = host._story
	var arrival: Dictionary = story.evidence.get("field_note_4", {})
	check("泊星针" in arrival.get("body", "") and "主灯芯" in arrival.get("body", ""),
		"入境手记交代泊星针与主灯芯")
	var letter: Node3D = host._dungeon.get_node("mirror_log")
	host._player.global_position = letter.global_position + Vector3(0, 0.05, 1.1)
	await frames(6)
	check(host._items.try_interact_nearest() and story.reader.is_open(), "在救难图旁读到绫砂的信")
	if story.reader.is_open():
		story.reader.close()
		await frames(4)
	var evidence: Dictionary = story.evidence.get("mirror_log", {})
	check(evidence.get("read", false) and "三条船" in evidence.get("body", ""), "读过的救难图来信记入手记")
	if not failures:
		await super.play_campaign()

func fold_needle(skip: bool) -> void:
	check("夜的骨" in COPY.LIGHT_DISCLOSURE and "七天" in COPY.LIGHT_DISCLOSURE,
		"黎的说明交代夜骨与七天期限")
	await super.fold_needle(skip)
	var ending: Dictionary = host._story.evidence.get("lamp_lit", {})
	check("七天" in ending.get("body", "") and "沉城" in ending.get("body", ""), "点灯结果交代救援窗口")
