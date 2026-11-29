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
static var _selected_character: String = "knight"
static var settled_runs: Array = []
static var message := ""
const PRICES := {"lan": 100, "iron": 150, "astra": 180}
const MAX_COINS := 100000000
const Catalog = preload("res://data/item_catalog.gd")
const BAG_IDS := [Catalog.HEALTH_POTION,Catalog.ATTACK_RUNE,Catalog.GUARD_RUNE,Catalog.ENERGY_POTION,Catalog.PISTOL_AMMO,Catalog.COIL_AMMO,Catalog.REVIVE_CARD]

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

static func ensure_loaded() -> void:
	var path := override_path if not override_path.is_empty() else "user://player_profile.cfg"
	if _loaded_path == path: return
	_loaded_path = path
	coins = 0
	inventory = {}
	unlocked = ["knight"]
	_selected_character = "knight"
	settled_runs = []
	message = ""
	var config := ConfigFile.new()
	if config.load(path) != OK:
		# An interrupted write must not turn a valid wallet into an empty profile.
		if config.load(path + ".bak") != OK: return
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
	config.set_value("profile", "coins", coins)
	config.set_value("profile", "inventory", inventory)
	config.set_value("profile", "settled_runs", settled_runs)
	config.set_value("profile", "characters", unlocked)
	config.set_value("profile", "selected_character", get_selected_character())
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

## 通关结算入账：同一局（run_id）只结算一次；保存失败回滚。
static func settle_run(run_id: String, pending: int) -> bool:
	ensure_loaded()
	if pending < 0: return false
	return commit_run(run_id,pending,inventory.duplicate())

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
