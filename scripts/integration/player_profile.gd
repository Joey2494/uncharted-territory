extends RefCounted
class WalletEvents:
	extends RefCounted
	signal changed(balance: int)
static var events := WalletEvents.new()
## Shared persistent wallet, character ownership and confirmed selection.
static var override_path := ""
static var _loaded_path := ""
static var coins: int = 0
static var inventory: Dictionary = {}
static var unlocked: Array[String] = ["knight"]
static var discovered_enemies: Array[String] = []
static var bestiary_unsaved := false
static var _selected_character: String = "knight"
static var settled_runs: Array = []
static var tutorial_lessons: Array[String] = []
static var tutorial_skipped := false
static var message := ""
const PRICES := {"lan": 100, "iron": 150, "astra": 180}
const MAX_COINS := 100000000
const UpgradeRules = preload("res://scripts/integration/upgrade_rules.gd")
static var character_upgrades: Dictionary = {}
static var weapon_upgrades: Dictionary = {}
static var upgrade_menu_open := false
static var _upgrade_busy := false
const Catalog = preload("res://data/item_catalog.gd")
const EnemyCodex = preload("res://data/enemy_codex.gd")
const BAG_IDS := [Catalog.HEALTH_POTION,Catalog.ATTACK_RUNE,Catalog.GUARD_RUNE,Catalog.ENERGY_POTION,Catalog.PISTOL_AMMO,Catalog.COIL_AMMO,Catalog.REVIVAL_CARD]

## Atomic permanent backpack transaction, with the same save/rollback mechanism as the wallet.
static func change_backpack_item(item_id: int, quantity_delta: int, gold_delta: int = 0) -> bool:
	ensure_loaded()
	if item_id not in BAG_IDS: return false
	var previous_bag := inventory.duplicate()
	var previous_gold := coins
	var count := int(inventory.get(item_id,0))+quantity_delta
	if count < 0 or count > Catalog.MAX_STACK or coins+gold_delta < 0 or coins+gold_delta > MAX_COINS: return false
	inventory[item_id] = count
	coins += gold_delta
	if not save():
		inventory = previous_bag
		coins = previous_gold
		return false
	events.changed.emit(coins)
	return true

static func _save_path() -> String:
	return override_path if not override_path.is_empty() else "user://player_profile.cfg"


static func has_saved_profile() -> bool:
	var path := _save_path()
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")


static func ensure_loaded() -> void:
	var path := _save_path()
	if _loaded_path == path: return
	_loaded_path = path
	coins = 0
	inventory = {}
	unlocked = ["knight"]
	discovered_enemies = []
	bestiary_unsaved = false
	_selected_character = "knight"
	settled_runs = []
	message = ""
	tutorial_lessons = []
	tutorial_skipped = false
	character_upgrades = {}
	weapon_upgrades = {}
	var config := ConfigFile.new()
	if config.load(path) != OK:
		# An interrupted write must not turn a valid wallet into an empty profile.
		if config.load(path + ".bak") != OK: return
	var lessons: Variant = config.get_value("tutorial", "lessons", [])
	if lessons is Array:
		for lesson in lessons:
			if lesson is String and lesson not in tutorial_lessons: tutorial_lessons.append(lesson)
	var skipped: Variant = config.get_value("tutorial", "skipped", false)
	tutorial_skipped = skipped is bool and skipped
	var saved: Variant = config.get_value("profile", "coins", 0)
	if saved is int: coins = clampi(saved, 0, 100000000)
	var saved_bag: Variant = config.get_value("profile","inventory",{})
	if saved_bag is Dictionary:
		for id in BAG_IDS:
			var count: Variant = saved_bag.get(id,0)
			if count is int: inventory[id] = clampi(count,0,Catalog.MAX_STACK)
	var settled: Variant = config.get_value("profile", "settled_runs", [])
	if settled is Array: settled_runs = settled
	var owned: Variant = config.get_value("profile", "characters", [])
	if owned is Array:
		for id in owned:
			if id is String and PRICES.has(id) and id not in unlocked: unlocked.append(id)
	var selected: Variant = config.get_value("profile", "selected_character", "knight")
	if (selected is String or selected is StringName) and String(selected) in unlocked:
		_selected_character = String(selected)
	# Legacy encounter records cannot prove a kill. Start the defeat ledger empty.
	var discoveries: Variant = config.get_value("profile", "defeated_enemies", [])
	if discoveries is Array:
		for id in discoveries:
			if not id is String: continue
			var canonical := EnemyCodex.canonical_id(id)
			if canonical in EnemyCodex.IDS and canonical not in discovered_enemies: discovered_enemies.append(canonical)
	var upgrades: Variant = config.get_value("profile", "upgrades", {})
	if upgrades is Dictionary:
		character_upgrades = _clean_upgrades(upgrades.get("character",{}), true)
		weapon_upgrades = _clean_upgrades(upgrades.get("weapon",{}), false)
	if config.get_value("profile", "upgrade_version", 0) != 1:
		save() # save() preserves a valid pre-migration .bak before replacement.


static func discover_enemy(id: String) -> bool:
	id = EnemyCodex.canonical_id(id)
	# Called only after a verified combat death; keep the public API stable.
	ensure_loaded()
	if id not in EnemyCodex.IDS or id in discovered_enemies: return false
	discovered_enemies.append(id)
	# A failed save retains session discoveries and exposes a retry in the codex.
	if not save(): bestiary_unsaved = true
	return true

static func owns(id: String) -> bool:
	ensure_loaded()
	return id in unlocked

static func get_selected_character() -> String:
	ensure_loaded()
	return _selected_character if _selected_character in unlocked else "knight"

static func set_selected_character(id: String) -> bool:
	ensure_loaded()
	if id != "knight" and not PRICES.has(id):
		message = "无效角色"
		return false
	if not owns(id):
		message = "请先解锁该角色"
		return false
	var previous := _selected_character
	_selected_character = id
	if not save():
		_selected_character = previous
		return false
	return true

static func save() -> bool:
	ensure_loaded()
	var config := ConfigFile.new()
	if config.load(_loaded_path) != OK: config.load(_loaded_path + ".bak")
	config.set_value("tutorial", "lessons", tutorial_lessons)
	config.set_value("tutorial", "skipped", tutorial_skipped)
	config.set_value("profile", "coins", coins)
	config.set_value("profile", "inventory", inventory)
	config.set_value("profile", "settled_runs", settled_runs)
	config.set_value("profile", "characters", unlocked)
	config.set_value("profile", "defeated_enemies", discovered_enemies)
	config.set_value("profile", "selected_character", get_selected_character())
	config.set_value("profile", "upgrades", {"character":character_upgrades,"weapon":weapon_upgrades})
	config.set_value("profile", "upgrade_version", 1)
	# Write beside the destination, then replace it only after the complete file
	# is closed. Keep the last valid profile as a recovery copy.
	var temporary := _loaded_path + ".tmp"
	var ok := config.save(temporary) == OK
	if ok and FileAccess.file_exists(_loaded_path):
		var previous := ConfigFile.new()
		if previous.load(_loaded_path) == OK:
			ok = DirAccess.copy_absolute(_loaded_path, _loaded_path + ".bak") == OK
	if ok:
		ok = DirAccess.rename_absolute(temporary, _loaded_path) == OK
	if not ok and FileAccess.file_exists(temporary):
		DirAccess.remove_absolute(temporary)
	message = "" if ok else "存档失败，请检查存储权限后重试"
	if ok: bestiary_unsaved = false
	return ok

static func set_coins(amount: int) -> bool:
	ensure_loaded()
	if amount == coins: return true
	var previous := coins
	coins = clampi(amount, 0, 100000000)
	if save():
		events.changed.emit(coins)
		return true
	coins = previous
	return false

static func unlock_character(id: String) -> bool:
	ensure_loaded()
	if owns(id):
		message = "角色已解锁，不会重复扣费"
		return false
	if not PRICES.has(id):
		message = "无效角色"
		return false
	if coins < PRICES[id]:
		message = "金币不足，需要 %d 金币" % PRICES[id]
		return false
	var previous := coins
	coins -= PRICES[id]
	unlocked.append(id)
	if not save():
		coins = previous
		unlocked.erase(id)
		return false
	message = "角色已解锁，可选择进入游戏"
	events.changed.emit(coins)
	return true

static func _clean_upgrades(raw: Variant, character: bool) -> Dictionary:
	var result := {}
	for id in (UpgradeRules.CHARACTERS if character else UpgradeRules.WEAPONS):
		var entry: Variant = raw.get(id,{}) if raw is Dictionary else {}
		var clean := {}
		for key in (UpgradeRules.COSTS.keys() if character else ["level"]):
			var value: Variant = entry.get(key,0) if entry is Dictionary else 0
			clean[key] = clampi(value,0,UpgradeRules.COSTS[key].size() if character else 3) if value is int else 0
		result[id] = clean
	return result

static func character_level(id: String, stat: String) -> int:
	ensure_loaded()
	return character_upgrades.get(id,{}).get(stat,0)

static func purchase_attribute_plan(id: String, increments: Dictionary, expected: Dictionary) -> bool:
	ensure_loaded()
	if _upgrade_busy or not upgrade_menu_open:
		message = "只能在主菜单升级"
		return false
	if id not in UpgradeRules.CHARACTERS or not owns(id):
		message = "请先解锁该角色"
		return false
	var total := 0
	for stat: Variant in increments:
		var count: Variant = increments[stat]
		if stat not in UpgradeRules.COSTS or not count is int or count < 0:
			message = "无效升级方案"
			return false
		var level := character_level(id,stat)
		if expected.get(stat,-1) != level:
			message = "属性已变化，请重新选择"
			return false
		if count > UpgradeRules.COSTS[stat].size() - level:
			message = "升级方案超过属性上限"
			return false
		for index in range(level,level+count): total += UpgradeRules.COSTS[stat][index]
	if total <= 0:
		message = "请先选择需要提升的属性"
		return false
	if coins < total:
		message = "金币不足，还差 %d 金币" % (total-coins)
		return false
	_upgrade_busy = true
	var previous_coins := coins
	var previous := character_upgrades.duplicate(true)
	coins -= total
	if not character_upgrades.has(id): character_upgrades[id] = {}
	for stat: String in increments:
		character_upgrades[id][stat] = character_level(id,stat) + increments[stat]
	if not save():
		coins = previous_coins
		character_upgrades = previous
		_upgrade_busy = false
		return false
	message = "升级成功 · 消费 %d 金币，剩余 %d 金币" % [total,coins]
	_upgrade_busy = false
	events.changed.emit(coins)
	return true

static func weapon_level(id: String) -> int:
	ensure_loaded()
	return weapon_upgrades.get(id,{}).get("level",0)

## The confirmation carries the displayed level. Replaying it cannot buy again.
static func purchase_upgrade(kind: String, id: String, stat: String, expected_level: int) -> bool:
	ensure_loaded()
	if _upgrade_busy: return false
	if not upgrade_menu_open:
		message = "只能在主菜单升级"
		return false
	var character := kind == "character"
	if (kind not in ["character","weapon"] or
		(character and (id not in UpgradeRules.CHARACTERS or stat not in UpgradeRules.COSTS)) or
		(not character and (id not in UpgradeRules.WEAPONS or stat != "level"))):
		message = "无效升级项目"
		return false
	var level := character_level(id,stat) if character else weapon_level(id)
	var maximum: int = UpgradeRules.COSTS[stat].size() if character else 3
	if level >= maximum:
		message = "已满级"
		return false
	if expected_level != level:
		message = "该升级已处理，请刷新后重试"
		return false
	var price: int = UpgradeRules.COSTS[stat][level] if character else UpgradeRules.weapon_cost(id,level)
	if coins < price:
		message = "金币不足，需要 %d 金币" % price
		return false
	_upgrade_busy = true
	var previous_coins := coins
	var ledger := character_upgrades if character else weapon_upgrades
	var previous := ledger.duplicate(true)
	coins -= price
	if not ledger.has(id): ledger[id] = {}
	ledger[id][stat] = level+1
	if not save():
		coins = previous_coins
		if character: character_upgrades = previous
		else: weapon_upgrades = previous
		_upgrade_busy = false
		return false
	message = "升级成功 · Lv%d" % (level+1)
	events.changed.emit(coins)
	_upgrade_busy = false
	return true

## 通关结算入账：同一局（run_id）只结算一次；保存失败回滚。
static func settle_run(run_id: String, pending: int) -> bool:
	ensure_loaded()
	if pending < 0: return false
	return commit_run(run_id,pending,inventory.duplicate())

## Failure never commits pending run assets or deletes previously settled assets.
## Retained as a compatibility port; no save is needed for a rollback.
static func forfeit_run(run_id: String) -> bool:
	ensure_loaded()
	return not run_id.is_empty()

## Commit wallet delta and the complete surviving backpack in one atomic save.
static func commit_run(run_id: String, delta: int, bag: Dictionary) -> bool:
	ensure_loaded()
	if run_id.is_empty(): return false
	if run_id in settled_runs: return true
	if coins+delta < 0 or coins+delta > MAX_COINS: return false
	for id in bag:
		if id not in BAG_IDS or not bag[id] is int or bag[id] < 0 or bag[id] > Catalog.MAX_STACK: return false
	var previous := coins
	var previous_bag := inventory.duplicate()
	coins += delta
	inventory = bag.duplicate()
	settled_runs.append(run_id)
	if not save():
		coins = previous
		inventory = previous_bag
		settled_runs.erase(run_id)
		return false
	events.changed.emit(coins)
	return true

## Tutorial transactions share the existing atomic profile and backup recovery.
static func save_tutorial(lessons: Array[String], skipped: bool) -> bool:
	ensure_loaded()
	var before := tutorial_lessons.duplicate()
	var was_skipped := tutorial_skipped
	tutorial_lessons.assign(lessons)
	tutorial_skipped = skipped
	if save(): return true
	tutorial_lessons.assign(before)
	tutorial_skipped = was_skipped
	return false
