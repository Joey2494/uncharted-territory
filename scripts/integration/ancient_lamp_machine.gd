extends Node3D
## A small bronze mechanism with paired grips and a restrained amber core.
const GRAIN := preload("res://scenes/dungeon/castle_stone_grain.tres")

func _ready() -> void:
	_box("SteppedFoot", Vector3(0, 0.045, 0), Vector3(0.36, 0.09, 0.26), Color("4d493b"))
	_box("BronzeHousing", Vector3(0, 0.20, 0), Vector3(0.27, 0.24, 0.20), Color("685837"))
	_box("CoreRecess", Vector3(0, 0.22, 0.107), Vector3(0.18, 0.15, 0.025), Color("242d2b"))
	var core := _box("AmberCore", Vector3(0, 0.22, 0.126), Vector3(0.09, 0.10, 0.015), Color("bf9654"))
	var glow := core.material_override as StandardMaterial3D
	glow.emission_enabled = true
	glow.emission = Color("d9a653")
	glow.emission_energy_multiplier = 0.28
	_box("CavettoCornice", Vector3(0, 0.35, 0), Vector3(0.35, 0.06, 0.25), Color("877249"))
	_box("Lid", Vector3(0, 0.39, 0), Vector3(0.25, 0.035, 0.18), Color("5c5849"))
	for side: float in [-1, 1]:
		_box("SideGrip", Vector3(side * 0.21, 0.22, 0), Vector3(0.075, 0.13, 0.09), Color("80704b"))
		var grip := Marker3D.new()
		grip.name = "LeftGrip" if side > 0 else "RightGrip"
		grip.position = Vector3(side * 0.21, 0.22, 0)
		add_child(grip)
		for row in 3:
			_box("InlaidMark", Vector3(side * 0.10, 0.15 + row * 0.055, 0.111),
				Vector3(0.035, 0.012, 0.008), Color("9c8959"))
	var light := OmniLight3D.new()
	light.name = "FaintGoldLight"
	light.position = Vector3(0, 0.24, 0.15)
	light.light_color = Color("e5b86e")
	light.light_energy = 0.12
	light.omni_range = 1.0
	add_child(light)

func _box(label_text: String, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label_text
	var shape := BoxMesh.new()
	shape.size = size
	part.mesh = shape
	var surface := StandardMaterial3D.new()
	surface.albedo_color = color
	surface.albedo_texture = GRAIN
	surface.uv1_triplanar = true
	surface.uv1_scale = Vector3.ONE * 2
	surface.roughness = 0.79
	surface.metallic = 0.45
	part.material_override = surface
	add_child(part)
	part.position = at
	return part
