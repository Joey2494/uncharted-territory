extends RefCounted
## 用玩家面板相同的操作排回三段岩芯；调用前须真实入室并展开初始样槽。
static func align(puzzle: Node) -> bool:
	return puzzle.swap_cores(1,2) and puzzle.swap_cores(0,1) \
		and puzzle.flip_core(0) and puzzle.flip_core(1) and puzzle.test_fit()

static func unlock(puzzle: Node) -> bool:
	return align(puzzle) and puzzle.choose_drawer(1)
