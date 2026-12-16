extends RefCounted

const IDS: Array[String] = ["night_smith", "slag_beast", "charred_knight", "night_furnace"]
const ENEMIES := {
	"night_smith": {
		"name": "铸夜工", "hp": 16, "damage": 5, "speed": 2.7, "gold": 30,
		"radius": 0.4, "height": 2.0, "reaction": 0.22, "cooldown": 0.46,
		"moves": {
			"lunge": {"name": "扑料", "windup": 0.46, "active": 0.35, "recovery": 0.88},
			"scoop": {"name": "翻斗", "windup": 0.55, "active": 0.32, "recovery": 0.78}
		}},
	"slag_beast": {
		"name": "炉渣兽", "hp": 22, "damage": 5, "trail_damage": 2, "speed": 3.4, "gold": 38,
		"radius": 0.65, "height": 1.4, "reaction": 0.32, "cooldown": 0.6,
		"moves": {
			"roll": {"name": "熔渣翻滚", "windup": 0.72, "active": 0.74, "recovery": 1.0}
		}},
	"charred_knight": {
		"name": "焦铁骑士", "hp": 38, "damage": 6, "speed": 3.15, "gold": 56,
		"radius": 0.55, "height": 2.5, "reaction": 0.26, "cooldown": 0.48,
		"moves": {
			"ram": {"name": "炉肩冲撞", "windup": 0.7, "active": 0.44, "recovery": 1.14},
			"press": {"name": "锻压双击", "windup": 0.64, "active": 1.02, "recovery": 1.22}
		}},
	"night_furnace": {
		"name": "吞光夜炉", "hp": 128, "damage": 7, "speed": 0.0, "gold": 240,
		"radius": 1.24, "height": 3.8, "reaction": 0.8, "cooldown": 0.55,
		"moves": {
			"breath": {"name": "吐黑火", "windup": 0.84, "active": 0.4, "recovery": 1.02},
			"reflux": {"name": "吞火回流", "windup": 0.96, "active": 1.6, "recovery": 1.25},
			"gaze": {"name": "独眼扫炉", "windup": 0.9, "active": 1.1, "recovery": 1.14}
		}},
}
const DIALOGUE := {
	"speaker": "炉内千人之声",
	"intro": "灯……加料……灯……",
	"phase_two": "你带着火。火，也可以吃。",
	"keeper": "终于有人把炉停了！小满还在第三座灯台。我们守着他们的名字，没有白等。",
	"raven": "路通了。带着火下去，但别再拿它当刀。",
}

static func definition(id: String) -> Dictionary:
	return ENEMIES.get(id, {}).duplicate(true)

static func create(id: String, target: Node3D = null) -> CharacterBody3D:
	if not ENEMIES.has(id): return null
	var actor: CharacterBody3D = load("res://addons/ziyuan_level06/enemy.gd").new()
	actor.enemy_id = id
	if target != null: actor.bind_target(target)
	return actor
