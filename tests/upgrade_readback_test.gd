extends SceneTree
const P = preload("res://scripts/integration/player_profile.gd")
func _initialize() -> void:
	P.override_path = "res://.review/upgrade-readback.cfg"
	P.ensure_loaded()
	if not P.discovered_enemies.has(P.EnemyCodex.IDS[0]) or P.inventory.get(8) != 1:
		print("UPGRADE_READBACK: FAIL codex or revival card lost")
		quit(1)
		return
	var ok: bool = P.coins == 93150 and P.character_level("knight","hp") == 5 and P.character_level("astra","shield") == 3 and P.weapon_level("fire") == 3 and P.weapon_level("rune") == 3 and P.owns("lan") and P.inventory.get(0) == 2
	print("UPGRADE_READBACK: ","PASS" if ok else "FAIL", " coins=",P.coins)
	quit(0 if ok else 1)
