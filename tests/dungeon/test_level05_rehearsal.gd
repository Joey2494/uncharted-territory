extends SceneTree
## 穷举礼厅有效步序，验证真实步数、奖励和可恢复性。

const PATH := "res://scenes/dungeon/level05/palace_rehearsal.gd"
var checks := 0
var failures := 0
var completions := {}

func _initialize() -> void:
	var script := load(PATH) as Script if ResourceLoader.exists(PATH) else null
	check(script != null, "有按步记录本人和残影的机关")
	if script != null:
		run(script)
	print("LEVEL05_REHEARSAL %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func run(rules: Script) -> void:
	var lesson: RefCounted = rules.new(rules.LESSON)
	check(lesson.imprint(1) != rules.Result.ACCEPTED and lesson.history.is_empty(), "起步位置固定")
	for mark in [0, 1]:
		check(lesson.imprint(mark) == rules.Result.ACCEPTED and lesson.shadow() == -1, "前两拍尚无残影")
	check(lesson.imprint(0) == rules.Result.ACCEPTED and not lesson.opened, "同印的真人和影子只能完成相应站位")
	check(lesson.imprint(1) == rules.Result.FULL, "耗完响数不会继续改变状态")
	lesson.reset_attempt()
	for mark in [0, 1, 2]: lesson.imprint(mark)
	check(lesson.opened and lesson.shadow() == 0, "教学按印三次，两拍前的影子出现")

	var trial: RefCounted = rules.new(rules.PALACE)
	trial.imprint(0)
	check(trial.imprint(3) == rules.Result.NO_LINK and trial.history.size() == 1, "跳过相邻铜路不占一拍")
	for mark in [1, 2, 3]: trial.imprint(mark)
	check(trial.stage == 1 and trial.shadow() == 1, "真人与残影须按角色完成第一幕")
	enumerate(rules, [0])
	check(completions == {6: 2}, "六拍两解，无更短解")
	for mark in [2,3,4]: trial.imprint(mark)
	check(trial.failed_transfer and trial.stage == 1 and not trial.opened, "王阶空时火被收回，保留开宴")
	for i in 12:
		trial.imprint(5)
		trial.imprint(4)
	for mark in [3,4,2]: trial.imprint(mark)
	check(trial.opened and trial.first_side == 2 and not trial.cache_opened, "无十二拍上限，重试只开北门")
	trial.reset_attempt()
	check(trial.opened and trial.stage == 0 and trial.history.is_empty(), "重排不会封回已开启的门")
	for mark in [0,1,2,3,2,4]: trial.imprint(mark)
	check(trial.cache_opened and trial.first_side==2, "重排可补领储烬资格，不能切换已点灯侧")
	trial.reset_attempt()
	check(trial.cache_opened, "此前取得的奖励权限持续有效")

func enumerate(rules: Script, marks: Array) -> void:
	var replay: RefCounted = rules.new(rules.PALACE)
	for mark: int in marks: replay.imprint(mark)
	if replay.opened:
		completions[marks.size()] = completions.get(marks.size(), 0) + 1
	elif marks.size() < 6:
		for mark: int in rules.PALACE.links[marks.back()]:
			enumerate(rules, marks + [mark])

func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", reason)
