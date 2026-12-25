extends RefCounted
## Adapts integer inventory IDs to the team's StringName-based UI contract.

const Catalog = preload("res://data/item_catalog.gd")
const ICONS := {
	Catalog.REVIVE_CARD: preload("res://assets/ui/revive_card.svg"),
	Catalog.ENERGY_POTION: preload("res://assets/ui/energy_potion.svg"),
	Catalog.HEALTH_POTION: preload("res://assets/ui/potion.svg"),
	Catalog.ATTACK_RUNE: preload("res://assets/ui/attack_rune.svg"),
	Catalog.GUARD_RUNE: preload("res://assets/ui/guard_rune.svg"),
	Catalog.FIREARM: preload("res://assets/ui/gun.svg"),
	Catalog.AMMO: preload("res://assets/ui/ammo.svg"),
	Catalog.PISTOL_AMMO: preload("res://assets/weapons/icons/pistol_ammo.svg"),
	Catalog.COIL_AMMO: preload("res://assets/weapons/icons/coil_ammo.svg"),
}
const TINTS := {0:Color.WHITE,1:Color.WHITE,2:Color.WHITE,3:Color.WHITE,4:Color.WHITE,5:Color.WHITE,6:Color.WHITE,7:Color.WHITE,8:Color.WHITE}


static func item_id(key: StringName) -> int:
	if key == &"revival_card": return Catalog.REVIVE_CARD
	for product in Catalog.get_products():
		if StringName(product.key) == key:
			return product.id
	return -2


static func description(product: Dictionary, inventory: Node3D) -> String:
	match int(product.id):
		Catalog.HEALTH_POTION:
			return "恢复 %d 点生命；满血不消耗" % inventory.potion_healing
		Catalog.ATTACK_RUNE:
			return "伤害 ×%s，持续 %s 秒" % [inventory.rune_multiplier, inventory.rune_duration]
	return product.description


static func products(inventory: Node3D, menu: Node) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for product in Catalog.get_products():
		if inventory.get_parent().has_node("WeaponLoadout") and product.id in [Catalog.FIREARM,Catalog.AMMO]: continue
		var error: String = inventory.get_purchase_error(product.id, 1, menu)
		result.append({
			"id": StringName(product.key), "name": product.name, "price": product.price,
			"category": "特殊卡牌" if product.id == Catalog.REVIVE_CARD else ("弹药" if product.id in [Catalog.PISTOL_AMMO,Catalog.COIL_AMMO] else "消耗品"),
			"summary": description(product, inventory), "icon": ICONS[product.id],
			"tint": TINTS[product.id], "owned": inventory.get_count(product.id),
			"can_buy": error.is_empty(),
			"purchase_label": "购买" if error.is_empty() else error,
		})
	return result


static func backpack(inventory: Node3D, menu: Node) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for product in Catalog.get_products():
		if inventory.get_parent().has_node("WeaponLoadout") and product.id in [Catalog.FIREARM,Catalog.AMMO]: continue
		var count: int = inventory.get_count(product.id)
		if count <= 0:
			continue
		var label := "使用物品"
		var usable: bool = menu.allows_inventory_action(inventory, false)
		if product.id == Catalog.REVIVE_CARD:
			label = "死亡后选择使用"
			usable = false
		elif not usable:
			label = "进入游戏后使用"
		elif product.id in [Catalog.AMMO,Catalog.PISTOL_AMMO,Catalog.COIL_AMMO]:
			label = "备用弹药"
			usable = false
		elif product.id == Catalog.FIREARM:
			label = "切回近战" if inventory.equipped_weapon == Catalog.FIREARM else "装备手炮"
			if inventory.get_parent().is_dodging() or inventory.get_parent().get_node("MeleeAttack").is_attacking():
				label = "动作结束后装备"
				usable = false
		elif product.id == Catalog.HEALTH_POTION and inventory.health_remaining > 0.0:
			label = "冷却 %d 秒" % ceili(inventory.health_remaining)
			usable = false
		elif inventory.get_use_cooldown_remaining() > 0.0:
			label = "使用冷却中"
			usable = false
		elif product.id == Catalog.GUARD_RUNE and inventory.guard_active:
			label = "守护已生效"
			usable = false
		elif product.id == Catalog.ENERGY_POTION and inventory.get_parent().energy >= inventory.get_parent().max_energy:
			label = "能量已满"
			usable = false
		elif product.id == Catalog.HEALTH_POTION and inventory.get_parent().hp >= inventory.get_parent().max_hp:
			label = "生命值已满"
			usable = false
		result.append({
			"id": StringName(product.key), "name": product.name, "count": count,
			"category": "特殊卡牌" if product.id == Catalog.REVIVE_CARD else ("弹药" if product.id in [Catalog.PISTOL_AMMO,Catalog.COIL_AMMO] else "消耗品"),
			"description": description(product, inventory), "icon": ICONS[product.id],
			"tint": TINTS[product.id], "can_use": usable, "use_label": label,
			"equipped": product.id == Catalog.FIREARM and inventory.equipped_weapon == Catalog.FIREARM,
		})
	return result


static func category(id: int) -> String:
	if id == Catalog.REVIVAL_CARD: return "珍贵消耗品 · 归生"
	return "弹药" if id in [Catalog.PISTOL_AMMO,Catalog.COIL_AMMO] else "消耗品"
