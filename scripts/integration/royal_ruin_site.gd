extends "res://scripts/integration/adventure_site.gd"
## Four props share the existing reading, range, occlusion and collision contract.

const GRAIN := preload("res://scenes/dungeon/castle_stone_grain.tres")
const STONE := Color("343937")
const TRIM := Color("5d5a4c")
const GOLD := Color("827044")
const PAPER := Color("ad956c")
const INK := Color("453b2c")
const PROMPTS := {
	"castle_board": "[E] 查看告示",
	"courtyard": "[E] 查看记录",
	"castle_cliff": "[E] 检查灯龛",
	"castle_exit": "[E] 查看禁令",
}

func get_interaction_prompt() -> String:
	return PROMPTS[record_id]

func _build_model() -> void:
	match record_id:
		"castle_board": _mobilization_order()
		"courtyard": _guard_ledger()
		"castle_cliff": _empty_lamp_shrine()
		"castle_exit": _north_gate_edict()
	for piece: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var surface := piece.material_override as StandardMaterial3D
		surface.albedo_texture = GRAIN
		surface.uv1_triplanar = true
		surface.uv1_scale = Vector3.ONE * 2.3
		surface.roughness = 0.92

func _mobilization_order() -> void:
	_box("NoticeBase", Vector3(0, 0.07, 0), Vector3(0.64, 0.14, 0.32), STONE)
	_box("WeatheredPost", Vector3(0, 0.47, -0.08), Vector3(0.15, 0.82, 0.13), Color("3b3027"))
	var backing := _box("RoyalNoticeBacking", Vector3(0, 0.85, 0), Vector3(0.66, 0.53, 0.06), Color("463a2c"))
	var parchment := _box("OldParchment", Vector3(0, -0.01, 0.04), Vector3(0.57, 0.45, 0.012), PAPER, backing)
	parchment.rotation.z = -0.025
	_box("CurledTop", Vector3(0, 0.21, 0.012), Vector3(0.57, 0.025, 0.023), PAPER.darkened(0.12), parchment)
	for line in 6:
		_box("FadedOrderLine", Vector3(-0.035, 0.125 - line * 0.044, 0.012),
			Vector3(0.40 - (line % 3) * 0.055, 0.009, 0.006), INK, parchment)
	var seal := _disc("RoyalWaxSeal", parchment, Vector3(0.18, -0.15, 0.02), 0.053, 0.016, Color("67372d"))
	seal.rotation.x = PI * 0.5
	_royal_crest(parchment, Vector3(0.18, -0.15, 0.031), 0.19)
	for x: float in [-0.24, 0.24]:
		_box("IronPin", Vector3(x, 0.20, 0.02), Vector3(0.025, 0.025, 0.015), TRIM, parchment)

func _guard_ledger() -> void:
	_box("DutyDeskTop", Vector3(0, 0.72, 0), Vector3(0.68, 0.075, 0.33), Color("493d30"))
	for x: float in [-0.25, 0.25]:
		for z: float in [-0.10, 0.10]:
			_box("DutyDeskLeg", Vector3(x, 0.35, z), Vector3(0.075, 0.70, 0.075), Color("352d25"))
	var book := _box("LedgerLeatherCover", Vector3(0, 0.775, 0), Vector3(0.55, 0.035, 0.29), Color("40382a"))
	for side: float in [-1.0, 1.0]:
		var page := _box("LedgerPages", Vector3(side * 0.132, 0.025, 0), Vector3(0.25, 0.028, 0.26), PAPER, book)
		page.rotation.z = side * -0.07
		for row in 6:
			_box("GuardRosterEntry", Vector3(0, 0.016, -0.10 + row * 0.038), Vector3(0.18, 0.003, 0.008), INK, page)
	_box("LedgerBinding", Vector3(0, 0.026, 0), Vector3(0.018, 0.039, 0.29), Color("69523b"), book)
	_box("FadedBookmark", Vector3(0.08, 0.044, 0.11), Vector3(0.028, 0.007, 0.14), Color("653b32"), book)
	_royal_crest(self, Vector3(0, 0.64, 0.172), 0.36)

func _empty_lamp_shrine() -> void:
	_box("ShrineFoot", Vector3(0, 0.09, 0), Vector3(0.68, 0.18, 0.33), STONE)
	_box("ShrinePlinth", Vector3(0, 0.39, 0), Vector3(0.39, 0.49, 0.28), STONE)
	_box("CarvedCornice", Vector3(0, 0.65, 0), Vector3(0.62, 0.10, 0.32), TRIM)
	_royal_crest(self, Vector3(0, 0.44, 0.151), 0.60)
	var basin := TorusMesh.new()
	basin.inner_radius = 0.19
	basin.outer_radius = 0.30
	basin.rings = 24
	basin.ring_segments = 8
	var rim := _piece("EmptyStoneLampBasin", basin, self, Vector3(0, 0.76, 0), STONE)
	rim.scale.z = 0.50
	var ashes := _disc("ColdAshBed", self, Vector3(0, 0.725, 0), 0.20, 0.014, Color("494843"))
	ashes.scale.z = 0.5
	var socket := TorusMesh.new()
	socket.inner_radius = 0.048
	socket.outer_radius = 0.078
	socket.rings = 16
	socket.ring_segments = 6
	_piece("VacantWickSocket", socket, self, Vector3(0, 0.75, 0), Color("514c3d"))
	_disc("EmptySocketRecess", self, Vector3(0, 0.737, 0), 0.048, 0.01, Color("1c211f"))
	for i in 9:
		var angle := i * 2.4
		var ash := _box("AshFragment", Vector3(cos(angle) * 0.125, 0.741, sin(angle) * 0.062),
			Vector3(0.028, 0.012, 0.018), Color("65635a"))
		ash.rotation.y = angle
	var warmth := OmniLight3D.new()
	warmth.name = "ResidualWarmth"
	warmth.position = Vector3(0, 0.82, 0)
	warmth.light_color = Color("bf7f48")
	warmth.light_energy = 0.065
	warmth.omni_range = 0.75
	add_child(warmth)

func _north_gate_edict() -> void:
	_box("EdictFoot", Vector3(0, 0.08, 0), Vector3(0.64, 0.16, 0.32), STONE)
	_box("StoneEdict", Vector3(0, 0.57, 0), Vector3(0.59, 0.91, 0.19), STONE)
	_box("EdictCap", Vector3(0, 1.04, 0), Vector3(0.64, 0.09, 0.25), TRIM)
	_royal_crest(self, Vector3(0, 0.83, 0.11), 0.88)
	for row in 4:
		_box("IncisedProhibition", Vector3(-0.015, 0.60 - row * 0.105, 0.098),
			Vector3(0.37 - (row % 2) * 0.045, 0.017, 0.009), Color("9a9279"))
	for side: float in [-1, 1]:
		_box("OxidizedBorder", Vector3(side * 0.25, 0.59, 0.105), Vector3(0.014, 0.78, 0.016), GOLD.darkened(0.18))

func _royal_crest(parent: Node3D, at: Vector3, factor: float) -> void:
	var crest := Node3D.new()
	crest.name = "RoyalCrest"
	parent.add_child(crest)
	crest.position = at
	crest.scale = Vector3.ONE * factor
	var shield := _box("Shield", Vector3(0, -0.03, 0), Vector3(0.14, 0.14, 0.018), GOLD, crest)
	shield.rotation.z = PI * 0.25
	_box("CrownBand", Vector3(0, 0.085, 0.012), Vector3(0.22, 0.035, 0.025), GOLD, crest)
	for spike in 3:
		var tip := _box("CrownPoint", Vector3((spike - 1) * 0.075, 0.125, 0.012),
			Vector3(0.036, 0.065 if spike == 1 else 0.045, 0.025), GOLD, crest)
		tip.rotation.z = (spike - 1) * -0.20

func _disc(label_text: String, parent: Node3D, at: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	cylinder.radial_segments = 24
	return _piece(label_text, cylinder, parent, at, color)

func _piece(label_text: String, shape: Mesh, parent: Node3D, at: Vector3, color: Color) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = label_text
	piece.mesh = shape
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	piece.material_override = material
	parent.add_child(piece)
	piece.position = at
	return piece
