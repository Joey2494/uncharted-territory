extends Node3D
## 每间战斗屋管理自己的名单；封门、复活暂停与王冠机制交给正式关卡宿主。

signal cleared(room: StringName)
signal battle_started(room: StringName)
signal dialogue(speaker: String, line: String)

const Encounter = preload("res://addons/ziyuan_level05/encounter.gd")
const Layout = preload("res://scenes/dungeon/level05/sunken_city_layout.gd")
const ROSTERS := {
	&"B": [{"id": "palace_maid", "position": Vector3(-1.5, 0.05, 11.5), "hp": 13, "damage": 2}],
	&"C": [{"id":"headless_guard","position":Vector3(-20,0.05,5.7),"hp":32,"damage":4}],
	&"O": [{"id":"crown_shadow","position":Vector3(20,0.05,-53),"hp":34,"damage":4}],
	&"K": [
		{"id": "headless_guard", "position": Vector3(-1.8, 0.05, -52.0), "hp": 20, "damage": 3},
		{"id": "crown_shadow", "position": Vector3(0.2, 0.05, -55.25), "hp": 22, "damage": 3},
	],
	&"G": [{"id": "lightless_king", "position": Vector3(0, 0.05, -94.8), "hp": 76, "damage": 3}],
}
const LOCKS := {
	&"B": [&"AB", &"BC", &"BE"],
	&"C": [&"BC", &"CI"],
	&"K": [&"MK", &"KN", &"KL", &"KO"],
	&"O": [&"KO"],
	&"G": [&"NG", &"GH"],
}
var active_room: StringName
var boss: CharacterBody3D
var _cleared := {}
var pending: StringName
var _encounters := {}
var _world: Node3D

func setup(world: Node3D) -> void:
	_world = world
	for id: StringName in ROSTERS:
		var encounter := Encounter.new()
		encounter.name = id
		add_child(encounter)
		if not encounter.spawn_roster(world.player, ROSTERS[id], "l5_" + String(id)):
			push_error("王城战斗名单无效 " + String(id))
			continue
		for enemy in encounter.actors:
			enemy.set_meta("combat_room_key", _room_key(id))
			if id == &"C":
				enemy.definition.name = "凿井大臣"
				enemy.scale = Vector3.ONE * 1.18
			if id == &"O": enemy.definition.name = "冠影之主"
			# 模型可预载，但进房以前不会在镜头中漏出血条或参与伤害。
			enemy.hide()
		encounter.encounter_cleared.connect(_on_clear.bind(id))
		encounter.reward_requested.connect(_reward.bind(id))
		encounter.dialogue_requested.connect(func(speaker: String, line: String) -> void: dialogue.emit(speaker, line))
		_encounters[id] = encounter
	boss = _encounters[&"G"].actors[0]
	boss.ritual = world.ritual
	boss.damage_multiplier = func() -> int: return 2 if _world.throne_lamps_lit() else 1

func update(room: StringName, point: Vector2) -> void:
	if pending != &"": return
	if room == &"C" and not _world.ritual.banquet: return
	if active_room != &"" or not _encounters.has(room) or is_clear(room):
		return
	# 靠近门槛不会触发封锁。完整跨过实体门后，入口才在玩家身后关闭。
	if not Rect2(Layout.ROOMS[room]).grow(-2.15).has_point(point):
		return
	active_room = room
	var encounter: Encounter = _encounters[room]
	for id: StringName in LOCKS[room]:
		_world.gates[id].set_combat_locked(true)
	for enemy in encounter.actors: enemy.show()
	encounter.set_encounter_active(true)
	battle_started.emit(room)
	if room != &"G":
		_world.progression_feedback.emit("清除%s守卫。%s" % [Layout.NAMES[room], "借副灯逼退冠影，再绕祭案迎战。" if room == &"K" else "利用倒塌的陈设拆开它们的阵形。"])

func is_clear(room: StringName) -> bool:
	return _cleared.has(room)

func remaining(room: StringName) -> int:
	return _encounters[room].living_count() if _encounters.has(room) else 0

func get_encounter_enemies() -> Array[Node3D]:
	if not _encounters.has(active_room): return []
	return _encounters[active_room].get_encounter_enemies()

func stop() -> void:
	for encounter: Encounter in _encounters.values():
		encounter.set_encounter_active(false)
	active_room = &""

func _reward(source_id: String, coins: int, room: StringName) -> void:
	if active_room == room:
		_world.player.get_node("ItemInventory").add_gold(coins, source_id)

func _room_key(room: StringName) -> String:
	return "%s:%s" % [get_instance_id(), room]

var after_battle: Callable

func _on_clear(room: StringName) -> void:
	if active_room != room: return
	pending = room
	active_room = &""
	_world.player.get_node("CharacterAbility").complete_combat_room(_room_key(room))
	if after_battle.is_valid():
		after_battle.call(String(room), _release_room.bind(room))
	else:
		_release_room(room)

func _release_room(room: StringName) -> void:
	pending = &""
	_cleared[room] = true
	for id: StringName in LOCKS[room]:
		_world.gates[id].set_combat_locked(false)
	cleared.emit(room)
