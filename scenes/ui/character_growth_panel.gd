extends VBoxContainer
## Upgrade presentation only. External logic owns eligibility, costs and effects.
const UI := preload("res://scenes/ui/upgrade_palette.gd")
const DATA := preload("res://scenes/ui/character_upgrade_data.gd")
signal upgrade_requested(request_id: String, character_id: String, kind: String, upgrade_id: String, context: Dictionary)
signal request_cancelled(request_id: String)
signal data_rejected(character_id: String, message: String)
var character_id := ""
var snapshot := {}
var request_id := ""
var selected := {}
var buttons: Array[Button] = []
var _cache := {}
var _provider := Callable()
var _handler := Callable()
var _serial := 0
var _completed := {}
var _result_labels := {}
var _content: VBoxContainer
var status: Label
var cancel: Button
var title: Label
var tabs: TabContainer
var attribute_editor: PanelContainer
var _attribute_handler := Callable()

func set_attribute_handler(handler: Callable) -> void:
	_attribute_handler = handler

func _ready() -> void:
	name = "CharacterGrowth"
	add_theme_constant_override("separation",8)
	add_child(HSeparator.new())
	title = UI.label(self,"角色升级",19,UI.EDGE)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation",8)
	add_child(_content)
	status = UI.label(self,"升级信息尚未就绪",13,UI.MUTED)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cancel = UI.button(self,"取消等待")
	cancel.pressed.connect(cancel_pending)
	cancel.hide()

func set_data_provider(provider: Callable) -> void:
	_provider = provider
	if not character_id.is_empty(): show_character(character_id)

func set_upgrade_handler(handler: Callable) -> void:
	_handler = handler

# Compatibility for previously connected adapters.
func set_confirmation_handler(handler: Callable) -> void:
	set_upgrade_handler(handler)

func set_character_data(id: String, data: Dictionary) -> bool:
	if not _valid(data):
		data_rejected.emit(id,"升级数据需要有效经验显示值和唯一的属性/技能项目 id")
		return false
	_cache[id] = data.duplicate(true)
	if id == character_id: _render(data)
	return true

func show_character(id: String) -> void:
	_invalidate()
	character_id = id
	var data: Variant = _provider.call(id) if _provider.is_valid() else _cache.get(id,DATA.empty_snapshot(id))
	if not data is Dictionary or not _valid(data):
		data_rejected.emit(id,"升级数据暂不可用")
		data = DATA.empty_snapshot(id)
	_render(data)

func _valid(data: Dictionary) -> bool:
	for field in ["experience_value","experience_max"]:
		var value: Variant = data.get(field,0)
		if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(value)): return false
	if not data.get("context",{}) is Dictionary: return false
	for kind in ["attributes","skills"]:
		if not data.get(kind,[]) is Array: return false
		var ids := {}
		for item: Variant in data.get(kind,[]):
			if not item is Dictionary or typeof(item.get("id")) not in [TYPE_STRING,TYPE_STRING_NAME] or str(item.id).is_empty() or ids.has(str(item.id)): return false
			ids[str(item.id)] = true
			if not item.get("enabled",false) is bool: return false
	return true

func _render(data: Dictionary) -> void:
	var active_tab := tabs.current_tab if is_instance_valid(tabs) else 0
	var draft := {}
	if is_instance_valid(attribute_editor) and attribute_editor.character_id == character_id \
		and attribute_editor.levels == data.get("context",{}).get("character",{}):
		draft = attribute_editor.draft.duplicate()
	attribute_editor = null
	_invalidate()
	_completed.clear()
	_result_labels.clear()
	selected = {}
	snapshot = data.duplicate(true)
	title.text = str(data.get("title_text","角色升级"))
	if data.get("batch_attributes",false): title.text += " · " + str(data.level_text)
	buttons.clear()
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	var heading := UI.label(_content,str(data.get("level_text","等级 —")),17,UI.BRASS)
	heading.visible = not data.get("batch_attributes",false)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var experience := UI.label(_content,str(data.get("experience_text","经验 — / —")),13,UI.MUTED)
	experience.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var progress := ProgressBar.new()
	progress.show_percentage = false
	progress.max_value = maxf(1,float(data.get("experience_max",1)))
	progress.value = float(data.get("experience_value",0))
	progress.custom_minimum_size.y = 6
	progress.add_theme_stylebox_override("background",UI.box(Color("10191d"),Color("383d37"),0))
	progress.add_theme_stylebox_override("fill",UI.box(UI.BRASS,UI.BRASS,0))
	_content.add_child(progress)
	experience.visible = data.get("show_experience",true)
	progress.visible = experience.visible
	for text in [data.get("growth_text",""),data.get("resource_text","升级资源 —")]:
		var label := UI.label(_content,str(text),13,UI.MUTED)
		label.visible = not data.get("batch_attributes",false)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tabs = null
	if data.get("tabbed",false):
		tabs = TabContainer.new()
		_content.add_child(tabs)
	for kind in ["attributes","skills"]:
		var group_title: String = data.get("group_titles",{}).get(kind,"属性升级" if kind == "attributes" else "技能升级")
		var target: VBoxContainer = _content
		if is_instance_valid(tabs):
			target = VBoxContainer.new()
			target.name = group_title
			target.add_theme_constant_override("separation",8)
			tabs.add_child(target)
		else: UI.label(target,group_title,16,UI.EDGE)
		if data.get(kind,[]).is_empty(): UI.label(target,"暂无升级项目",13,UI.MUTED)
		if kind == "attributes" and data.get("batch_attributes",false):
			attribute_editor = preload("res://scenes/ui/character_attribute_editor.gd").new()
			target.add_child(attribute_editor)
			attribute_editor.setup(character_id,data,_attribute_handler,draft)
		else:
			for item: Dictionary in data.get(kind,[]): _item(kind,item,target)
	if is_instance_valid(tabs): tabs.current_tab = active_tab
	status.text = str(data.get("status_text","选择需要升级的属性或技能"))
	cancel.hide()
	_refresh_buttons()

func _item(kind: String, item: Dictionary, parent: VBoxContainer) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",UI.box(Color("172126"),Color("5d5543"),10))
	parent.add_child(card)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",4)
	card.add_child(content)
	for pair in [[item.get("title",item.id),15,UI.INK],[item.get("value_text","等级 —"),13,UI.BRASS],[item.get("description",""),13,UI.MUTED]]:
		var label := UI.label(content,str(pair[0]),pair[1],pair[2])
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := HBoxContainer.new()
	content.add_child(row)
	var cost := UI.label(row,str(item.get("cost_text","消耗 —")),12,UI.MUTED)
	cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var button := UI.button(row,"升级")
	button.add_theme_font_size_override("font_size",13)
	button.custom_minimum_size.y = 32
	button.set_meta("kind",kind)
	button.set_meta("upgrade_id",str(item.id))
	button.set_meta("allowed",item.get("enabled",false))
	button.tooltip_text = str(item.get("disabled_reason","升级信息尚未就绪")) if not item.get("enabled",false) else ""
	button.pressed.connect(request_upgrade.bind(kind,str(item.id)))
	buttons.append(button)
	var result_label := UI.label(content,"",12,UI.BRASS)
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_label.hide()
	_result_labels[kind+":"+str(item.id)] = result_label

func _refresh_buttons() -> void:
	for button: Button in buttons:
		var key := str(button.get_meta("kind"))+":"+str(button.get_meta("upgrade_id"))
		button.disabled = not button.get_meta("allowed",false) or not request_id.is_empty() or _completed.has(key)
		button.text = "已升级" if _completed.has(key) else "升级中…" if not request_id.is_empty() and selected.get("kind","")+":"+selected.get("id","") == key else "升级"

func request_upgrade(kind: String, id: String) -> bool:
	if kind not in ["attributes","skills"] or not request_id.is_empty() or _completed.has(kind+":"+id): return false
	for item: Dictionary in snapshot.get(kind,[]):
		if str(item.id) != id or not item.get("enabled",false): continue
		selected = {"kind":kind,"id":id}
		_serial += 1
		request_id = "%d:%d" % [get_instance_id(),_serial]
		var token := request_id
		status.text = "正在升级「%s」…" % str(item.get("title",id))
		cancel.show()
		_refresh_buttons()
		upgrade_requested.emit(token,character_id,kind,id,snapshot.get("context",{}).duplicate(true))
		if request_id == token and _handler.is_valid(): _handler.call(token,character_id,kind,id,snapshot.get("context",{}).duplicate(true),_complete.bind(token))
		return true
	return false

func _complete(result: Dictionary, token: String) -> void:
	resolve_request(token,result)

func resolve_request(token: String, result: Dictionary) -> bool:
	if token.is_empty() or token != request_id: return false
	request_id = ""
	if result.get("success",false): _completed[selected.kind+":"+selected.id] = true
	status.text = str(result.get("message","升级完成" if result.get("success",false) else "升级失败，请重试"))
	var feedback: Label = _result_labels[selected.kind+":"+selected.id]
	feedback.text = status.text
	feedback.show()
	cancel.hide()
	_refresh_buttons()
	return true

func _invalidate() -> void:
	var token := request_id
	request_id = ""
	if not token.is_empty(): request_cancelled.emit(token)

func cancel_pending() -> void:
	_invalidate()
	selected = {}
	if is_instance_valid(status):
		status.text = "已取消等待升级结果"
		cancel.hide()
		_refresh_buttons()
