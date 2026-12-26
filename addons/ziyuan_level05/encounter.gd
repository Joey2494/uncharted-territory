extends "res://scenes/dungeon/depths/late_encounter.gd"

signal crown_shattered(at: Vector3)
const Catalog = preload("catalog.gd")

func _init() -> void:
	_catalog = Catalog

func _bind_story_event(actor: CharacterBody3D, wave: int) -> void:
	actor.crown_shattered.connect(func(at: Vector3) -> void:
		if wave == _generation: crown_shattered.emit(at))
