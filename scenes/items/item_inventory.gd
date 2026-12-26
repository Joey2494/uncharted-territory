extends Node3D

signal pickup_succeeded(target: Node)
signal item_used(item_type: int)
signal inventory_changed(potions: int, runes: int)
signal buff_changed(multiplier: float, remaining: float)
signal pickup_prompt_changed(message: String)
signal feedback(message: String)
signal state_changed(snapshot: Dictionary)
signal gold_changed(amount: int)
signal guard_changed(active: bool)
signal weapon_changed(item_id: int, ammunition: int)
signal purchase_completed(item_id: int, quantity: int, cost: int)

const Catalog = preload("res://data/item_catalog.gd")
const InputKeys := preload("res://scripts/integration/game_controls.gd")
const Profile = preload("res://scripts/integration/player_profile.gd")
const HEALTH_POTION: int = Catalog.HEALTH_POTION
const ATTACK_RUNE: int = Catalog.ATTACK_RUNE
const GUARD_RUNE: int = Catalog.GUARD_RUNE
const FIREARM: int = Catalog.FIREARM

@export_range(1, 100, 1) var potion_healing: int = 2
@export_range(1.1, 5.0, 0.1) var rune_multiplier: float = 2.0
@export_range(1.0, 60.0, 0.5) var rune_duration: float = 10.0
@export_range(0.1, 2.0, 0.05) var use_cooldown: float = 0.25

@onready var _player: CharacterBody3D = get_parent()
@onready var _sensor: Area3D = $PickupSensor
@onready var _heal_pulse: MeshInstance3D = $HealPulse
@onready var _buff_aura: MeshInstance3D = $BuffAura

var energy_potion_count: int = 0
var potion_count: int = 0
var rune_count: int = 0
var guard_count: int = 0
var revive_card_count: int = 0
var revival_card_count: int:
	get: return revive_card_count
	set(value): revive_card_count = value
var uses_shared_wallet := false
var _local_gold := 0
var _starter_ammo: Dictionary = {}
var gold: int:
	get:
		return Profile.coins+_local_gold if uses_shared_wallet else _local_gold
	set(value):
		if uses_shared_wallet: _local_gold = value-Profile.coins
		else: _local_gold = value
var pistol_ammo: int = 0
var coil_ammo: int = 0
var ammo: int = 0
var owns_firearm: bool = false
var equipped_weapon: int = Catalog.MELEE
var guard_active: bool = false
var _claimed_rewards: Dictionary = {}
var _publishing: bool = false
var _dispatching_interaction := false
var _buff_remaining: float = 0.0
var _use_remaining: float = 0.0
var _heal_remaining: float = 0.0
var _last_buff_second: int = 0
var _last_prompt: String = ""
var _elapsed: float = 0.0


func _ready() -> void:
	_player.died.connect(_on_player_died)
	if _player.character_id == "lan":
		pistol_ammo = 16
		coil_ammo = 12

func bind_shared_wallet() -> void:
	if uses_shared_wallet: return
	Profile.ensure_loaded()
	uses_shared_wallet = true
	_local_gold = 0
	for id in Profile.BAG_IDS:
		var saved: int = Profile.inventory.get(id,0)
		var initial := get_count(id) if id in [Catalog.PISTOL_AMMO,Catalog.COIL_AMMO] else 0
		_starter_ammo[id] = mini(initial,Catalog.MAX_STACK-saved)
		_set_count(id,saved+int(_starter_ammo[id]))
	Profile.events.changed.connect(_wallet_changed)
	_publish_state()

func _wallet_changed(_balance: int) -> void:
	# Publish after the transaction has granted its items as well as charged gold.
	if not _publishing: _publish_state.call_deferred()

func _change_gold(delta: int) -> bool:
	if delta == 0: return true
	if gold+delta < 0 or gold+delta > (Profile.MAX_COINS if uses_shared_wallet else Catalog.MAX_GOLD): return false
	_local_gold += delta
	return true

func _set_count(id: int, count: int) -> void:
	match id:
		Catalog.REVIVE_CARD: revive_card_count = count
		HEALTH_POTION: potion_count = count
		ATTACK_RUNE: rune_count = count
		GUARD_RUNE: guard_count = count
		Catalog.ENERGY_POTION: energy_potion_count = count
		Catalog.PISTOL_AMMO: pistol_ammo = count
		Catalog.COIL_AMMO: coil_ammo = count

func pending_gold() -> int:
	return _local_gold

func settle_backpack(run_id: String) -> bool:
	if not uses_shared_wallet: return true
	var bag := {}
	for id in Profile.BAG_IDS:
		bag[id] = maxi(0,get_count(id)-int(_starter_ammo.get(id,0)))
	_publishing = true
	var ok := Profile.commit_run(run_id,_local_gold,bag)
	_publishing = false
	if ok: discard_run()
	return ok

func discard_run() -> void:
	_local_gold = 0
	_starter_ammo.clear()
	if uses_shared_wallet:
		for id in Profile.BAG_IDS: _set_count(id,int(Profile.inventory.get(id,0)))
	_publish_state()


## Roll back this run; saved gold and the saved bag remain the source of truth.
func forfeit_run(_run_id: String) -> bool:
	discard_run()
	return true


## Legacy entry point delegates to the same authorized service transaction.
func try_use_revival_card(host: Node) -> bool:
	if host != _player.revival_host or not is_instance_valid(host) or host.get("_revive") == null:
		return false
	if host._run_state != host.RunState.REVIVE or host._transition_queued: return false
	var was_dead: bool = _player.is_dead()
	host._revive.request_use()
	return was_dead and not _player.is_dead()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("interact"):
		if try_interact_nearest():
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("use_health_potion"):
		try_use_potion()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("use_attack_rune"):
		try_use_rune()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("use_guard_rune"):
		try_use_guard()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("use_energy_potion"):
		try_use_energy_potion()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("switch_weapon"):
		_player.get_node("WeaponLoadout").try_switch()
		get_viewport().set_input_as_handled()



const POTION_DELAY := 15.0
var health_remaining := 0.0
var purchase_remaining := 0.0

func in_combat() -> bool:
	var world := _player.get_parent()
	if world.has_method("is_combat_active"): return world.is_combat_active()
	if world.has_method("in_combat"): return world.in_combat()
	return false

func _physics_process(delta: float) -> void:
	health_remaining = maxf(0,health_remaining - delta)
	purchase_remaining = maxf(0,purchase_remaining - delta)
	if health_remaining < 0.00001: health_remaining = 0
	if purchase_remaining < 0.00001: purchase_remaining = 0
	_elapsed += delta
	_use_remaining = maxf(0.0, _use_remaining - delta)
	if _use_remaining < 0.000001:
		_use_remaining = 0.0
	if _buff_remaining > 0.0:
		_buff_remaining = maxf(0.0, _buff_remaining - delta)
		if _buff_remaining < 0.000001:
			_buff_remaining = 0.0
		var seconds := int(ceil(_buff_remaining))
		if seconds != _last_buff_second:
			_last_buff_second = seconds
			buff_changed.emit(get_multiplier(), _buff_remaining)
			if _buff_remaining == 0.0:
				feedback.emit("攻击强化已结束")
	_buff_aura.visible = _buff_remaining > 0.0
	_buff_aura.scale = Vector3.ONE * (1.0 + sin(_elapsed * 6.0) * 0.08)
	_heal_remaining = maxf(0.0, _heal_remaining - delta)
	_heal_pulse.visible = _heal_remaining > 0.0
	if _heal_pulse.visible:
		var progress := 1.0 - _heal_remaining / 0.45
		_heal_pulse.scale = Vector3.ONE * lerpf(0.6, 2.2, progress)
		_heal_pulse.transparency = progress
	var nearest := _get_nearest_interaction_target()
	var prompt: String = ""
	if nearest != null:
		prompt = nearest.get_interaction_prompt() if nearest.has_method("get_interaction_prompt") else "[E] 拾取 " + nearest.get_display_name()
	if not prompt.is_empty(): prompt = InputKeys.text(prompt)
	if prompt != _last_prompt:
		_last_prompt = prompt
		pickup_prompt_changed.emit(prompt)


func _can_use() -> bool:
	return is_node_ready() and can_process() and not _player.is_dead() and not _publishing


func _can_use_menu(menu: Node, purchasing: bool) -> bool:
	# Only the bound, open commerce view may transact while gameplay is paused.
	# Rewards, pickups, firing and hotkeys retain the normal processing guard.
	return is_node_ready() and not _publishing and not _player.is_dead() \
		and is_instance_valid(menu) and menu.is_in_group("commerce_controllers") \
		and menu.has_method("allows_inventory_action") \
		and menu.allows_inventory_action(self, purchasing)


func get_nearest_pickup() -> Area3D:
	if not _can_use() or in_combat():
		return null
	var nearest: Area3D = null
	var best_distance: float = INF
	for area in _sensor.get_overlapping_areas():
		if area.has_method("can_collect") and area.can_collect(_player):
			var distance := _player.global_position.distance_squared_to(area.global_position)
			if distance < best_distance:
				nearest = area
				best_distance = distance
	return nearest


func try_pickup_nearest() -> bool:
	var item := get_nearest_pickup()
	return item != null and item.try_collect(_player)


func _get_nearest_interaction_target() -> Node3D:
	if not _can_use():
		return null
	var nearest: Node3D = get_nearest_pickup()
	var best_distance := _player.global_position.distance_squared_to(nearest.global_position) if nearest != null else INF
	var fighting := in_combat()
	var group := "combat_story_interaction" if fighting else "world_interactables"
	for node in get_tree().get_nodes_in_group(group):
		if fighting and not node.is_in_group("world_interactables"): continue
		if not node is Node3D or not _player.get_parent().is_ancestor_of(node) or node.is_queued_for_deletion():
			continue
		if not node.has_method("can_interact") or not node.can_interact(_player):
			continue
		var distance: float = _player.global_position.distance_squared_to(node.global_position)
		# Keep the HUD and interact key on the same usable device near its handle.
		# A pickup is still eligible further away, or when the device is disabled.
		var prefer_device := false
		if nearest is Area3D:
			var reach := float(node.get_meta(&"interaction_priority_radius",0.0))
			prefer_device = (reach > 0.0 and distance <= reach*reach
				or str(nearest.get_meta("reward_source","")).begins_with("mana:"))
		if distance < best_distance or prefer_device:
			nearest = node
			best_distance = distance
	return nearest


## 实体在这次按键处理内同步发出的消息属于交互结果。
func is_dispatching_interaction() -> bool:
	return _dispatching_interaction


func try_interact_nearest() -> bool:
	if _dispatching_interaction:
		return false
	var target := _get_nearest_interaction_target()
	if target == null:
		return false
	_dispatching_interaction = true
	var success: bool = target.try_interact(_player) if target.has_method("try_interact") else target.try_collect(_player)
	_dispatching_interaction = false
	if success:
		pickup_succeeded.emit(target)
	return success


func add_item(item_type: int, quantity: int = 1) -> bool:
	if not grant_reward("", {item_type: quantity}):
		return false
	feedback.emit("获得 %s ×%d" % [Catalog.get_item(item_type).name, quantity])
	return true


func try_use_potion(menu: Node = null) -> bool:
	if health_remaining > 0:
		feedback.emit("生命药剂冷却 · %d 秒" % ceili(health_remaining))
		return false
	if (not _can_use() and not _can_use_menu(menu, false)) or _use_remaining > 0.0:
		return false
	if potion_count <= 0:
		feedback.emit("没有生命药剂")
		return false
	_publishing = true
	var restored: int = _player.heal(ceili(_player.max_hp * 0.5), menu)
	_publishing = false
	if restored <= 0:
		feedback.emit("生命值已满，药剂未消耗")
		return false
	potion_count -= 1
	health_remaining = POTION_DELAY
	_use_remaining = use_cooldown
	_heal_remaining = 0.45
	_heal_pulse.show()
	_heal_pulse.scale = Vector3.ONE * 0.6
	_heal_pulse.transparency = 0.0
	_publish_state()
	item_used.emit(HEALTH_POTION)
	feedback.emit("使用生命药剂 · 恢复 %d 点生命" % restored)
	return true


func try_use_rune(menu: Node = null) -> bool:
	if (not _can_use() and not _can_use_menu(menu, false)) or _use_remaining > 0.0:
		return false
	if rune_count <= 0:
		feedback.emit("没有攻击强化符文")
		return false
	var was_active := _buff_remaining > 0.0
	rune_count -= 1
	_buff_remaining = rune_duration
	_last_buff_second = int(ceil(_buff_remaining))
	_use_remaining = use_cooldown
	_buff_aura.show()
	_publish_state()
	buff_changed.emit(get_multiplier(), _buff_remaining)
	item_used.emit(ATTACK_RUNE)
	feedback.emit("攻击强化%s · 伤害 ×%s，持续 %s 秒" % ["已刷新" if was_active else "已激活", str(rune_multiplier).trim_suffix(".0"), str(rune_duration).trim_suffix(".0")])
	return true


func get_multiplier() -> float:
	return rune_multiplier if _buff_remaining > 0.0 else 1.0


func get_buff_remaining() -> float:
	return _buff_remaining


func get_use_cooldown_remaining() -> float:
	return _use_remaining


func get_attack_damage(base_damage: int) -> int:
	return maxi(0, roundi(base_damage * get_multiplier()))


func _on_player_died() -> void:
	_buff_remaining = 0.0
	_heal_remaining = 0.0
	guard_active = false
	_buff_aura.hide()
	_heal_pulse.hide()
	buff_changed.emit(1.0, 0.0)
	_publish_state()


func get_count(item_id: int) -> int:
	match item_id:
		Catalog.REVIVE_CARD: return revive_card_count
		Catalog.PISTOL_AMMO: return pistol_ammo
		Catalog.COIL_AMMO: return coil_ammo
		Catalog.ENERGY_POTION: return energy_potion_count
		HEALTH_POTION: return potion_count
		ATTACK_RUNE: return rune_count
		GUARD_RUNE: return guard_count
		FIREARM: return 1 if owns_firearm else 0
		Catalog.AMMO: return ammo
	return 0


func get_snapshot() -> Dictionary:
	return {
		"gold": gold, "items": {Catalog.REVIVE_CARD:revive_card_count,Catalog.PISTOL_AMMO:pistol_ammo,Catalog.COIL_AMMO:coil_ammo,Catalog.ENERGY_POTION: energy_potion_count, HEALTH_POTION: potion_count, ATTACK_RUNE: rune_count,
		GUARD_RUNE: guard_count, FIREARM: get_count(FIREARM), Catalog.AMMO: ammo},
		"equipped_weapon": equipped_weapon, "ammo": ammo, "guard_active": guard_active,
		"attack_multiplier": get_multiplier(), "buff_remaining": _buff_remaining,
	}


func _publish_state() -> void:
	# A synchronous UI callback cannot start a second transaction halfway through.
	_publishing = true
	inventory_changed.emit(potion_count, rune_count)
	gold_changed.emit(gold)
	guard_changed.emit(guard_active)
	weapon_changed.emit(equipped_weapon, ammo)
	state_changed.emit(get_snapshot())
	_publishing = false


func has_claimed(source_id: String) -> bool:
	return not source_id.is_empty() and _claimed_rewards.has(source_id)


func _can_receive(items: Dictionary, coins: int) -> bool:
	if coins < 0 or gold > (Profile.MAX_COINS if uses_shared_wallet else Catalog.MAX_GOLD) - coins:
		return false
	var added_ammo := int(items.get(Catalog.AMMO, 0))
	for item_id in items:
		var quantity = items[item_id]
		if not item_id is int or not quantity is int or quantity <= 0 or not Catalog.ITEMS.has(item_id):
			return false
		if item_id == FIREARM:
			if quantity != 1:
				return false
			added_ammo += Catalog.INITIAL_AMMO
		elif get_count(item_id) > Catalog.MAX_STACK - quantity:
			return false
	if _player.has_node("WeaponLoadout"):
		var pistol_added := int(items.get(Catalog.PISTOL_AMMO,0))+int(items.get(Catalog.AMMO,0))
		var coil_added := int(items.get(Catalog.COIL_AMMO,0))+int(items.get(FIREARM,0))*12
		return pistol_ammo <= Catalog.MAX_STACK-pistol_added and coil_ammo <= Catalog.MAX_STACK-coil_added
	return ammo <= Catalog.MAX_STACK - added_ammo


func _receive_items(items: Dictionary) -> void:
	revive_card_count += int(items.get(Catalog.REVIVE_CARD,0))
	pistol_ammo += int(items.get(Catalog.PISTOL_AMMO,0))
	coil_ammo += int(items.get(Catalog.COIL_AMMO,0))
	if _player.has_node("WeaponLoadout"):
		pistol_ammo += int(items.get(Catalog.AMMO,0))
		coil_ammo += int(items.get(FIREARM,0))*12
	energy_potion_count += int(items.get(Catalog.ENERGY_POTION, 0))
	potion_count += int(items.get(HEALTH_POTION, 0))
	rune_count += int(items.get(ATTACK_RUNE, 0))
	guard_count += int(items.get(GUARD_RUNE, 0))
	if _player.has_node("WeaponLoadout"): return
	ammo += int(items.get(Catalog.AMMO, 0))
	if items.has(FIREARM):
		# A second weapon reward becomes ammunition without creating two weapons.
		owns_firearm = true
		ammo += Catalog.INITIAL_AMMO


func grant_reward(source_id: String, items: Dictionary, coins: int = 0) -> bool:
	if _publishing or not _can_use() or has_claimed(source_id) or (items.is_empty() and coins == 0) or not _can_receive(items, coins):
		return false
	_publishing = true
	var received := _change_gold(coins)
	_publishing = false
	if not received:
		feedback.emit(Profile.message if uses_shared_wallet else "金币无法入账")
		return false
	if not source_id.is_empty():
		_claimed_rewards[source_id] = true
	_receive_items(items)
	_publish_state()
	return true


func add_gold(amount: int, source_id: String = "") -> bool:
	return amount > 0 and grant_reward(source_id, {}, amount)


func get_purchase_error(item_id: int, quantity: int = 1, menu: Node = null) -> String:
	if not _can_use() and not _can_use_menu(menu, true):
		return "当前无法购买"
	if _player.has_node("WeaponLoadout") and item_id in [FIREARM,Catalog.AMMO]: return "请购买对应的手枪弹或磁芯弹"
	var product := Catalog.get_item(item_id)
	if product.is_empty() or quantity <= 0 or quantity > 99:
		return "无效商品或数量"
	if item_id == Catalog.ENERGY_POTION:
		if purchase_remaining > 0.0: return "星蓝药剂限购 · %d 秒" % ceili(purchase_remaining)
		if quantity != 1: return "星蓝药剂每次只能购买一瓶"
	if item_id == FIREARM and (owns_firearm or quantity != 1):
		return "已拥有手炮" if owns_firearm else "每次只能购买一把手炮"
	if item_id == Catalog.AMMO and not owns_firearm:
		return "请先获得手炮"
	if gold < int(product.price) * quantity:
		return "金币不足"
	if not _can_receive({item_id: int(product.quantity) * quantity}, 0):
		return "背包已满"
	return ""


func try_purchase(item_id: int, quantity: int = 1, menu: Node = null) -> bool:
	if _publishing:
		return false
	var error := get_purchase_error(item_id, quantity, menu)
	if not error.is_empty():
		feedback.emit(error)
		return false
	var product := Catalog.get_item(item_id)
	var cost := int(product.price) * quantity
	# Commit both changes before any signal or user callback can observe them.
	_publishing = true
	var paid := _change_gold(-cost)
	_publishing = false
	if not paid:
		feedback.emit(Profile.message if uses_shared_wallet else "金币不足")
		return false
	if item_id == Catalog.ENERGY_POTION: purchase_remaining = POTION_DELAY
	_receive_items({item_id: int(product.quantity) * quantity})
	_publish_state()
	_publishing = true
	purchase_completed.emit(item_id, int(product.quantity) * quantity, cost)
	feedback.emit("购买成功：%s" % product.name)
	_publishing = false
	return true

func get_revive_card_count() -> int:
	return revive_card_count

## Death purchase is immediately consumed, so it requires no free inventory slot.
## Spend pending earnings first; the saved-wallet portion stays spent after a failed run.
func purchase_immediate_revival() -> bool:
	var cost: int = Catalog.get_item(Catalog.REVIVE_CARD).price
	var run: Node = get_tree().current_scene
	if _publishing or not is_instance_valid(run) or run.get("_items") != self or run.get("_revive") == null:
		return false
	if run._run_state != run.RunState.REVIVE or run._transition_queued or not _player.can_revive() or gold < cost:
		return false
	var previous_local := _local_gold
	var previous_saved := Profile.coins
	var pending_cost := mini(cost,maxi(0,_local_gold)) if uses_shared_wallet else cost
	_publishing = true
	if uses_shared_wallet and not Profile.set_coins(previous_saved-(cost-pending_cost)):
		_publishing = false
		return false
	_local_gold -= pending_cost
	var ok: bool = _player.revive()
	if not ok:
		_local_gold = previous_local
		if uses_shared_wallet: Profile.set_coins(previous_saved)
	_publishing = false
	_publish_state()
	return ok

## Menu purchase persists only this product; in-run purchases follow the existing run economy.
func purchase_revive_card(menu: Node) -> bool:
	if not _can_use_menu(menu,true) or not get_purchase_error(Catalog.REVIVE_CARD,1,menu).is_empty(): return false
	if not uses_shared_wallet or menu._playing:
		return try_purchase(Catalog.REVIVE_CARD,1,menu)
	_publishing = true
	var product := Catalog.get_item(Catalog.REVIVE_CARD)
	var ok := Profile.change_backpack_item(Catalog.REVIVE_CARD,1,-int(product.price))
	if ok: revive_card_count += 1
	_publishing = false
	if ok:
		_publish_state()
		_publishing = true
		purchase_completed.emit(Catalog.REVIVE_CARD,1,int(product.price))
		_publishing = false
	return ok

## Consume pending cards first. Saved cards are deducted durably before revival.
func consume_revive_card() -> bool:
	if _publishing or revive_card_count <= 0 or not _player.can_revive(): return false
	_publishing = true
	var saved: int = Profile.inventory.get(Catalog.REVIVE_CARD,0) if uses_shared_wallet else 0
	if uses_shared_wallet and revive_card_count <= saved:
		if not Profile.change_backpack_item(Catalog.REVIVE_CARD,-1):
			_publishing = false
			return false
	revive_card_count -= 1
	_publishing = false
	_publish_state()
	_publishing = true
	item_used.emit(Catalog.REVIVE_CARD)
	_publishing = false
	return true


func try_use_item(item_id: int, menu: Node = null) -> bool:
	match item_id:
		Catalog.REVIVAL_CARD:
			feedback.emit("复活卡在倒下后使用，当前未消耗")
			return false
		Catalog.ENERGY_POTION: return try_use_energy_potion(menu)
		HEALTH_POTION: return try_use_potion(menu)
		ATTACK_RUNE: return try_use_rune(menu)
		GUARD_RUNE: return try_use_guard(menu)
		FIREARM: return try_equip(FIREARM, menu)
	return false


func try_use_guard(menu: Node = null) -> bool:
	if (not _can_use() and not _can_use_menu(menu, false)) or _use_remaining > 0.0 or guard_count <= 0:
		return false
	if guard_active:
		feedback.emit("守护已生效，符文未消耗")
		return false
	guard_count -= 1
	guard_active = true
	_use_remaining = use_cooldown
	_publish_state()
	feedback.emit("守护已激活")
	return true


func consume_guard() -> bool:
	if not _can_use() or not guard_active:
		return false
	guard_active = false
	_publish_state()
	feedback.emit("守护抵挡了一次伤害")
	return true


func try_equip(item_id: int, menu: Node = null) -> bool:
	if _player.has_node("WeaponLoadout"):
		feedback.emit("角色专属武器不可替换")
		return false
	if (not _can_use() and not _can_use_menu(menu, false)) or (item_id != Catalog.MELEE and item_id != FIREARM):
		return false
	if item_id == FIREARM and not owns_firearm:
		return false
	if _player.is_dodging() or _player.get_node("MeleeAttack").is_attacking():
		return false
	var ability := _player.get_node("CharacterAbility")
	if ability.is_guarding() or ability.is_casting() or _player.get_node("EnergyShock").is_action_locked():
		return false
	equipped_weapon = item_id
	_publish_state()
	feedback.emit(("已切换手炮 · %s 开火，%s 切回近战" if item_id == FIREARM else "已切换近战 · %s 攻击，%s 切换手炮") % [InputKeys.key("attack"), InputKeys.key("switch_weapon")])
	return true


func try_spend_ammo() -> bool:
	if not _can_use() or equipped_weapon != FIREARM or not owns_firearm or ammo <= 0:
		return false
	ammo -= 1
	_publish_state()
	return true

func try_use_energy_potion(menu: Node = null) -> bool:
	if (not _can_use() and not _can_use_menu(menu, false)) or _use_remaining > 0.0 or energy_potion_count <= 0:
		return false
	_publishing = true
	var restored: float = _player.restore_energy(_player.max_energy * 0.5, menu)
	_publishing = false
	if restored <= 0.0:
		feedback.emit("能量已满，星蓝药剂未消耗")
		return false
	energy_potion_count -= 1
	_use_remaining = use_cooldown
	_publish_state()
	item_used.emit(Catalog.ENERGY_POTION)
	feedback.emit("使用星蓝药剂 · 恢复 %s 点能量" % str(restored).trim_suffix(".0"))
	return true

func try_load_magazine(item_id: int, missing: int) -> int:
	if not _can_use() or missing <= 0 or item_id not in [Catalog.PISTOL_AMMO,Catalog.COIL_AMMO]: return 0
	var loadout := _player.get_node_or_null("WeaponLoadout")
	if loadout == null or loadout.ammo_type() != item_id: return 0
	missing = mini(missing,loadout.current().magazine-loadout.slots[loadout.active].ammo)
	var loaded := mini(missing,get_count(item_id))
	if loaded <= 0: return 0
	_starter_ammo[item_id] = maxi(0,int(_starter_ammo.get(item_id,0))-loaded)
	if item_id == Catalog.PISTOL_AMMO: pistol_ammo -= loaded
	else: coil_ammo -= loaded
	_publish_state()
	return loaded
