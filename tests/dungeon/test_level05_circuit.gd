extends SceneTree
## 验证光从真实连通图传播，所有夹法中只有两种能完成主线。
const CIRCUIT := "res://scenes/dungeon/level05/palace_circuit.gd"
var failures := 0
var checks := 0

func _initialize() -> void:
	if not ResourceLoader.exists(CIRCUIT):
		push_error("第五关缺少灯路机关")
		quit(1)
		return
	var script := load(CIRCUIT)
	var board = script.new()
	var answers: Array[int] = []
	for mask in range(1 << board.VALVE_NAMES.size()):
		board.clamps = mask
		if board.can_commit(board.flow(mask)):
			answers.append(mask)
	check(answers == [5, 17], "所有组合中仅两种满足双灯、断冠和两夹条件")
	board.clamps = 0
	board.toggle(0)
	board.toggle(1)
	check(not board.toggle(3), "不能使用第三个止回夹")
	check(not board.commit() and not board.solved, "检修灯被错误切断时不通关")
	board.toggle(1)
	board.toggle(2)
	check(board.commit() and board.solved and not board.store_lit, "先截断侍廊，再封宴廊支管，主路开启")
	board.toggle(2)
	board.toggle(4)
	check(board.commit() and board.store_lit, "封汇流管保留分压井，额外开启储烬间")
	board.toggle(0)
	board.toggle(3)
	check(not board.commit() and board.solved and board.store_lit, "错误重试不撤掉已经锁存的定线")
	print("LEVEL05_CIRCUIT %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", what)
