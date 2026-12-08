extends SceneTree
const P = preload("res://scripts/integration/player_profile.gd")
const Progress = preload("res://scripts/integration/campaign_progress.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ",label)
func frames(n := 8) -> void:
	for i in n: await physics_frame
func _initialize() -> void:
	P.override_path = "res://.review/upgrade-campaign.cfg"
	Progress.override_path = "res://.review/upgrade-campaign-progress.cfg"
	run.call_deferred()
func capture(label: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args(): return
	await frames()
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png("res://docs/change/week12-evidence/team-"+label+".png") == OK,"capture "+label)
func run() -> void:
	P.ensure_loaded()
	P.character_upgrades = {}
	P.weapon_upgrades = {}
	P.unlocked.assign(["knight","lan","iron","astra"])
	P.set_selected_character("knight")
	P.set_coins(1000)
	change_scene_to_file("res://Main.tscn")
	await frames(12)
	var host = current_scene
	await capture("upgrade-menu")
	var codex = host.get_node("EnemyCodexController")
	check(codex.open_library(),"Ziyuan real codex opens from merged menu")
	await capture("bestiary")
	codex.close()
	host._start_screen.start_requested.emit()
	var navigation = host.get_node("MenuNavigation")
	var ui = navigation.character_select
	var service = navigation.upgrade_service
	var growth = ui.growth
	await frames()
	ui._jump_to(growth)
	check(ui.visible and not host._start_screen.visible,"real menu upgrade entry")
	check(growth.tabs.get_tab_count() == 2 and growth.buttons.size() == 5,"Tang cards show real attribute and weapon tabs")
	await capture("upgrade-characters")
	check(growth.request_upgrade("attributes","hp"),"real attribute card requests confirmation")
	check(service.confirmation.visible and P.coins == 1000,"confirmation before charge")
	check(not growth.request_upgrade("attributes","hp"),"duplicate click blocked")
	await capture("upgrade-confirm")
	service.confirmation.hide()
	service._confirm()
	await frames()
	check(P.coins == 970 and host._player.hp == 11 and host._hud.hp_text.text.contains("11"),"menu transaction updates HUD")
	check(growth.snapshot.attributes[0].value_text.contains("Lv1"),"real snapshot refreshed")
	growth.tabs.current_tab = 1
	ui._jump_to(growth)
	await capture("upgrade-weapons")
	check(growth.request_upgrade("skills","rune"),"weapon card requests transaction")
	service.confirmation.hide()
	service._confirm()
	await frames()
	check(P.coins == 910 and P.weapon_level("rune") == 1 and P.character_level("knight","hp") == 1,"weapon purchase shares wallet and preserves character ledger")
	check(growth.tabs.current_tab == 1,"wallet refresh preserves weapon tab")
	growth.request_upgrade("skills","rune")
	ui._cycle(1)
	check(service.pending.is_empty() and not service.confirmation.visible and P.coins == 910,"changing character cancels uncommitted confirmation")
	ui._cycle(-1)
	ui._jump_to(growth)
	if "--capture" in OS.get_cmdline_user_args():
		root.size = Vector2i(480,800)
		await capture("upgrade-portrait")
		root.size = Vector2i(1280,720)
	ui.back_requested.emit()
	check(host._start_screen.visible and not P.upgrade_menu_open,"return menu")
	# Full upgrades then launch each actual campaign with a different character.
	P.character_upgrades = P._clean_upgrades({},true)
	P.weapon_upgrades = P._clean_upgrades({},false)
	for id in P.character_upgrades: P.character_upgrades[id] = {"hp":5,"energy":5,"shield":3}
	for id in P.weapon_upgrades: P.weapon_upgrades[id] = {"level":3}
	P.save()
	var paths := ["res://Main.tscn","res://scenes/dungeon/Level02Run.tscn","res://scenes/dungeon/Level03Run.tscn","res://scenes/dungeon/Level04Run.tscn"]
	var ids := ["knight","lan","iron","astra"]
	for index in 4:
		P.set_selected_character(ids[index])
		change_scene_to_file(paths[index])
		await frames(12)
		host = current_scene
		host._on_run_started()
		await frames(2)
		var player = host._player
		var weapons = player.get_node("WeaponLoadout")
		check(player.character_id == ids[index] and player.max_hp == [15,15,17,13][index],"campaign upgraded hp "+ids[index])
		check(player.max_energy == [75,75,65,85][index] and player.max_shield == [5,4,5,4][index],"campaign upgraded resources")
		check(weapons.slots[0].definition.damage == 2 and weapons.slots[1].definition.damage == 3,"both upgraded slots")
		check(weapons.slots[0].ammo == weapons.slots[0].definition.magazine,"starting magazine")
		var before := P.coins
		host._start_screen.start_requested.emit()
		check(not host.get_node("MenuNavigation").character_select.visible and not P.purchase_upgrade("weapon","rune","level",0) and P.coins == before,"run prohibits upgrades")
		print("UPGRADE_CAMPAIGN_OK ",paths[index])
	current_scene.queue_free()
	await frames(2)
	print("UPGRADE_CAMPAIGN: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
