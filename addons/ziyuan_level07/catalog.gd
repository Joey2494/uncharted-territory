extends RefCounted

const IDS: Array[String] = ["faceless_shade", "light_devourer", "shadow_elder", "hui"]
const ENEMIES := {
	"faceless_shade": {
		"name": "无面影", "hp": 19, "damage": 5, "speed": 4.15, "gold": 36,
		"radius": 0.39, "height": 2.12, "reaction": 0.28, "cooldown": 0.39,
		"moves": {
			"bite": {"name": "裂颈噬咬", "windup": 0.46, "active": 0.24, "recovery": 0.69},
			"rend": {"name": "错步撕咬", "windup": 0.58, "active": 0.38, "recovery": 0.86}
		}},
	"light_devourer": {
		"name": "噬光者", "hp": 24, "damage": 5, "speed": 4.45, "gold": 46,
		"radius": 0.54, "height": 1.92, "reaction": 0.46, "cooldown": 0.85,
		"moves": {
			"eclipse": {"name": "抱灯蚀光", "windup": 1.35, "active": 0.36, "recovery": 1.15},
			"dive": {"name": "逐火俯冲", "windup": 0.63, "active": 0.55, "recovery": 0.92}
		}},
	"shadow_elder": {
		"name": "影主", "hp": 44, "damage": 6, "speed": 2.85, "gold": 68,
		"radius": 0.56, "height": 2.85, "reaction": 0.4, "cooldown": 0.53,
		"moves": {
			"steal": {"name": "借影还身", "windup": 0.86, "active": 1.45, "recovery": 1.08},
			"fold": {"name": "双袖合夜", "windup": 0.78, "active": 0.48, "recovery": 0.94}
		}},
	"hui": {
		"name": "晦", "hp": 152, "damage": 7, "speed": 0.0, "gold": 300,
		"radius": 1.18, "height": 3.75, "reaction": 1.25, "cooldown": 0.58,
		"moves": {
			"constellation": {"name": "星河垂落", "windup": 0.94, "active": 0.64, "recovery": 1.14},
			"crescent": {"name": "弦月横渡", "windup": 0.79, "active": 0.78, "recovery": 1.26},
			"undertow": {"name": "千影归潮", "windup": 1.05, "active": 1.45, "recovery": 1.32}
		}},
}

const DIALOGUE := {
	"speaker": "晦",
	"intro": "上面的灯又亮了。你们说停下，手里却还带着火。",
	"phase_two": "我不想再疼了。把光留下！",
	"truce": [
		["晦", "你还等什么？绑住我，再去取骨。你们从前就是这么做的。"],
		["拾火者", "炉停了，不会再有下一车星煤。我们来，是把人带回去。"],
		["小满", "你受过的伤，不能靠把他们也困在这里还清。把人放出来，我们也把锁着火的镜阵打开。"],
		["晦", "不再取骨？"],
		["拾火者", "不再取骨。你也不再吞人。白天让火照着，晚上让它歇着。"],
		["晦", "……好。这一次，夜不是牢，火也不是刀。"]
	],
}

static func definition(id: String) -> Dictionary:
	return ENEMIES.get(id, {}).duplicate(true)

static func create(id: String, target: Node3D = null) -> CharacterBody3D:
	if not ENEMIES.has(id): return null
	var actor: CharacterBody3D = load("res://addons/ziyuan_level07/enemy.gd").new()
	actor.enemy_id = id
	if target != null: actor.bind_target(target)
	return actor
