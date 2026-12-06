extends "res://scenes/player/Player.gd"
## Local combat fixture only; character progression and campaign stats stay unchanged.
func _ready() -> void:
	super._ready()
	max_hp = 30
	hp = max_hp
	max_shield = 0
	shield = 0
