extends "res://scenes/dungeon/enemy_encounter.gd"
## 正式关卡在前置安全房分帧准备完整名单，沿用原来的清场和奖励信号。
const Motion = preload("res://scenes/enemies/enemy_motion.gd")
var reserves: Array = []
var source := ""

func prepare(roster: Array,room_key:String) -> void:
	clear_encounter()
	reserves=roster.duplicate(true)
	source=room_key

func warm(player:Node3D,chapter:int) -> CharacterBody3D:
	var entry:Dictionary=reserves.pop_front()
	var unit:CharacterBody3D=_catalog.create(entry.id,player)
	var slot:=actors.size()
	var wave:=_generation
	unit.health_override=Motion.level_hp(entry.hp,chapter) if entry.get("support",false) else entry.hp
	unit.damage_override=entry.damage
	unit.reward_source_id="%s:%d"%[source,slot]
	unit.position=to_local(entry.position)
	unit.set_meta("home",unit.position)
	unit.hide()
	add_child(unit)
	actors.append(unit)
	# 增援不重复发原房间金币，首领、精英、原守卫各自只结算一次。
	if not entry.get("support",false):
		unit.reward_requested.connect(func(id:String,coins:int):
			if wave==_generation: reward_requested.emit(id,coins))
	unit.definition.reaction+=.48*slot
	unit.enemy_died.connect(_on_enemy_died.bind(wave))
	unit.dialogue_requested.connect(func(speaker:String,line:String):
		if wave==_generation: dialogue_requested.emit(speaker,line))
	_bind_story_event(unit,wave)
	enemy_spawned.emit(unit)
	return unit

func living_count() -> int:
	return super()+reserves.size()

func activate() -> void:
	if not reserves.is_empty(): return
	for unit in get_encounter_enemies(): unit.show()
	set_encounter_active(true)

func withdraw() -> void:
	set_encounter_active(false)
	for unit in get_encounter_enemies():
		unit.position=unit.get_meta("home",unit.position)
		unit.hide()
