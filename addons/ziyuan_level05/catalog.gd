extends RefCounted
## Timings are seconds; cooldown begins after recovery, not during the attack.
const IDS: Array[String] = ["palace_maid", "headless_guard", "crown_shadow", "lightless_king"]
const ENEMIES := {
	"palace_maid": {"name": "宫灯侍女", "hp": 16, "speed": 3.3, "damage": 3, "gold": 28, "reaction": 0.14, "cooldown": 0.45,
		"moves": [
			{"id": "snuff", "name": "提灯夺火", "windup": 0.48, "active": 0.24, "recovery": 0.72},
			{"id": "wick", "name": "挑芯飞烛", "windup": 0.56, "active": 0.26, "recovery": 0.68}]},
	"headless_guard": {"name": "无头宫卫", "hp": 24, "speed": 3.7, "damage": 4, "gold": 36, "reaction": 0.10, "cooldown": 0.32,
		"moves": [
			{"id": "sabre", "name": "列阵双斩", "windup": 0.44, "active": 0.68, "recovery": 0.78},
			{"id": "thrust", "name": "奉令进刺", "windup": 0.52, "active": 0.38, "recovery": 0.82}]},
	"crown_shadow": {"name": "冠影", "hp": 30, "speed": 4.2, "damage": 4, "gold": 48, "reaction": 0.08, "cooldown": 0.36,
		"moves": [
			{"id": "pounce", "name": "伏冠扑影", "windup": 0.46, "active": 0.42, "recovery": 0.88},
			{"id": "shards", "name": "裂冠飞齿", "windup": 0.58, "active": 0.28, "recovery": 0.76}]},
	"lightless_king": {"name": "无光之王", "hp": 160, "speed": 1.15, "damage": 5, "gold": 200, "reaction": 0.18, "cooldown": 0.50,
		"moves": [
			{"id": "decree", "name": "王令·俯首", "windup": 0.66, "active": 0.32, "recovery": 0.88},
			{"id": "sceptre", "name": "朽王执杖", "windup": 0.54, "active": 0.42, "recovery": 0.92},
			{"id": "eclipse", "name": "日蚀冠·离体", "windup": 0.74, "active": 1.2, "recovery": 1.08},
			{"id": "tribute", "name": "万灯朝贡", "windup": 0.82, "active": 0.3, "recovery": 1.16}]},
}
const DIALOGUE := {
	"intro": "点灯的人。来得好。夜说，它饿了。",
	"phase_two": "我本要烧尽夜……不，该轮到他们把光还回来……",
	"defeat": "我怕它报复，就先下了手。别把这道命令，也说成是夜下的。",
	"iron": "陛下。撤退的命令，一百年后才到。现在它叫黎明。",
	"crown": "骨，还来。光，也留下。",
	"raven": "它受过伤，也还在伤人。不能只替哪一边说话。先断夜炉，把里面的人放出来。",
}

static func definition(id: String) -> Dictionary:
	return ENEMIES.get(id, {}).duplicate(true)

static func create(id: String, target: Node3D = null) -> CharacterBody3D:
	if not ENEMIES.has(id): return null
	var actor := load("res://addons/ziyuan_level05/enemy.gd").new() as CharacterBody3D
	actor.enemy_id = id
	if target != null: actor.bind_target(target)
	return actor
