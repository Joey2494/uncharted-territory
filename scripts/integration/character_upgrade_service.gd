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
	for stat in ["hp","energy","shield"]:
		var level := Profile.character_level(id,stat)
		character_levels[stat] = level
		total += level
		var maximum: int = Rules.COSTS[stat].size()
		var price: int = Rules.COSTS[stat][level] if level < maximum else 0
		var next := "已满级" if level >= maximum else "下一级 %d → %d" % [data[stat],data[stat]+Rules.GAINS[stat]]
		attributes.append({"id":stat,"title":Rules.LABELS[stat],"value_text":"Lv%d / %d · 当前 %d" % [level,maximum,data[stat]],"description":next,"cost_text":"已满级" if level >= maximum else "%d 金币" % price,"enabled":level < maximum and Profile.coins >= price,"disabled_reason":"已满级" if level >= maximum else "金币不足"})
	for weapon_id in Weapons.LOADOUTS[id]:
		var level := Profile.weapon_level(weapon_id)
		weapon_levels[weapon_id] = level
		var price := Rules.weapon_cost(weapon_id,level)
		weapons.append({"id":weapon_id,"title":Weapons.DATA[weapon_id].name,"value_text":"Lv%d / 3" % level,"description":Weapons.description(weapon_id,id)+("\n下一级："+Rules.EFFECTS[weapon_id][level] if level < 3 else "\n已满级"),"cost_text":"已满级" if level >= 3 else "%d 金币" % price,"enabled":level < 3 and Profile.coins >= price,"disabled_reason":"已满级" if level >= 3 else "金币不足"})
	return {"title_text":"人物与武器升级","level_text":"角色属性成长 %d / 13" % total,"show_experience":false,"tabbed":true,"experience_value":0,"experience_max":1,"growth_text":"永久成长 · 每个角色独立属性，每把武器独立等级","resource_text":"永久金币 %d · 关内待结算收益不可用于升级" % Profile.coins,"attributes":attributes,"skills":weapons,"group_titles":{"attributes":"角色属性","skills":"武器升级"},"context":{"character":character_levels,"weapon":weapon_levels},"status_text":feedback if not feedback.is_empty() else "选择项目后确认消费金币；死亡、重开与退出保留升级。"}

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
