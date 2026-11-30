extends Control
signal back_requested
signal upgraded
const Profile = preload("res://scripts/integration/player_profile.gd")
const Rules = preload("res://scripts/integration/upgrade_rules.gd")
const Characters = preload("res://scenes/player/character_catalog.gd")
const Weapons = preload("res://scenes/weapons/weapon_catalog.gd")
var tabs: TabContainer
var wallet: Label
var status: Label
var character_choice: OptionButton
var weapon_choice: OptionButton
var character_rows: VBoxContainer
var weapon_rows: VBoxContainer
var confirmation: ConfirmationDialog
var pending: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color("171b20")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,24)
	add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",14)
	margin.add_child(content)
	var title := Label.new()
	title.text = "永久升级 · 旅途整备"
	title.add_theme_font_size_override("font_size",28)
	content.add_child(title)
	wallet = Label.new()
	content.add_child(wallet)
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(tabs)
	for character in [true,false]:
		var scroll := ScrollContainer.new()
		scroll.name = "角色属性" if character else "武器"
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tabs.add_child(scroll)
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation",18)
		scroll.add_child(box)
		var choice := OptionButton.new()
		choice.custom_minimum_size.y = 44
		box.add_child(choice)
		var rows := VBoxContainer.new()
		rows.add_theme_constant_override("separation",20)
		box.add_child(rows)
		if character:
			character_choice = choice
			character_rows = rows
			for id in Rules.CHARACTERS: choice.add_item(Characters.DATA[id].name)
		else:
			weapon_choice = choice
			weapon_rows = rows
			for id in Rules.WEAPONS: choice.add_item(Weapons.DATA[id].name)
		choice.item_selected.connect(func(_index: int) -> void: refresh())
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(status)
	var back := Button.new()
	back.text = "返回主菜单"
	back.custom_minimum_size.y = 46
	back.pressed.connect(close)
	content.add_child(back)
	confirmation = ConfirmationDialog.new()
	confirmation.title = "确认永久升级"
	confirmation.ok_button_text = "确认升级"
	confirmation.cancel_button_text = "取消"
	confirmation.confirmed.connect(_confirm)
	confirmation.canceled.connect(func() -> void:
		pending.clear()
		refresh())
	add_child(confirmation)
	Profile.events.changed.connect(func(_balance: int) -> void:
		if visible: refresh())
	hide()

func open() -> void:
	Profile.ensure_loaded()
	Profile.upgrade_menu_open = true
	status.text = "仅消费永久金币；关内待结算收益不能用于升级。"
	show()
	refresh()
	character_choice.grab_focus()

func close() -> void:
	Profile.upgrade_menu_open = false
	pending.clear()
	confirmation.hide()
	hide()
	back_requested.emit()

func _exit_tree() -> void:
	Profile.upgrade_menu_open = false

func refresh() -> void:
	wallet.text = "永久金币：%d · 死亡、重开与退出后保留升级" % Profile.coins
	for rows in [character_rows,weapon_rows]:
		for child in rows.get_children():
			rows.remove_child(child)
			child.queue_free()
	var id: String = Rules.CHARACTERS[character_choice.selected]
	var data := Characters.definition(id)
	for stat in ["hp","energy","shield"]:
		var level := Profile.character_level(id,stat)
		var maximum: int = Rules.COSTS[stat].size()
		var effect := "%s %d → %d" % [Rules.LABELS[stat],data[stat],data[stat]+Rules.GAINS[stat]] if level < maximum else "已满级 · %s %d" % [Rules.LABELS[stat],data[stat]]
		_add_row(character_rows,"character",id,stat,level,maximum,effect,Rules.COSTS[stat][level] if level < maximum else 0)
	id = Rules.WEAPONS[weapon_choice.selected]
	var level := Profile.weapon_level(id)
	var summary := Label.new()
	summary.text = Weapons.description(id,"")
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	weapon_rows.add_child(summary)
	_add_row(weapon_rows,"weapon",id,"level",level,3,Rules.EFFECTS[id][level] if level < 3 else "已满级",Rules.weapon_cost(id,level))

func _add_row(parent: VBoxContainer, kind: String, id: String, stat: String, level: int, maximum: int, effect: String, price: int) -> void:
	var label := Label.new()
	label.text = "Lv%d / %d · %s\n%s" % [level,maximum,effect,"下一级费用：%d 金币" % price if level < maximum else "已达到升级上限"]
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	var button := Button.new()
	button.custom_minimum_size.y = 44
	button.text = "已满级" if level >= maximum else ("金币不足" if Profile.coins < price else "升级 · %d 金币" % price)
	button.disabled = level >= maximum or Profile.coins < price or not pending.is_empty()
	button.tooltip_text = button.text
	button.pressed.connect(_request.bind(kind,id,stat,level,effect,price))
	parent.add_child(button)

func _request(kind: String, id: String, stat: String, level: int, effect: String, price: int) -> void:
	if not visible or not pending.is_empty(): return
	pending = {"kind":kind,"id":id,"stat":stat,"level":level}
	confirmation.dialog_text = "%s\n消费 %d 永久金币，当前余额 %d。" % [effect,price,Profile.coins]
	confirmation.popup_centered(Vector2i(400,180))
	refresh()

func _confirm() -> void:
	if pending.is_empty() or not visible: return
	var request := pending.duplicate()
	pending.clear()
	if Profile.purchase_upgrade(request.kind,request.id,request.stat,request.level): upgraded.emit()
	status.text = Profile.message
	refresh()
