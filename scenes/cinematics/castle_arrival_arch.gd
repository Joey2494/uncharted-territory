extends Node3D
## The upper nave is inside the cinematic view only, above the roofless gameplay layout.

const STONE := preload("res://scenes/dungeon/castle_stone_finish.gd")
const GRAIN := preload("res://scenes/dungeon/castle_stone_grain.tres")
const ARCH_TONES := [Color("393d40"), Color("444549"), Color("373b3e")]
var _stone := STONE.new()


func _ready() -> void:
	for row in range(7):
		var y := 3.34 + 0.68 * row
		_stone.courses(self, Vector3(0, y, -0.22), Vector3(20.0, 0.665, 0.58), "UpperCourse%d_" % row)
	for side in [-1.0, 1.0]:
		_stone.fit(self, STONE.PILLAR, "ArchPier", Vector3(side * 2.81, 1.48, 0.58), Vector3(0.78, 2.96, 0.92))
		var spring := acos(1.15 / 3.85)
		for segment in range(8):
			var start := _arch_point(side, spring * segment / 8.0)
			var finish := _arch_point(side, spring * (segment + 1) / 8.0)
			var chord := finish - start
			var center := (start + finish) * 0.5
			var ashlar := _stone.box(self, "Voussoir", center, Vector3(chord.length() + 0.029, 0.42, 0.65), ARCH_TONES[segment % ARCH_TONES.size()])
			ashlar.rotation.z = atan2(chord.y, chord.x)
			var moulding := _stone.box(self, "RecessedTrim", center + Vector3(0, 0, 0.35), Vector3(chord.length() + 0.02, 0.075, 0.075), Color("6d5940"))
			moulding.rotation.z = ashlar.rotation.z
	_stone.box(self, "Keystone", Vector3(0, 5.04, 0.62), Vector3(0.48, 0.64, 0.78), Color("484746"))
	for piece in get_children():
		if piece is MeshInstance3D:
			var material := piece.get_active_material(0) as StandardMaterial3D
			material.albedo_texture = GRAIN
			material.uv1_triplanar = true
			material.uv1_world_triplanar = true
			material.uv1_scale = Vector3.ONE * 0.52

	_stone.box(self, "LanternNiche", Vector3(0, 3.92, 0.19), Vector3(0.74, 1.24, 0.21), Color("1d2022"))
	var glass := _stone.box(self, "AmberSlit", Vector3(0, 3.92, 0.315), Vector3(0.29, 0.92, 0.032), Color("e3ac68"))
	var material := glass.get_active_material(0) as StandardMaterial3D
	material.emission_enabled = true
	material.emission = Color("e79b48")
	material.emission_energy_multiplier = 0.56
	_stone.box(self, "BronzeMullion", Vector3(0, 3.92, 0.35), Vector3(0.041, 0.94, 0.045), Color("584631"))


func _arch_point(side: float, angle: float) -> Vector3:
	return Vector3(side * (3.85 * cos(angle) - 1.15), 2.31 + 2.92 * sin(angle), 0.56)
