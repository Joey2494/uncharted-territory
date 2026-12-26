extends "res://scenes/dungeon/components/combat_room_encounter.gd"
## 字远的敌人还具有显式唤醒开关；与共享封场生命周期一起启停。
func try_activate() -> bool:
	var activated := super.try_activate()
	if activated and _active and not _completed and not _stopped:
		for enemy in _enemy_modes:
			if is_instance_valid(enemy) and not enemy.is_dead():
				enemy.set_encounter_active(true)
	return activated

func suspend_battle() -> void:
	if not _active or _completed or _stopped: return
	_active = false
	for enemy in get_encounter_enemies():
		enemy.set_encounter_active(false)
		enemy.velocity = Vector3.ZERO
		enemy.position = enemy.get_meta("workshop_spawn")
	for gate in _gates: gate.set_combat_locked(false)

func stop() -> void:
	for enemy in _enemy_modes:
		if is_instance_valid(enemy) and not enemy.is_dead():
			enemy.set_encounter_active(false)
	super.stop()

func _release_gates() -> void:
	super._release_gates()
	if _room_id == &"G" and not _stopped:
		get_parent().devices.battle_read = true
