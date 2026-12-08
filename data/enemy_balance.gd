extends RefCounted
## Fixed encounter tiers, independent of Profile: upgrades must retain their value.
## Later levels own their stats in the corresponding addon catalogs.
const ENEMIES := {
	"ruin_guard": {"hp":6, "damage":2, "speed":2.9, "gold":14, "cooldown":0.95},
	"gatekeeper": {"hp":40, "damage":3, "speed":2.3, "gold":55, "cooldown":1.85},
	"silk_spider": {"hp":8, "damage":2, "speed":3.8, "gold":12, "reaction":0.3, "cooldown":1.5},
	"brood_spider": {"hp":12, "damage":1, "speed":2.6, "gold":18, "reaction":0.5, "cooldown":4.2},
	"broodling": {"hp":0, "damage":1, "speed":2.6, "gold":0},
	"scorpion": {"hp":64, "damage":3, "heavy_damage":4, "speed":3.6, "gold":90},
}

static func definition(id: String) -> Dictionary:
	return ENEMIES.get(id, {}).duplicate(true)
