extends Node3D
signal light_changed(charge: float)
const Art = preload("art.gd")
@export_range(0, 1, 0.05) var charge := 1.0
var _flame: MeshInstance3D
var _light: OmniLight3D

func _ready() -> void:
	add_to_group("l5_lights")
	var gold := Art.material(Color("927847"), true)
	Art.rod(self, Vector3.ZERO, Vector3.UP * 1.5, 0.09, gold)
	Art.box(self, Vector3.UP * 0.08, Vector3(0.7, 0.16, 0.7), gold)
	Art.box(self, Vector3.UP * 1.55, Vector3(0.6, 0.09, 0.6), gold)
	Art.box(self, Vector3.UP * 2.15, Vector3(0.65, 0.11, 0.65), gold)
	for x in [-0.23, 0.23]:
		for z in [-0.23, 0.23]:
			Art.rod(self, Vector3(x, 1.6, z), Vector3(x, 2.1, z), 0.025, gold)
	_flame = Art.ellipsoid(self, Vector3.UP * 1.8, Vector3(0.19, 0.4, 0.19), Art.material(Color("ffe3a3"), false, true))
	_light = OmniLight3D.new()
	_light.position.y = 1.85
	_light.light_color = Color("ffe1a0")
	_light.omni_range = 4.5
	add_child(_light)
	_refresh()

func is_lit() -> bool: return charge > 0.01

func drain_light(amount: float) -> void:
	if not can_process() or amount <= 0: return
	charge = maxf(0, charge - amount)
	_refresh()
	light_changed.emit(charge)

func rekindle() -> bool:
	if not can_process() or charge >= 1: return false
	charge = 1
	_refresh()
	light_changed.emit(charge)
	return true

func _refresh() -> void:
	if _flame != null: _flame.visible = is_lit()
	if _light != null: _light.light_energy = charge * 0.95
