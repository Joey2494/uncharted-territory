extends Node3D
## Room adapter: no permanent wallet writes, level unlocking, or campaign ownership.
signal enemy_spawned(enemy: Node3D)
signal enemy_died(enemy: Node3D)
signal reward_requested(source_id: String, coins: int)
signal encounter_cleared
signal dialogue_requested(speaker: String, text: String)
signal crown_shattered(at: Vector3)
const Catalog = preload("catalog.gd")
var actors: Array[Node3D] = []
var _generation := 0
var _active := false
var _cleared := false

func spawn_roster(player: Node3D, roster: Array, source_id: String) -> bool:
	if not is_instance_valid(player) or not player.has_method("take_damage") or not player.has_method("is_dead") or roster.is_empty() or source_id.is_empty(): return false
	for slot in roster:
		if not slot is Dictionary or not Catalog.ENEMIES.has(slot.get("id", "")) or not slot.get("position") is Vector3: return false
	clear_encounter()
	var generation := _generation
	for i in roster.size():
		var slot: Dictionary = roster[i]
		var actor := Catalog.create(slot.id, player)
		actor.health_override = slot.get("hp", 0)
		actor.damage_override = slot.get("damage", 0)
		actor.reward_source_id = "%s:%d" % [source_id, i]
		add_child(actor)
		actor.global_position = slot.position
		actors.append(actor)
		actor.reward_requested.connect(func(id: String, coins: int) -> void:
			if generation == _generation: reward_requested.emit(id, coins))
		actor.enemy_died.connect(_on_enemy_died.bind(generation))
		actor.dialogue_requested.connect(func(speaker: String, text: String) -> void:
			if generation == _generation: dialogue_requested.emit(speaker, text))
		actor.crown_shattered.connect(func(at: Vector3) -> void:
			if generation == _generation: crown_shattered.emit(at))
		enemy_spawned.emit(actor)
	return true

func spawn_for_room(room: Node3D, player: Node3D, ids: Array[String], source_id: String) -> bool:
	if not is_instance_valid(room) or not room.has_method("get_enemy_spawn_points"): return false
	var points: Array = room.get_enemy_spawn_points()
	if points.size() < ids.size(): return false
	var roster: Array = []
	for i in ids.size():
		if not points[i] is Marker3D: return false
		roster.append({"id": ids[i], "position": points[i].global_position})
	return spawn_roster(player, roster, source_id)

func set_encounter_active(active: bool) -> void:
	_active = active
	for actor in actors:
		if is_instance_valid(actor) and not actor.is_dead(): actor.set_encounter_active(active)

func get_encounter_enemies() -> Array[Node3D]:
	var living: Array[Node3D] = []
	for actor: Variant in actors:
		# 死亡动作完成后会释放单位。先验证引用，再读取敌人状态。
		if is_instance_valid(actor) and not actor.is_dead():
			living.append(actor)
	return living

func living_count() -> int: return get_encounter_enemies().size()

func _on_enemy_died(enemy: Node3D, generation: int) -> void:
	if generation != _generation: return
	enemy_died.emit(enemy)
	if _active and not _cleared and living_count() == 0:
		_cleared = true
		encounter_cleared.emit()

func clear_encounter() -> void:
	_generation += 1
	_active = false
	_cleared = false
	for actor in actors:
		if is_instance_valid(actor):
			actor.set_encounter_active(false)
			actor.queue_free()
	actors.clear()
