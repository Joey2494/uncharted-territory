extends RefCounted
## 每次有效刻印走一拍。传火失败不清除开宴，鸣铃也不改变已送达的副灯。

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
	"goals": [Vector2i(1, 3)],
	"scenes": ["开宴", "送火"], "limit": 0,
	"reset": Vector2(2.05, -26.9),
}

var plan: Dictionary
var history: Array[int] = []
var stage := 0
var opened := false
var cache_opened := false
var first_side := -1
var carrying := -1
var failed_transfer := false
var missed := false

func is_palace() -> bool: return plan.room == &"M"

func lit_side() -> String:
	return "东" if first_side == 4 else ("西" if first_side == 2 else "")

func next_shadow() -> int:
	return history[-2] if history.size() >= 2 else -1

func _init(data: Dictionary) -> void:
	plan = data

func reset_attempt() -> void:
	history.clear()
	carrying = -1
	failed_transfer = false
	missed = false
	stage = 0

func shadow() -> int:
	return history[-3] if history.size() >= 3 else -1

func available() -> Array:
	return [0] if history.is_empty() else plan.links[history.back()]

func attempt_complete() -> bool:
	return stage == plan.scenes.size()

func remaining() -> int:
	return -1 if is_palace() else plan.limit - history.size()

func imprint(mark: int) -> Result:
	if attempt_complete() or remaining() == 0: return Result.FULL
	if mark not in available():
		return Result.START_AT_DOOR if history.is_empty() else Result.NO_LINK
	history.append(mark)
	failed_transfer = false
	if stage == 0:
		if Vector2i(shadow(),mark) == plan.goals[0]:
			stage = 1
			if not is_palace(): opened = true
	elif mark in [2,4]:
		if carrying < 0:
			carrying = mark
		elif carrying != mark:
			if shadow() == 3:
				if not opened: first_side = mark
				cache_opened = cache_opened or not missed
				opened = true
				stage = 2
			else:
				missed = true
				failed_transfer = true
			carrying = -1
	return Result.ACCEPTED

func goal_text() -> String:
	if attempt_complete(): return "火已送到%s侧祭案" % lit_side() if is_palace() else "传烛完成"
	if stage == 1: return "把火送往对岸，送达时王座不能空"
	return "开宴 · 影在宴案，人到王阶" if is_palace() else "影在火种，人到门灯"

func status_text() -> String:
	if remaining() == 0 and not attempt_complete(): return "铃响用完了。回入口鸣铃重排。"
	if failed_transfer: return "王阶空了，火被收回。开宴仍有效，回王阶再试。"
	var shade := "未显" if shadow() < 0 else String(plan.names[shadow()])
	var next := "未显" if next_shadow() < 0 else String(plan.names[next_shadow()])
	var prefix := "手持%s的火 · " % plan.names[carrying] if carrying >= 0 else ""
	return "%s%s。影在%s，下一拍在%s。" % [prefix,goal_text(),shade,next]

func station_id(mark: int) -> StringName:
	return StringName("%s_mark_%d" % [plan.room, mark])

func reset_id() -> StringName:
	return StringName("%s_reset" % plan.room)
