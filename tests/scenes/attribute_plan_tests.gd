extends SceneTree
const PROFILE = preload("res://scripts/integration/player_profile.gd")
const PROGRESS = preload("res://scripts/integration/campaign_progress.gd")
const CHARACTERS = preload("res://scenes/player/character_catalog.gd")
var checks := 0
var failures := 0
var host: Node
var page: Control
func _initialize() -> void: run.call_deferred()
func frames(n := 5) -> void:
	for i in n: await physics_frame
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ",label)
func editor() -> PanelContainer: return page.growth.attribute_editor
func capture(label: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args(): return
	page._jump_to(page.growth)
	await frames(5)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/attribute-plan-"+label+".png")
func run() -> void:
	var token := str(Time.get_ticks_usec())
	PROFILE.override_path = "user://attribute-plan-"+token+".cfg"
	PROGRESS.override_path = "user://attribute-progress-"+token+".cfg"
	PROFILE.set_coins(500)
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	change_scene_to_file("res://Main.tscn")
	await frames(12)
	host = current_scene
	page = host.get_node("MenuNavigation").character_select
	page.show_selection("knight")
	await frames()
	check(editor()!=null and editor().rows.size()==4,"four real attribute rows")
	check(not page.growth.snapshot.show_experience and page.growth.snapshot.level_text=="角色等级  Lv.1","level shown and experience removed")
	check(page.wallet_amount.text=="500","top-right wallet shows saved number beside coin icon")
	var before := FileAccess.get_sha256(PROFILE.override_path)
	var actor: Node = page.get_node("%PreviewStage")._avatar
	for stat: String in ["hp","attack","shield","energy"]: editor().rows[stat].plus.pressed.emit()
	check(editor().total_cost()==165,"basket sums all four attribute costs")
	check(editor().rows.hp.value.text=="10 → 11" and editor().rows.attack.value.text=="+0% → +10%","live before/after values")
	editor().rows.hp.minus.pressed.emit()
	check(editor().total_cost()==135 and editor().draft.hp==0,"minus cancels only pending selection")
	editor().rows.hp.plus.pressed.emit()
	check(FileAccess.get_sha256(PROFILE.override_path)==before and PROFILE.coins==500,"draft does not change wallet or save")
	await capture("basket")
	editor().confirm.pressed.emit()
	await frames(8)
	check(PROFILE.coins==335 and page.wallet_amount.text=="335","single confirmation deducts complete basket and refreshes wallet")
	for stat: String in ["hp","attack","shield","energy"]: check(PROFILE.character_level("knight",stat)==1,"persisted purchased "+stat)
	check(page.growth.snapshot.level_text=="角色等级  Lv.5","level reflects actual owned upgrades")
	check(editor().total_cost()==0 and editor().confirm.disabled,"success resets basket and blocks duplicate confirmation")
	check(page.get_node("%PreviewStage")._avatar==actor,"purchase preserves animated actor")
	var total_damage := 0
	for i in 10: total_damage += host._player.get_attack_damage(1)
	check(total_damage==11,"一级攻击加成分摊到十次基础伤害，共十一点")
	var disk := ConfigFile.new()
	check(disk.load(PROFILE.override_path)==OK and disk.get_value("profile","coins")==335,"wallet saved")
	check(disk.get_value("profile","upgrades").character.knight.attack==1,"attack level saved in existing upgrade schema")
	check(not PROFILE.purchase_attribute_plan("knight",{"hp":1},{"hp":0}) and PROFILE.coins==335,"stale repeated confirmation rejected")
	check(not PROFILE.purchase_attribute_plan("knight",{"hp":999},{"hp":1}),"invalid over-cap plan rejected")
	PROFILE.set_coins(1)
	await frames(6)
	editor().adjust("hp",1)
	check(editor().confirm.disabled and "金币不足" in editor().notice.text,"insufficient wallet disables confirmation and explains shortage")
	before = FileAccess.get_sha256(PROFILE.override_path)
	editor().confirm.pressed.emit()
	check(PROFILE.coins==1 and FileAccess.get_sha256(PROFILE.override_path)==before,"disabled confirmation cannot spend or modify save")
	check(not PROFILE.purchase_attribute_plan("knight",{"hp":1},{"hp":1}) and PROFILE.coins==1
		and FileAccess.get_sha256(PROFILE.override_path)==before,"backend independently rejects insufficient gold")
	await capture("insufficient")
	PROFILE.set_coins(500)
	await frames(6)
	check(editor().draft.hp==1 and not editor().confirm.disabled and page.wallet_amount.text=="500","external wallet event preserves draft and updates affordability")
	page.show_selection("lan")
	await frames()
	check(editor().total_cost()==0 and editor().confirm.disabled and "解锁" in editor().notice.text,"switching role clears basket and locks unowned upgrades")
	page.show_selection("knight")
	await frames()
	var plan := {"hp":1}
	var levels := {"hp":1}
	PROFILE.upgrade_menu_open = false
	check(not PROFILE.purchase_attribute_plan("knight",plan,levels),"transaction unavailable outside menu")
	PROFILE.upgrade_menu_open = true
	var valid_path: String = PROFILE.override_path
	var gold_before: int = PROFILE.coins
	var upgrades_before: Dictionary = PROFILE.character_upgrades.duplicate(true)
	PROFILE.override_path = "user://missing-parent-"+token+"/profile.cfg"
	PROFILE._loaded_path = PROFILE.override_path
	check(not PROFILE.purchase_attribute_plan("knight",plan,levels),"failed save rejects transaction")
	check(PROFILE.coins==gold_before and PROFILE.character_upgrades==upgrades_before,"failed save rolls back gold and all attributes")
	PROFILE.override_path = valid_path
	PROFILE._loaded_path = ""
	PROFILE.ensure_loaded()
	check(PROFILE.coins==500 and PROFILE.character_level("knight","attack")==1,"profile reload retains upgrades and wallet")
	for dimensions in [Vector2i(1280,720),Vector2i(720,720),Vector2i(480,800)]:
		root.size = dimensions
		await frames(8)
		page._jump_to(page.growth)
		await frames()
		var bounds := page.get_global_rect()
		check(bounds.encloses(page.wallet.get_global_rect()),"wallet fits "+str(dimensions))
		check(editor().size.x <= page.get_node("%InfoScroll").size.x+1,"attribute editor fits scroll width "+str(dimensions))
		var visible_area: Rect2 = page.get_node("%InfoScroll").get_global_rect()
		check(visible_area.encloses(editor().confirm.get_global_rect()) and visible_area.encloses(editor().rows.hp.plus.get_global_rect()),"four attributes and confirmation visible together "+str(dimensions))
		await capture("%dx%d" % [dimensions.x,dimensions.y])
	# Old saves without attack start at zero and retain unrelated fields.
	var legacy := ConfigFile.new()
	legacy.set_value("profile","upgrade_version",1)
	legacy.set_value("profile","coins",99)
	legacy.set_value("profile","upgrades",{"character":{"knight":{"hp":2,"energy":1,"shield":1}}})
	legacy.set_value("metadata","kept","legacy")
	PROFILE.override_path = "user://attribute-legacy-"+token+".cfg"
	legacy.save(PROFILE.override_path)
	before = FileAccess.get_sha256(PROFILE.override_path)
	PROFILE.ensure_loaded()
	check(PROFILE.character_level("knight","attack")==0 and PROFILE.character_level("knight","hp")==2,"legacy upgrade levels migrate without fabricated attack")
	check(FileAccess.get_sha256(PROFILE.override_path)==before,"reading legacy profile does not rewrite it")
	PROFILE.upgrade_menu_open = true
	check(PROFILE.purchase_attribute_plan("knight",{"attack":1},{"attack":0}),"legacy profile can purchase new attack")
	legacy.load(PROFILE.override_path)
	check(legacy.get_value("metadata","kept")=="legacy","transaction preserves unrelated legacy fields")
	PROFILE.set_coins(2000)
	await frames()
	PROFILE.upgrade_menu_open = true
	check(PROFILE.purchase_attribute_plan("knight",{"hp":3},{"hp":2}),"multi-level plan reaches cap using each tier price")
	check(PROFILE.coins==1675 and PROFILE.character_level("knight","hp")==5,"multi-level price is 70+105+150 and level stops at cap")
	check(not PROFILE.purchase_attribute_plan("knight",{"hp":1},{"hp":5}),"maxed attribute cannot be purchased again")
	await frames()
	check(editor().rows.hp.plus.disabled,"maxed row disables plus in refreshed UI")
	current_scene.queue_free()
	await frames()
	await root.get_node("MusicManager").stop_music_and_drain()
	print("ATTRIBUTE_PLAN_RESULT %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
