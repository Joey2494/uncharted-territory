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
	check(root.get_texture().get_image().save_png("res://docs/change/week12-evidence/"+label+".png") == OK,"capture "+label)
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
	host._start_screen.upgrade_requested.emit()
	var ui = host.get_node("MenuNavigation").upgrade_screen
	check(ui.visible and not host._start_screen.visible,"real menu upgrade entry")
	await capture("upgrade-characters")
	ui._request("character","knight","hp",0,"生命 10 → 11",30)
	check(ui.confirmation.visible and P.coins == 1000,"confirmation before charge")
	await capture("upgrade-confirm")
	ui.confirmation.hide()
	ui._confirm()
	check(P.coins == 970 and host._player.hp == 11 and host._hud.hp_text.text.contains("11"),"menu transaction updates HUD")
	ui.tabs.current_tab = 1
	ui.weapon_choice.select(4)
	ui.refresh()
	await capture("upgrade-weapons")
	if "--capture" in OS.get_cmdline_user_args():
		root.size = Vector2i(480,800)
		await capture("upgrade-portrait")
		root.size = Vector2i(1280,720)
	ui.close()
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
		host._start_screen.upgrade_requested.emit()
		check(not host.get_node("MenuNavigation").upgrade_screen.visible and not P.purchase_upgrade("weapon","rune","level",0) and P.coins == before,"run prohibits upgrades")
		print("UPGRADE_CAMPAIGN_OK ",paths[index])
	current_scene.queue_free()
	await frames(2)
	print("UPGRADE_CAMPAIGN: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
