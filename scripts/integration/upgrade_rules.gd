extends RefCounted
## Pure upgrade configuration; never changes the base catalogs.
const CHARACTERS := ["knight", "lan", "iron", "astra"]
const WEAPONS := ["traveler", "guard", "pistol", "practice", "rune", "coil", "frost", "fire"]
const COSTS := {"hp":[30,45,70,105,150], "energy":[25,40,60,90,130], "shield":[60,110,180], "attack":[50,85,130]}
const GAINS := {"hp":1, "energy":5, "shield":1, "attack":1}
const LABELS := {"hp":"生命", "energy":"魔法", "shield":"防御（护盾）", "attack":"攻击"}
const EFFECTS := {
	"traveler":["攻击间隔 0.5 → 0.45 秒", "伤害 1 → 2", "射程 2.2 → 2.5 米，击退增强"],
	"guard":["攻击间隔 0.5 → 0.45 秒", "伤害 1 → 2", "射程 2.2 → 2.5 米，击退增强"],
	"pistol":["弹匣 8 → 10 发", "伤害 1 → 2", "换弹 1.2 → 1 秒，射程 12 → 13 米"],
	"practice":["弹速 12 → 15 米/秒", "伤害 1 → 2", "攻击间隔 0.5 → 0.45 秒，射程 11 → 12 米"],
	"rune":["能耗 10 → 9", "伤害 2 → 3", "攻击间隔 0.8 → 0.72 秒"],
	"coil":["弹匣 6 → 8 发", "伤害 2 → 3", "能耗 10 → 9，换弹 1.5 → 1.3 秒"],
	"frost":["减速 30% → 40%", "伤害 2 → 3", "减速时长 2 → 2.5 秒"],
	"fire":["余烬伤害 1 → 2", "伤害 2 → 3", "能耗减少 1"]
}

static func weapon_cost(id: String, level: int) -> int:
	return ([40,80,140] if id in WEAPONS.slice(0,4) else [60,120,200])[level] if level < 3 else 0

static func weapon_stats(id: String, base: Dictionary, level: int) -> Dictionary:
	var d := base.duplicate(true)
	d["level"] = clampi(level,0,3)
	d["slow_factor"] = 0.7
	d["slow_duration"] = 2.0
	d["ember_damage"] = 1
	d["knockback"] = 0.12
	if level <= 0: return d
	match id:
		"traveler", "guard": d.interval = 0.45
		"pistol": d.magazine = 10
		"practice": d.speed = 15.0
		"rune": d.cost = 9
		"coil": d.magazine = 8
		"frost": d.slow_factor = 0.6
		"fire": d.ember_damage = 2
	if level >= 2: d.damage = 2 if id in WEAPONS.slice(0,4) else 3
	if level >= 3:
		match id:
			"traveler", "guard":
				d.range = 2.5
				d.knockback = 0.24
			"pistol":
				d.reload = 1.0
				d.range = 13.0
			"practice":
				d.interval = 0.45
				d.range = 12.0
			"rune": d.interval = 0.72
			"coil":
				d.cost = 9
				d.reload = 1.3
			"frost": d.slow_duration = 2.5
			"fire": d.cost -= 1
	if id == "frost": d.effect = "普通敌人减速%d%% / %s秒" % [roundi((1.0-d.slow_factor)*100),str(d.slow_duration)]
	if id == "fire": d.effect = "余烬：1秒后%d伤害，不叠加" % d.ember_damage
	return d
