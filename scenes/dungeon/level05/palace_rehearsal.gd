extends RefCounted
## 每次按印走一拍。残影复现两拍前的印位，跨幕时仍沿用这同一段历史。

enum Result { ACCEPTED, START_AT_DOOR, NO_LINK, FULL }

const LESSON := {
	"room": &"D", "names": ["火种", "传烛", "门灯"],
	"points": [Vector2(0, -15.4), Vector2(-4.2, -19.1), Vector2(0, -22.4)],
	"links": [[1], [0, 2], [1]], "goals": [Vector2i(0, 2)],
	"scenes": ["传烛"], "limit": 3, "bonus": 0,
	"reset": Vector2(3.7, -19.75), "corners": {},
}
const PALACE := {
	"room": &"M", "names": ["门鼓", "宴案", "仪剑", "王阶", "侍灯", "帷门"],
	"points": [Vector2(0, -29.4), Vector2(-7.65, -31.05), Vector2(-7.65, -39.0),
		Vector2(0, -41.55), Vector2(7.65, -39.0), Vector2(7.65, -31.05)],
	"links": [[1, 5], [0, 2], [1, 3, 4], [2, 4], [2, 3, 5], [0, 4]],
	"corners": {
		Vector2i(0, 1): [Vector2(0, -30.45), Vector2(-7.65, -30.45)],
		Vector2i(0, 5): [Vector2(0, -30.45), Vector2(7.65, -30.45)],
		Vector2i(2, 3): [Vector2(0, -39.0)],
		Vector2i(2, 4): [Vector2(-7.65, -35.5), Vector2(7.65, -35.5)],
		Vector2i(3, 4): [Vector2(0, -39.0)],
	},
	"goals": [Vector2i(1, 3), Vector2i(4, 2), Vector2i(3, 5)],
	"scenes": ["开宴", "夺灯", "撤席"], "limit": 12, "bonus": 2,
	"reset": Vector2(2.05, -26.9),
}

var plan: Dictionary
var history: Array[int] = []
var stage := 0
var opened := false
var cache_opened := false

func _init(data: Dictionary) -> void:
	plan = data

func reset_attempt() -> void:
	history.clear()
	stage = 0

func shadow() -> int:
	return history[-3] if history.size() >= 3 else -1

func available() -> Array:
	return [0] if history.is_empty() else plan.links[history.back()]

func attempt_complete() -> bool:
	return stage == plan.goals.size()

func remaining() -> int:
	return plan.limit - history.size()

func imprint(mark: int) -> Result:
	if attempt_complete() or remaining() == 0: return Result.FULL
	if mark not in available():
		return Result.START_AT_DOOR if history.is_empty() else Result.NO_LINK
	history.append(mark)
	if Vector2i(shadow(), mark) == plan.goals[stage]:
		stage += 1
		if attempt_complete():
			opened = true
			cache_opened = cache_opened or (plan.bonus > 0 and remaining() >= plan.bonus)
	return Result.ACCEPTED

func goal_text() -> String:
	if attempt_complete(): return "仪式已完成"
	var goal: Vector2i = plan.goals[stage]
	return "%s · 影在%s，人到%s" % [plan.scenes[stage], plan.names[goal.x], plan.names[goal.y]]

func status_text() -> String:
	if remaining() == 0 and not attempt_complete(): return "铃响用完了。回入口鸣铃重排。"
	var shade := "未显" if shadow() < 0 else String(plan.names[shadow()])
	return "%s · 余%d拍 · 残影在%s" % [goal_text(), remaining(), shade]

func station_id(mark: int) -> StringName:
	return StringName("%s_mark_%d" % [plan.room, mark])

func reset_id() -> StringName:
	return StringName("%s_reset" % plan.room)
