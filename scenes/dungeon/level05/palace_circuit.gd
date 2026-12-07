extends RefCounted
## 配灯盘是有向管网。止回夹截断的是一段实体管路，光可经其余接头绕行。

enum NodeId { SOURCE, BANQUET, SERVANTS, WELL, RESCUE, SERVICE, CROWN }
const NAMES := ["火源", "宴廊", "侍廊", "分压井", "救援灯", "检修灯", "王冠"]
const VALVE_NAMES := ["侍廊进管", "救援灯支管", "宴廊回管", "侍廊回管", "汇冠管", "侍廊检修支管", "救援灯续管"]
const LINKS := [
	Vector3i(NodeId.SOURCE, NodeId.BANQUET, -1),
	Vector3i(NodeId.SOURCE, NodeId.SERVANTS, 0),
	Vector3i(NodeId.BANQUET, NodeId.RESCUE, 1),
	Vector3i(NodeId.BANQUET, NodeId.WELL, 2),
	Vector3i(NodeId.SERVANTS, NodeId.WELL, 3),
	Vector3i(NodeId.WELL, NodeId.CROWN, 4),
	Vector3i(NodeId.SERVANTS, NodeId.SERVICE, 5),
	Vector3i(NodeId.RESCUE, NodeId.SERVICE, 6),
	Vector3i(NodeId.SERVANTS, NodeId.CROWN, -1),
]
const CLAMP_LIMIT := 2
var clamps := 0
var solved := false
var store_lit := false

func clamp_count() -> int:
	var count := 0
	for index in VALVE_NAMES.size():
		if is_clamped(index): count += 1
	return count

func is_clamped(index: int) -> bool:
	return index >= 0 and (clamps & (1 << index)) != 0

func toggle(index: int) -> bool:
	if index < 0 or index >= VALVE_NAMES.size():
		return false
	if not is_clamped(index) and clamp_count() >= CLAMP_LIMIT:
		return false
	clamps ^= 1 << index
	return true

## 返回所有能从火源到达的节点。同一节点可由多条管路供光。
func flow(mask: int) -> int:
	var lit := 1 << NodeId.SOURCE
	var frontier := [NodeId.SOURCE]
	while not frontier.is_empty():
		var at: int = frontier.pop_back()
		for link: Vector3i in LINKS:
			if link.x != at or is_lit(lit, link.y) or (link.z >= 0 and (mask & (1 << link.z)) != 0):
				continue
			lit |= 1 << link.y
			frontier.append(link.y)
	return lit

func is_lit(lit: int, node: int) -> bool:
	return (lit & (1 << node)) != 0

func can_commit(lit: int) -> bool:
	return clamp_count() == CLAMP_LIMIT and is_lit(lit, NodeId.RESCUE) and is_lit(lit, NodeId.SERVICE) and not is_lit(lit, NodeId.CROWN)

func commit() -> bool:
	var lit := flow(clamps)
	if not can_commit(lit):
		return false
	solved = true
	store_lit = store_lit or is_lit(lit, NodeId.WELL)
	return true
