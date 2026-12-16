extends "res://scenes/dungeon/enemy_encounter.gd"

signal shell_broken(at: Vector3)
const Catalog = preload("catalog.gd")
const Field = preload("night_field.gd")
var field: Field
var _waiting_for_lamps := false

func _init() -> void:
	_catalog = Catalog

func _ready() -> void:
	if field == null:
		field = Field.new()
		field.name = "NightField"
		add_child(field)
	field.lamp_changed.connect(_on_lamp_changed)

func _on_lamp_changed(_index: int, _state: int) -> void:
	if _waiting_for_lamps and field.lit_count() == 3:
		set_encounter_active(true)

func _bind_story_event(actor: CharacterBody3D, wave: int) -> void:
	actor.field = field
	field.player = actor._target
	if actor.enemy_id == "light_devourer": field.pools = true
	actor.shell_broken.connect(func(at: Vector3) -> void:
		if wave == _generation: shell_broken.emit(at))

func set_encounter_active(active: bool) -> void:
	_waiting_for_lamps = false
	if active and not _active and field.lit_count() < 3:
		for actor in get_encounter_enemies():
			if actor.is_boss() and not actor._introduced:
				_waiting_for_lamps = true
				actor.hide()
				actor.collision_layer = 0
				field.active = true
				dialogue_requested.emit("小满", "先把三盏灯接通。")
				return
	if active:
		for actor in get_encounter_enemies():
			if actor.is_boss() and not actor._introduced:
				actor.show()
				actor.collision_layer = 4
	field.active = active
	if is_instance_valid(field.veil):
		field.veil.process_mode = PROCESS_MODE_INHERIT if active else PROCESS_MODE_DISABLED
	super.set_encounter_active(active)

func _on_enemy_died(enemy: Node3D, generation: int) -> void:
	if generation == _generation and living_count() == 0: field.stop()
	super._on_enemy_died(enemy,generation)

func clear_encounter() -> void:
	_waiting_for_lamps = false
	super.clear_encounter()
	if is_instance_valid(field): field.reset(null)
