extends RefCounted
## 南西、北东为一组闸，南东、北西为另一组。只在固定站台换向。

const Layout = preload("res://scenes/dungeon/level05/sunken_city_layout.gd")
const OPEN_TRACK := Color("#d9bd6a")
const CLOSED_TRACK := Color("#4b5854")

var reversed := false
var drained := false
var _gates: Dictionary
var _tracks := {}
var _water: MeshInstance3D

func build(architecture: Node3D, gates: Dictionary) -> void:
	_gates = gates
	_water = Layout.block(architecture, Vector3(0, -0.39, -34.5),
		Vector3(9.65, 0.08, 4.85), Color("#294e52"))
	for id: StringName in Layout.SLUICE_PASSAGES:
		var rect := Rect2(Layout.SLUICE_PASSAGES[id])
		var center := rect.get_center()
		var strips: Array[MeshInstance3D] = []
		for offset in [-0.82, 0.82]:
			strips.append(Layout.block(architecture, Vector3(center.x, 0.035, center.y + offset),
				Vector3(rect.size.x + 1.4, 0.04, 0.13), CLOSED_TRACK))
		_tracks[id] = strips
	_refresh_tracks()

func swap_tracks() -> bool:
	if drained: return false
	reversed = not reversed
	_update_gates()
	return true

func drain() -> bool:
	## 换向后东台可从南面抵达，但北面的回水管在该档被截断。
	if drained or reversed: return false
	drained = true
	_update_gates()
	_gates[&"MK"].open_gate()
	var tween := _water.create_tween()
	tween.tween_property(_water, "position:y", -0.9, 0.85)
	tween.tween_callback(_water.hide)
	return true

func _route_open(id: StringName) -> bool:
	return drained or (bool(Layout.GATES[id][3]) != reversed)

func _update_gates() -> void:
	for id: StringName in _tracks:
		var gate: StaticBody3D = _gates[id]
		var passing := _route_open(id)
		if passing: gate.open_gate()
		gate.set_combat_locked(not passing)
	_refresh_tracks()

func _refresh_tracks() -> void:
	for id: StringName in _tracks:
		var passing := _route_open(id)
		for strip: MeshInstance3D in _tracks[id]:
			var material := strip.material_override as StandardMaterial3D
			material.albedo_color = OPEN_TRACK if passing else CLOSED_TRACK
			material.emission_enabled = passing
			material.emission = OPEN_TRACK
