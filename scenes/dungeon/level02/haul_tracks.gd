@tool
extends Node3D
const WORKS = preload("res://scenes/dungeon/level02/mine_workings.gd")

func _ready() -> void:
	for path: MeshInstance3D in get_children():
		if not path.has_node("HaulTrack"):
			WORKS.new().rails(path)
