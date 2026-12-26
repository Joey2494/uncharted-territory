extends RefCounted
## Pure upgrade configuration; never changes the base catalogs.
const CHARACTERS := ["knight", "lan", "iron", "astra"]
const WEAPONS := ["traveler", "guard", "pistol", "practice", "rune", "coil", "frost", "fire"]
const COSTS := {"hp":[30,45,70,105,150], "energy":[25,40,60,90,130], "shield":[60,110,180], "attack":[50,85,130]}
const GAINS := {"hp":1, "energy":5, "shield":1, "attack":1}
const LABELS := {"hp":"生命", "energy":"魔法", "shield":"防御（护盾）", "attack":"攻击"}
const EFFECTS := {
	"traveler":["攻击间隔 0.5 → 0.45 秒", "伤害加成 10%（合计上限 30%）", "射程 2.2 → 2.5 米，击退增强"],
	"guard":["攻击间隔 0.5 → 0.45 秒", "伤害加成 10%（合计上限 30%）", "射程 2.2 → 2.5 米，击退增强"],
	"pistol":["弹匣 8 → 10 发", "伤害加成 10%（合计上限 30%）", "射程 8 → 9 米"],
	"practice":["弹速 12 → 15 米/秒", "伤害加成 10%（合计上限 30%）", "攻击间隔 0.5 → 0.45 秒，射程 6 → 7 米"],
	"rune":["能耗 5 → 4", "伤害加成 10%（合计上限 30%）", "攻击间隔 0.8 → 0.72 秒"],
	"coil":["弹匣 6 → 8 发", "伤害加成 10%（合计上限 30%）", "射程 9 → 10 米"],
	"frost":["减速 30% → 40%", "伤害加成 10%（合计上限 30%）", "减速时长 2 → 2.5 秒"],
	"fire":["余烬提前 0.25 秒生效", "伤害加成 10%（合计上限 30%）", "能耗减少 1"]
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
		"rune": d.cost = 4
		"coil": d.magazine = 8
		"frost": d.slow_factor = 0.6
		"fire": d["ember_delay"] = 0.75
	d["damage_percent"] = 10 if level >= 2 else 0
	if level >= 3:
		match id:
			"traveler", "guard":
				d.range = 2.5
				d.knockback = 0.24
			"pistol":
				d.reload = 1.2
				d.range = 9.0
			"practice":
				d.interval = 0.45
				d.range = 7.0
			"rune": d.interval = 0.72
			"coil":
				d.range = 10.0
			"frost": d.slow_duration = 2.5
			"fire": d.cost -= 1
	if id == "frost": d.effect = "普通敌人减速%d%% / %s秒" % [roundi((1.0-d.slow_factor)*100),str(d.slow_duration)]
	if id == "fire": d.effect = "余烬：%s秒后%d伤害，不叠加" % [str(d.get("ember_delay",1.0)).trim_suffix(".0"),d.ember_damage]
	return d
