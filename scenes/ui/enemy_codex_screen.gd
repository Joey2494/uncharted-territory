extends "res://scenes/ui/bestiary_screen.gd"
## Real encounter records rendered through the accepted card-collection artwork.
signal next_discovery_requested
signal retry_save_requested
const Catalog := preload("res://data/enemy_codex.gd")
var known: Array[String] = []
var encounter_mode := false
var _snapshots: Dictionary = {}
var _next: Button
var _retry: Button
var _notice: Label

func _ready() -> void:
	# The base screen's sample entries are replaced before any gameplay presentation.
	entries = []
	super._ready()
	var header: Node = back_button.get_parent()
	_next = _button(header,"继续战斗")
	_next.pressed.connect(func() -> void: next_discovery_requested.emit())
	_retry = _button(header,"重试保存")
	_retry.pressed.connect(func() -> void: retry_save_requested.emit())
	_notice = _label(header,"",14,GOLD)
	_next.hide()
	_retry.hide()
	detail_back.pressed.connect(func() -> void:
		if encounter_mode: next_discovery_requested.emit())
	hide()

func present(discovered: Array[String], id: String, fresh: bool, remaining: int, unsaved: bool, snapshots: Dictionary) -> void:
	known = discovered.duplicate()
	encounter_mode = fresh
	_snapshots = snapshots.duplicate(true)
	var records: Array[Dictionary] = []
	for species in Catalog.IDS:
		var data := Catalog.entry(species)
		var numbers: Dictionary = _snapshots.get(species,data.stats)
		var category := "首领 Boss" if species in ["gatekeeper","scorpion","sand_king","witch"] else ("精英敌人" if species in ["brood_spider","tomb_sword","chain_jailer"] else "普通敌人")
		records.append({"id":species,"model_key":"campaign:"+species,"name":data.name,
			"category":category,"state":1 if species in known else 0,
			"habitat":"第%d关" % data.level,"lore":data.lore,
			"attributes":{"生命":str(numbers.hp),"伤害":str(numbers.damage),"移速":str(numbers.speed)},
			"attacks":data.skills,"weakness":data.tips})
	detail_back.text = ("下一位新敌人" if remaining > 0 else "继续战斗") if fresh else "返回卡册  ·  Esc"
	if fresh: selected_category = "全部"
	set_entries(records)
	summary.text = "已遭遇 %02d / %02d · 实际战斗记录" % [known.size(),Catalog.IDS.size()]
	_next.visible = fresh
	_next.text = "下一位新敌人（%d）" % remaining if remaining > 0 else "继续战斗"
	_retry.visible = unsaved
	_notice.text = "发现新敌人" if fresh else ""
	back_button.text = "稍后阅读" if fresh else "返回  ·  Esc"
	if fresh:
		show()
		select_enemy(id)
	else:
		show_bestiary()

func select_enemy(id: String) -> void:
	select_entry(id)

func _show_record(record: Dictionary) -> void:
	super._show_record(record)
	if int(record.get("state",0)) > 0:
		detail_weakness.text = str(record.get("weakness","尚无记述。"))

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_B or event.keycode == KEY_B):
		get_viewport().set_input_as_handled()
		back_requested.emit()
		return
	super._input(event)
