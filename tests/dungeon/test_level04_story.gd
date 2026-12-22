extends "res://tests/dungeon/test_level04_campaign.gd"
## Verifies the observatory's story through the formal campaign route.
const COPY = preload("res://scripts/integration/expedition_text.gd")

func play_campaign() -> void:
	var story: Node = host._story
	for i in 4:
		check(host._dungeon.layout.has_node("%s/Landmark%d" % ["ACHI"[i],i+1]),"第四关灯台实景编号 %d" % (i+1))
	var arrival: Dictionary = story.evidence.get("field_note_4", {})
	check("灯机" in arrival.get("body", "") and "值班表" in arrival.get("body", ""),
		"入境手记交代灯机与值班表")
	var letter: Node3D = host._dungeon.get_node("mirror_log")
	host._player.global_position = letter.global_position + Vector3(0, 0.05, 1.1)
	await frames(6)
	check(host._items.try_interact_nearest() and story.reader.is_open(), "查阅熄灯之夜的值班记录")
	if story.reader.is_open():
		story.reader.close()
		await frames(4)
	var evidence: Dictionary = story.evidence.get("mirror_log", {})
	check(evidence.get("read", false) and "三个人" in evidence.get("body", "") and "夜班丁" in evidence.body, "合影人数与值班表矛盾记入手记")
	var instruments = host._dungeon.puzzles
	check(instruments.interact(&"p_dial") and paused,"打开读片台")
	instruments.operate(&"stack")
	instruments.operate(&"layer",0)
	await key_press(KEY_TAB)
	check(story.reader.is_open() and paused and not instruments.bench.visible,"Tab 直接打开手记，保留机关")
	await key_press(KEY_ESCAPE)
	check(not story.reader.is_open() and instruments.bench.visible and paused and instruments.layered == [true,false,false],"合上手记后叠片夹和草稿仍在")
	instruments.operate(&"layer",0)
	instruments.operate(&"close")
	if not failures:
		await super.play_campaign()

func fold_needle(skip: bool) -> void:
	check("夜的骨" in COPY.LIGHT_DISCLOSURE and "七天" in COPY.LIGHT_DISCLOSURE,
		"黎的说明交代夜骨与七天期限")
	await go("J",-1.54,-1.16)
	check(host._items.try_interact_nearest() and not level.needle.is_folding and host._story.has_evidence("mirror_refusal"),"黎拦住解除镜阵的左杆")
	await go("J",0,-2)
	host._story.grant_token("bone_sample")
	check(host._items.try_interact_nearest() and paused and "你在矿里就摸到了" in host._story.evidence.star_coal.body, "持骨纹切片时黎认出旧物")
	await frames(6)
	await key_press(KEY_ESCAPE)
	check(not paused and not level.needle.is_folding and not level.won, "取消点灯仍可继续探索")
	await super.fold_needle(skip)
	var ending: Dictionary = host._story.evidence.get("lamp_lit", {})
	check("七天" in ending.get("body", "") and "沉城" in ending.get("body", ""), "点灯结果交代救援窗口")
