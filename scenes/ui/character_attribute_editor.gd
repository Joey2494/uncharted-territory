extends PanelContainer
## A draft basket; only the profile transaction may change owned attributes.
const UI = preload("res://scenes/ui/upgrade_palette.gd")
const ICONS := {"hp":"heart","attack":"weapon_equipped","shield":"guard_rune","energy":"energy"}
var character_id := ""
var levels: Dictionary = {}
var draft: Dictionary = {}
var data: Dictionary = {}
var handler := Callable()
var rows: Dictionary = {}
var total_label: Label
var balance_label: Label
var notice: Label
var confirm: Button
var _busy := false

func setup(id: String, snapshot: Dictionary, callback: Callable, previous: Dictionary = {}) -> void:
	character_id = id
	data = snapshot.duplicate(true)
	levels = data.context.character.duplicate()
	handler = callback
	draft = previous.duplicate()
	add_theme_stylebox_override("panel",UI.box(Color("171511"),Color("8b7247"),8))
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",4)
	add_child(content)
	for item: Dictionary in data.attributes:
		var stat: String = item.id
		draft[stat] = clampi(int(draft.get(stat,0)),0,item.costs.size()-int(item.level))
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation",0)
		content.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",6)
		card.add_child(row)
		var icon := TextureRect.new()
		icon.texture = load("res://assets/ui/"+ICONS[stat]+".svg")
		icon.custom_minimum_size = Vector2(18,18)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.modulate = UI.EDGE
		row.add_child(icon)
		var title := UI.label(row,"防御" if stat == "shield" else item.title,13,UI.INK)
		title.tooltip_text = "提升护盾上限" if stat == "shield" else item.title
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var value := UI.label(row,"",13,UI.BRASS)
		var minus := _step_button(row,"−")
		var plus := _step_button(row,"+")
		minus.pressed.connect(adjust.bind(stat,-1))
		plus.pressed.connect(adjust.bind(stat,1))
		var fee := UI.label(card,"",11,UI.MUTED)
		fee.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rows[stat] = {"item":item,"value":value,"minus":minus,"plus":plus,"fee":fee}
		var divider := ColorRect.new()
		divider.custom_minimum_size.y = 1
		divider.color = Color("514632")
		divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(divider)
	total_label = UI.label(content,"",16,UI.EDGE)
	balance_label = UI.label(content,"",13,UI.MUTED)
	notice = UI.label(content,"",13,UI.MUTED)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm = UI.button(content,"确认升级",true)
	confirm.custom_minimum_size.y = 36
	confirm.add_theme_stylebox_override("normal",UI.box(Color("9c7739"),Color("e0bd77"),10))
	for state: String in ["normal","hover","pressed","disabled","focus"]:
		var style: StyleBox = confirm.get_theme_stylebox(state).duplicate()
		style.set_content_margin_all(6)
		confirm.add_theme_stylebox_override(state,style)
	confirm.pressed.connect(submit)
	_refresh()

func _step_button(parent: Node, text: String) -> Button:
	var button := UI.button(parent,text)
	button.custom_minimum_size = Vector2(26,26)
	button.add_theme_font_size_override("font_size",16)
	for state: String in ["normal","hover","pressed","disabled"]:
		button.add_theme_stylebox_override(state,UI.box(Color("242018"),UI.BRASS if state != "disabled" else Color("4a4439"),4))
	return button

func cost_for(stat: String) -> int:
	var row: Dictionary = rows[stat]
	var item: Dictionary = row.item
	var result := 0
	for index in range(int(item.level),int(item.level)+int(draft[stat])):
		result += item.costs[index]
	return result

func total_cost() -> int:
	var total := 0
	for stat: String in rows: total += cost_for(stat)
	return total

func adjust(stat: String, delta: int) -> void:
	if _busy or not data.owned or not rows.has(stat): return
	var item: Dictionary = rows[stat].item
	draft[stat] = clampi(int(draft[stat])+delta,0,item.costs.size()-int(item.level))
	_refresh()

func _refresh() -> void:
	var price := total_cost()
	var points := 0
	for stat: String in rows:
		var row: Dictionary = rows[stat]
		var item: Dictionary = row.item
		var count: int = draft[stat]
		points += count
		var before: int = item.current
		var after: int = before + count * int(item.gain)
		if stat == "attack":
			var percent := int(item.level) * 10
			row.value.text = "+%d%% → +%d%%" % [percent,percent+count*10] if count > 0 else "+%d%%" % percent
			row.value.tooltip_text = "累计伤害加成，与武器合计最高 +30%"
		else:
			row.value.text = "%d → %d" % [before,after] if count > 0 else str(before)
		row.value.add_theme_color_override("font_color",Color("a0c77f") if count > 0 else UI.BRASS)
		row.minus.disabled = count == 0 or _busy
		row.plus.disabled = int(item.level)+count >= item.costs.size() or not data.owned or _busy
		var next := "已达上限" if int(item.level)+count == item.costs.size() else "下一级 %d 金" % item.costs[int(item.level)+count]
		row.fee.text = "%s · 已选 %d 级 / %d 金" % [next,count,cost_for(stat)]
	var level := 1
	for value: int in levels.values(): level += value
	total_label.text = "总费用  %d 金币" % price
	balance_label.text = "升级后 Lv.%d · 金币 %d → %d" % [level+points,data.coins,int(data.coins)-price] if price <= int(data.coins) else "持有 %d 金币" % data.coins
	confirm.disabled = _busy or price == 0 or price > int(data.coins) or not data.owned or not handler.is_valid()
	if not data.owned: notice.text = "请先解锁该角色"
	elif price > int(data.coins): notice.text = "金币不足，还差 %d 金币" % (price-int(data.coins))
	elif price == 0: notice.text = "加减预选，确认后扣费并保存。"
	else: notice.text = "减号仅撤销本次待购项。"
	notice.add_theme_color_override("font_color",Color("db8c78") if price > int(data.coins) else UI.MUTED)

func submit() -> void:
	if confirm.disabled or _busy: return
	_busy = true
	_refresh()
	handler.call(character_id,draft.duplicate(),levels.duplicate(),_completed)

func _completed(result: Dictionary) -> void:
	_busy = false
	_refresh()
	notice.text = result.get("message","升级失败，请重试")
	if result.get("success",false):
		confirm.disabled = true
		confirm.text = "升级成功"
