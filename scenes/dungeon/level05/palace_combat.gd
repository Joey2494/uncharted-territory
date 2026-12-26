extends Node3D
## 每间战斗屋管理自己的名单；封门、复活暂停与王冠机制交给正式关卡宿主。

signal cleared(room: StringName)
signal battle_started(room: StringName)
signal dialogue(speaker: String, line: String)

const Encounter = preload("res://addons/ziyuan_level05/encounter.gd")
const Layout = preload("res://scenes/dungeon/level05/sunken_city_layout.gd")
const ROSTERS := {
	&"B": [
		{"id":"palace_maid","position":Vector3(-1.5,.05,11.5),"hp":13,"damage":2},
		{"id":"headless_guard","position":Vector3(2,.05,8),"hp":4,"damage":1,"support":true},
		{"id":"headless_guard","position":Vector3(-3,.05,6),"hp":4,"damage":1,"support":true},
		{"id":"palace_maid","position":Vector3(5,.05,6),"hp":3,"damage":1,"support":true}],
	&"C": [
		{"id":"headless_guard","position":Vector3(-20,0.05,5.7),"hp":32,"damage":4},
		{"id":"palace_maid","position":Vector3(-25,.05,9),"hp":4,"damage":1,"support":true},
		{"id":"palace_maid","position":Vector3(-18,.05,1.4),"hp":4,"damage":1,"support":true},
		{"id":"headless_guard","position":Vector3(-24,.05,2),"hp":5,"damage":1,"support":true}],
	&"O": [
		{"id":"crown_shadow","position":Vector3(20,0.05,-53),"hp":34,"damage":4},
		{"id":"palace_maid","position":Vector3(22,.05,-47),"hp":4,"damage":1,"support":true},
		{"id":"headless_guard","position":Vector3(17,.05,-55),"hp":5,"damage":1,"support":true},
		{"id":"palace_maid","position":Vector3(19,.05,-44),"hp":4,"damage":1,"support":true}],
	&"K": [
		{"id": "headless_guard", "position": Vector3(-1.8, 0.05, -52.0), "hp": 20, "damage": 3},
		{"id": "crown_shadow", "position": Vector3(0.2, 0.05, -55.25), "hp": 22, "damage": 3},
		{"id":"palace_maid","position":Vector3(4,.05,-57),"hp":4,"damage":1,"support":true},
		{"id":"headless_guard","position":Vector3(-4,.05,-57),"hp":5,"damage":1,"support":true},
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
		encounter.prepare(ROSTERS[id], "l5_" + String(id))
		encounter.encounter_cleared.connect(_on_clear.bind(id))
		encounter.reward_requested.connect(_reward.bind(id))
		encounter.dialogue_requested.connect(func(speaker: String, line: String) -> void: dialogue.emit(speaker, line))
		_encounters[id] = encounter
	boss = _encounters[&"G"].warm(world.player,5)
	boss.set_meta("combat_room_key",_room_key(&"G"))
	boss.ritual = world.ritual
	boss.crown_target = preload("res://scenes/dungeon/level05/crown_target.gd").new()
	boss.crown_target.setup(boss)
	boss._health.unbind_health_source()

func _process(_delta:float) -> void:
	var budget:=3
	for id in [&"B",&"C",&"K",&"O"]:
		var encounter:Encounter=_encounters[id]
		while not encounter.reserves.is_empty():
			var enemy:=encounter.warm(_world.player,5)
			enemy.set_meta("combat_room_key",_room_key(id))
			if encounter.actors.size()==1 and id in [&"C",&"O"]:
				enemy.definition.name="凿井大臣" if id==&"C" else "冠影之主"
				if id==&"C": enemy.scale=Vector3.ONE*1.18
			budget-=1
			if budget==0: return
	set_process(false)

func update(room: StringName, point: Vector2) -> void:
	if pending != &"": return
	if room == &"C" and not _world.ritual.banquet: return
	if active_room != &"" or not _encounters.has(room) or is_clear(room):
		return
	if not _encounters[room].reserves.is_empty(): return
	# 靠近门槛不会触发封锁。完整跨过实体门后，入口才在玩家身后关闭。
	if not Rect2(Layout.ROOMS[room]).grow(-2.15).has_point(point):
		return
	active_room = room
	var encounter: Encounter = _encounters[room]
	for id: StringName in LOCKS[room]:
		_world.gates[id].set_combat_locked(true)
	encounter.activate()
	battle_started.emit(room)
	if room == &"G":
		_world.throne.begin()
	else:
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

func withdraw() -> void:
	if active_room == &"": return
	var encounter: Encounter=_encounters[active_room]
	encounter.withdraw()
	for id: StringName in LOCKS[active_room]:
		_world.gates[id].set_combat_locked(false)
	if active_room==&"G":
		boss.crown_target.disable()
		_world.throne.finish()
	active_room=&""

func _reward(source_id: String, coins: int, room: StringName) -> void:
	if active_room == room:
		_world.player.get_node("ItemInventory").add_gold(coins, source_id)

func _room_key(room: StringName) -> String:
	return "%s:%s" % [get_instance_id(), room]

var after_battle: Callable

func _on_clear(room: StringName) -> void:
	if active_room != room: return
	if room == &"G": _world.throne.finish()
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
