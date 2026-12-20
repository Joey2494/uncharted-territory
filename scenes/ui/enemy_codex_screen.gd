extends "res://scenes/ui/bestiary_screen.gd"
## Defeated enemies rendered through the accepted card-collection artwork.
signal retry_save_requested
const Catalog := preload("res://data/enemy_codex.gd")
var known: Array[String] = []
var _snapshots: Dictionary = {}
var _retry: Button
var _notice: Label

func _ready() -> void:
	# The base screen's sample entries are replaced before any gameplay presentation.
	entries = []
	super._ready()
	var header: Node = back_button.get_parent()
	_retry = _button(header,"重试保存")
	_retry.pressed.connect(func() -> void: retry_save_requested.emit())
	_notice = _label(header,"",14,GOLD)
	_retry.hide()
	hide()

func present(discovered: Array[String], id: String, unsaved: bool, snapshots: Dictionary) -> void:
	known = discovered.duplicate()
	_snapshots = snapshots.duplicate(true)
	var records: Array[Dictionary] = []
	for species in Catalog.IDS:
		var data := Catalog.entry(species)
		var numbers: Dictionary = _snapshots.get(species,data.stats)
		var category := "首领 Boss" if species in ["gatekeeper","scorpion","sand_king","witch","lightless_king","night_furnace","hui"] else ("精英敌人" if species in ["brood_spider","tomb_sword","chain_jailer","crown_shadow","charred_knight","shadow_elder"] else "普通敌人")
		records.append({"id":species,"model_key":"campaign:"+species if species in known else "","name":data.name,
			"category":category,"state":2 if species in known else 0,
			"habitat":"第%d关" % data.level,"lore":data.lore,
			"attributes":{"生命":str(numbers.hp),"伤害":str(numbers.damage),"移速":str(numbers.speed)},
			"attacks":data.skills,"weakness":data.tips})
	detail_back.text = "返回卡册  ·  Esc"
	selected_id = id
	set_entries(records)
	_retry.visible = unsaved
	_notice.text = "图鉴尚未保存" if unsaved else ""
	back_button.text = "返回  ·  Esc"
	show_bestiary()

func _rebuild_cards() -> void:
	super._rebuild_cards()
	summary.text = "已击败 %02d / %02d · 击败后解锁图鉴" % [known.size(),Catalog.IDS.size()]
	for id in cards:
		if id not in known: cards[id].state_label.text = "? 未击败"

func select_enemy(id: String) -> void:
	if not id in _visible_ids: select_category("全部")
	select_entry(id)

func _show_record(record: Dictionary) -> void:
	super._show_record(record)
	if int(record.get("state",0)) > 0:
		detail_weakness.text = str(record.get("weakness","尚无记述。"))
	else:
		state_label.text = "? 未击败"
		model_caption.text = "击败后解锁形态"
		detail_lore.text = "击败这种敌人后，解锁名称、背景与战斗记录。"
		detail_attacks.text = "击败后解封。"

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_B or event.keycode == KEY_B):
		get_viewport().set_input_as_handled()
		back_requested.emit()
		return
	super._input(event)
