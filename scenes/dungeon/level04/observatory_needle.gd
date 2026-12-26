extends Node3D
## J 台的供光演出。保留原升降台边界和通关信号，灯芯继续锁在镜阵。

signal folded

var is_folding := false
var is_folded := false
var _shutter: Node3D
var _lamp: OmniLight3D
var _core_material: StandardMaterial3D
var _motion: Tween
var _keeper := preload("res://addons/ziyuan_level04/witch_model.gd").new()

func build(layout: Node3D, console: Node3D) -> void:
	position = layout.room_center("J") + Vector3(0, 0, -1.8)
	for side: float in [-1.0, 1.0]:
		layout.block(self, Vector3(side * 0.76, 0.055, -0.22), Vector3(0.09, 0.06, 2.7), Color("#ae9463"))
	layout.block(self, Vector3(0, 1.25, -2.55), Vector3(3.5, 1.7, 0.2), Color("#665640"))
	var core: MeshInstance3D = layout.block(self, Vector3(0, 1.38, -2.38), Vector3(1.05, 1.12, 0.18), Color("#916439"), true)
	_core_material = core.material_override as StandardMaterial3D
	_core_material = _core_material.duplicate()
	core.material_override = _core_material
	_core_material.emission = Color("#ffd173")
	_core_material.emission_energy_multiplier = 0.1
	_shutter = layout.block(self, Vector3(0, 1.39, -2.23), Vector3(1.20, 1.22, 0.10), Color("#494138"))
	layout.block(console, Vector3(0, 0.74, 0), Vector3(0.30, 0.20, 0.32), Color("#ffcb71"), true)
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(0, 1.65, -1.9)
	_lamp.light_color = Color("#ffcb71")
	_lamp.light_energy = 0.0
	_lamp.omni_range = 10.0
	add_child(_lamp)
	# 与主穹顶、夜心共用同一套黎的服饰、描边和待机动作。
	_keeper.name = "Keeper"
	_keeper.position = Vector3(2.72,0.02,-1.35)
	_keeper.rotation.y = 2.03
	_keeper.scale = Vector3.ONE * 0.68
	add_child(_keeper)

func _process(delta: float) -> void:
	if _keeper.is_visible_in_tree() and get_parent().current_room == "J":
		_keeper.pose(0,0.0,0.0,delta)

func fold() -> void:
	if is_folded:
		return
	if is_folding:
		_finish()
		return
	is_folding = true
	_motion = create_tween().set_trans(Tween.TRANS_SINE)
	_motion.tween_property(_shutter, "position:y", 2.62, 0.52)
	_motion.tween_property(_lamp, "light_energy", 2.6, 0.82)
	_motion.parallel().tween_property(_core_material, "emission_energy_multiplier", 2.4, 0.82)
	_motion.tween_interval(0.28)
	_motion.tween_callback(_finish)

func _finish() -> void:
	if is_folded:
		return
	is_folded = true
	is_folding = false
	if _motion:
		_motion.kill()
	_shutter.position.y = 2.62
	_lamp.light_energy = 2.6
	_core_material.emission_energy_multiplier = 2.4
	folded.emit()
