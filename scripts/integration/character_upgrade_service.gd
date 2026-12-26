extends Node
## Connect Tang's presentation to Yu's permanent upgrade transactions.
const Profile = preload("res://scripts/integration/player_profile.gd")
const Rules = preload("res://scripts/integration/upgrade_rules.gd")
const Characters = preload("res://scenes/player/character_catalog.gd")
const Weapons = preload("res://scenes/weapons/weapon_catalog.gd")
var selector: Control
var host: Node
var confirmation: ConfirmationDialog
var pending: Dictionary = {}
var feedback := ""

func configure(view: Control, run_host: Node) -> void:
	selector = view
	host = run_host
	confirmation = ConfirmationDialog.new()
	confirmation.title = "确认永久升级"
	confirmation.ok_button_text = "确认升级"
	confirmation.cancel_button_text = "取消"
	selector.add_child(confirmation)
	confirmation.confirmed.connect(_confirm)
	confirmation.canceled.connect(_cancel)
	selector.growth.set_data_provider(snapshot)
	selector.growth.set_upgrade_handler(_request)
	selector.growth.set_attribute_handler(purchase_attributes)
	selector.growth.request_cancelled.connect(_request_cancelled)
	selector.visibility_changed.connect(_visibility_changed)
	_visibility_changed()

func available() -> bool:
	return is_instance_valid(selector) and selector.is_visible_in_tree() and host._run_state == host.RunState.MENU and not host._transition_queued

func _visibility_changed() -> void:
	Profile.upgrade_menu_open = available()
	if not available():
		pending.clear()
		confirmation.hide()

func _exit_tree() -> void:
	Profile.upgrade_menu_open = false

func snapshot(id: String) -> Dictionary:
	Profile.ensure_loaded()
	var data := Characters.definition(id)
	var attributes := []
	var weapons := []
	var character_levels := {}
	var weapon_levels := {}
	var total := 0
	for stat in ["hp","attack","shield","energy"]:
		var level := Profile.character_level(id,stat)
		character_levels[stat] = level
		total += level
		var maximum: int = Rules.COSTS[stat].size()
		var price: int = Rules.COSTS[stat][level] if level < maximum else 0
		var next := "已满级" if level >= maximum else "下一级 %d → %d" % [data[stat],data[stat]+Rules.GAINS[stat]]
		attributes.append({"id":stat,"title":Rules.LABELS[stat],"current":data[stat],"level":level,"gain":Rules.GAINS[stat],"costs":Rules.COSTS[stat],"value_text":"Lv%d / %d · 当前 %d" % [level,maximum,data[stat]],"description":next,"cost_text":"已满级" if level >= maximum else "%d 金币" % price,"enabled":level < maximum and Profile.coins >= price,"disabled_reason":"已满级" if level >= maximum else "金币不足"})
		if stat == "attack":
			attributes.back().value_text = "Lv%d / %d · 伤害 +%d%%" % [level,maximum,level*10]
			attributes.back().description = "每级 +10%，与武器合计最高 +30%"
	for weapon_id in Weapons.LOADOUTS[id]:
		var level := Profile.weapon_level(weapon_id)
		weapon_levels[weapon_id] = level
		var price := Rules.weapon_cost(weapon_id,level)
		weapons.append({"id":weapon_id,"title":Weapons.DATA[weapon_id].name,"value_text":"Lv%d / 3" % level,"description":Weapons.description(weapon_id,id)+("\n下一级："+Rules.EFFECTS[weapon_id][level] if level < 3 else "\n已满级"),"cost_text":"已满级" if level >= 3 else "%d 金币" % price,"enabled":level < 3 and Profile.coins >= price,"disabled_reason":"已满级" if level >= 3 else "金币不足"})
	return {"title_text":"人物升级","level_text":"角色等级  Lv.%d" % (total+1),"show_experience":false,"batch_attributes":true,"coins":Profile.coins,"owned":Profile.owns(id),"tabbed":true,"experience_value":0,"experience_max":1,"growth_text":"金币提升属性 · 防御提升护盾上限","resource_text":"持有金币 %d" % Profile.coins,"attributes":attributes,"skills":weapons,"group_titles":{"attributes":"人物属性","skills":"武器升级"},"context":{"character":character_levels,"weapon":weapon_levels},"status_text":feedback if not feedback.is_empty() else "加减调整待购方案，确认后统一扣费并保存。"}

func purchase_attributes(id: String, plan: Dictionary, expected: Dictionary, complete: Callable) -> void:
	if not available() or selector.get_selected_id() != id or not pending.is_empty():
		complete.call({"success":false,"message":"请在当前角色的菜单中确认升级"})
		return
	Profile.upgrade_menu_open = true
	var success := Profile.purchase_attribute_plan(id,plan,expected)
	feedback = Profile.message
	if success:
		host._player.refresh_upgrade_stats()
		host._player.get_node("WeaponLoadout").refresh_upgrades()
	complete.call({"success":success,"message":feedback})
	selector.refresh_upgrade_views.call_deferred()

func _request(token: String, id: String, kind: String, upgrade_id: String, context: Dictionary, complete: Callable) -> void:
	if not available() or not pending.is_empty():
		complete.call({"success":false,"message":"只能在菜单中处理一笔升级"})
		return
	var character := kind == "attributes"
	var ledger := "character" if character else "weapon"
	var level: int = context.get(ledger,{}).get(upgrade_id,-1)
	var maximum: int = Rules.COSTS.get(upgrade_id,[]).size() if character else 3
	if level < 0 or level >= maximum or (not character and upgrade_id not in Rules.WEAPONS):
		complete.call({"success":false,"message":"升级信息已失效，请刷新"})
		return
	var price: int = Rules.COSTS[upgrade_id][level] if character else Rules.weapon_cost(upgrade_id,level)
	pending = {"token":token,"character":id,"kind":ledger,"id":id if character else upgrade_id,"stat":upgrade_id if character else "level","level":level,"complete":complete}
	confirmation.dialog_text = "%s\nLv%d → Lv%d · 消费 %d 永久金币\n当前余额 %d" % [Rules.LABELS[upgrade_id] if character else Weapons.DATA[upgrade_id].name,level,level+1,price,Profile.coins]
	confirmation.popup_centered(Vector2i(400,180))

func _confirm() -> void:
	if pending.is_empty(): return
	var request := pending.duplicate()
	pending.clear()
	if not available() or selector.get_selected_id() != request.character or selector.growth.request_id != request.token: return
	Profile.upgrade_menu_open = true
	var success := Profile.purchase_upgrade(request.kind,request.id,request.stat,request.level)
	feedback = Profile.message
	if success:
		host._player.refresh_upgrade_stats()
		host._player.get_node("WeaponLoadout").refresh_upgrades()
	if request.complete.is_valid(): request.complete.call({"success":success,"message":feedback})
	# Success already schedules a view refresh through the shared wallet event.
	if not success: selector.refresh_upgrade_views.call_deferred()

func _request_cancelled(token: String) -> void:
	if pending.get("token","") == token:
		pending.clear()
		confirmation.hide()

func _cancel() -> void:
	pending.clear()
	selector.growth.cancel_pending()
