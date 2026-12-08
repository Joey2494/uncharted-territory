extends RefCounted
## 俯视样槽的两个分量分别是矿脉、渗水沟所在的轨道（上、中、下）。
## 固定截面和岩芯可见端口既生成画面，也裁定接缝，保证画面与答案一致。
const ENDS := [Vector2i(0,1), Vector2i(2,0)]
const CUTS := [
	[Vector2i(1,0), Vector2i(2,1)],
	[Vector2i(1,2), Vector2i(2,0)],
	[Vector2i(2,1), Vector2i(2,1)]
]
const SHELL_CORE := 0

var order: Array[int] = [0,1,2]
var flips: Array[bool] = [false,false,false]
var tested := false
var attempted := false
var aligned := false
var drawer := -1
var message := ""

func flip_core(slot: int) -> bool:
	if slot < 0 or slot >= order.size(): return false
	flips[slot] = not flips[slot]
	_changed()
	return true

func swap_cores(a: int, b: int) -> bool:
	if mini(a,b) < 0 or maxi(a,b) >= order.size() or absi(a-b) != 1: return false
	var core := order[a]
	var turned := flips[a]
	order[a] = order[b]
	flips[a] = flips[b]
	order[b] = core
	flips[b] = turned
	_changed()
	return true

func _changed() -> void:
	tested = false
	aligned = false
	drawer = -1
	message = ""

func edges() -> Array:
	var spans := []
	for i in order.size():
		var cut: Array = CUTS[order[i]]
		if flips[i]:
			# 整块在台面转半圈，左右互换，上下两条外轨也对调。
			spans.append([Vector2i(2,2) - cut[1], Vector2i(2,2) - cut[0]])
		else:
			spans.append(cut.duplicate())
	return spans

func _joints(spans: Array) -> Array[Vector2i]:
	var continuity: Array[Vector2i] = []
	var previous: Vector2i = ENDS[0]
	for span: Array in spans:
		var start: Vector2i = span[0]
		continuity.append(Vector2i(int(previous.x == start.x),int(previous.y == start.y)))
		previous = span[1]
	var end: Vector2i = ENDS[1]
	continuity.append(Vector2i(int(previous.x == end.x),int(previous.y == end.y)))
	return continuity

func test_fit() -> bool:
	attempted = true
	tested = true
	aligned = true
	for joint in _joints(edges()):
		if joint != Vector2i.ONE: aligned = false
	message = "两道痕迹都贯通了。贝屑落在哪一段孔深？对照抽屉上的深度取样。" if aligned else "接缝上留下了断痕。看看断的是矿脉、渗水沟，还是两者。"
	return aligned

func choose_drawer(index: int) -> bool:
	if not tested or not aligned or index < 0 or index >= order.size(): return false
	drawer = index
	if order[index] != SHELL_CORE:
		message = "这层留样没有贝屑。沿着井口到井底的方向，重新对照台上的贝壳。"
		return false
	return true

func snapshot() -> Dictionary:
	var spans := edges()
	var flow: Array[Vector2i] = []
	if tested: flow = _joints(spans)
	var bad: Array[int] = []
	for i in flow.size():
		if flow[i] != Vector2i.ONE: bad.append(i)
	return {"order":order.duplicate(),"flips":flips.duplicate(),"edges":spans,"ends":ENDS.duplicate(),
		"flow":flow,"bad_joints":bad,"tested":tested,"aligned":aligned,"attempted":attempted,"drawer":drawer,"message":message}
