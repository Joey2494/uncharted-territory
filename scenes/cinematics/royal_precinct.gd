extends "res://scenes/dungeon/level04/observatory_castle_art_base.gd"
## Exterior masonry, palace court and spired roofline for the kingdom in its prime.

const FIT := preload("res://scenes/dungeon/castle_stone_finish.gd")
const STANDARD := preload("res://assets/dungeon/almsyone/SM_Banner_Red.glb")
const PORTCULLIS := preload("res://assets/dungeon/almsyone/SM_Portcullis.glb")
const ASHLAR := Color("aea087")
const CARVING := Color("c8b89c")
const BASEMENT := Color("756e60")
const PATINA := Color("4b6865")
const SLATE := Color("566263")
const GLASS := Color("354c4f")

var _kit := FIT.new()
var _masonry: StandardMaterial3D


func _ready() -> void:
	_masonry = surfaces.material("masonry", Color.WHITE).duplicate() as StandardMaterial3D
	_masonry.albedo_color = ASHLAR
	_masonry.normal_scale = 0.28
	_masonry.uv1_triplanar = true
	_masonry.uv1_world_triplanar = true
	_masonry.uv1_scale = Vector3(0.23, 0.33, 0.23)
	_build_courts()
	_build_gatehouse()
	_build_palace()


func _build_courts() -> void:
	var terraces := _scope(self, "TerracedForecourt")
	_masonry_box(terraces, Vector3(0, 1.0, 1.22), Vector3(25.5, 2.05, 17.9))
	_masonry_box(terraces, Vector3(0, 2.29, -2.48), Vector3(22.4, 1.48, 12.2))
	_box(terraces, Vector3(0, 3.10, -2.45), Vector3(22.55, 0.18, 12.4), CARVING)
	for step in 7:
		_box(terraces, Vector3(0, 0.16 + step * 0.29, 13.0 - step * 0.46),
			Vector3(8.6, 0.38, 0.78), CARVING if step % 2 else ASHLAR)
	for side in [-1.0, 1.0]:
		for z in [1.6, 5.45, 8.78]:
			_masonry_box(terraces, Vector3(side * 11.7, 1.25, z), Vector3(1.22, 2.45, 1.23))
			_box(terraces, Vector3(side * 11.7, 2.61, z), Vector3(1.52, 0.25, 1.53), CARVING)
		_box(terraces, Vector3(side * 11.95, 2.41, 4.83), Vector3(0.32, 0.28, 8.75), BRASS, true)
	_batch(terraces)


func _build_gatehouse() -> void:
	var gate := _scope(self, "BronzeGatehouse")
	for side in [-1.0, 1.0]:
		_tower(gate, Vector3(side * 8.4, 2.05, 6.05), 2.14, 6.75, 4.39)
		_masonry_box(gate, Vector3(side * 4.75, 4.12, 7.55), Vector3(3.84, 4.24, 1.68))
		_box(gate, Vector3(side * 4.75, 6.3, 7.5), Vector3(3.9, 0.21, 1.83), BRASS, true)
		_kit.fit(gate, STANDARD, "WovenStandard", Vector3(side * 3.9, 4.92, 8.51), Vector3(0.74, 1.90, 0.29))
		_pilaster(gate, Vector3(side * 2.72, 2.03, 8.23), 3.65, 0.37)
	_lancet(gate, Vector3(0, 2.06, 8.71), 2.45, 3.53, 2.74, false)
	_arch(gate, Vector3(0, 5.59, 8.83), 2.39, 2.73, 0.091, BRASS, true)
	_build_gate_passage(gate)
	# A real open passage below the transverse gallery.
	_masonry_box(gate, Vector3(0, 8.76, 7.62), Vector3(10.8, 1.23, 2.35))
	for index in 9:
		_box(gate, Vector3(-4.73 + index * 1.18, 9.64, 8.61), Vector3(0.65, 0.64, 0.69), CARVING)
	_batch(gate)


func _build_gate_passage(gate: Node3D) -> void:
	var spring := Vector3(0, 5.53, 5.64)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var foot := spring + Vector3.RIGHT * side * 2.31
		var corner := foot + Vector3.DOWN * 3.48
		var floor_center := spring + Vector3.DOWN * 3.48
		for point in [corner, foot, spring, corner, spring, floor_center]:
			surface.set_uv(Vector2(point.x, point.y))
			surface.add_vertex(point)
		for segment in 9:
			var from := _rib_point(foot, spring, segment / 9.0, 2.57)
			var to := _rib_point(foot, spring, (segment + 1.0) / 9.0, 2.57)
			for point in [spring, from, to]:
				surface.set_uv(Vector2(point.x, point.y))
				surface.add_vertex(point)
	surface.generate_normals()
	var shadow := _mesh(gate, surface.commit(), Vector3.ZERO, BASEMENT)
	var recess := StandardMaterial3D.new()
	recess.albedo_color = Color("3c382f")
	recess.cull_mode = BaseMaterial3D.CULL_DISABLED
	recess.roughness = 0.95
	shadow.material_override = recess
	_arch(gate, Vector3(0, 5.49, 6.55), 2.21, 2.44, 0.22, ASHLAR)
	_kit.fit(gate, PORTCULLIS, "RaisedIronGrille", Vector3(0, 6.84, 6.64), Vector3(4.16, 1.28, 0.24))
	for side in [-1.0, 1.0]:
		_box(gate, Vector3(side * 2.13, 2.15, 7.67), Vector3(0.097, 0.045, 3.12), BRASS, true)


func _build_palace() -> void:
	var palace := _scope(self, "HighPalaceAndChapel")
	var plinth := 3.10
	_masonry_box(palace, Vector3(0, plinth + 3.51, -2.86), Vector3(12.4, 7.05, 7.4))
	_box(palace, Vector3(0, 9.82, 0.94), Vector3(12.66, 0.26, 0.46), CARVING)
	_roof(palace, Vector3(0, 10.1, -2.86), 12.9, 8.09, 4.0, SLATE, true)
	for x in [-4.1, 0.0, 4.1]:
		_lancet(palace, Vector3(x, 5.18, 0.90), 0.74, 1.83, 1.36, true)
	for x in [-6.12, -2.07, 2.07, 6.12]:
		_pilaster(palace, Vector3(x, plinth, 0.95), 6.87, 0.37)
	_tower(palace, Vector3(0.45, 8.0, -4.07), 2.31, 6.9, 7.68)
	for side in [-1.0, 1.0]:
		var x: float = side * 8.15
		_masonry_box(palace, Vector3(x, 5.13, 0.06), Vector3(4.3, 4.1, 6.1))
		_roof(palace, Vector3(x, 7.21, 0.06), 4.7, 6.4, 2.05, SLATE, false)
		_lancet(palace, Vector3(x, 3.95, 3.16), 0.80, 1.49, 1.15, true)
		_tower(palace, Vector3(side * 6.78, 3.1, -5.97), 1.47, 8.4, 5.15)
	_batch(palace)


func _tower(parent: Node3D, foot: Vector3, radius: float, height: float, spire: float) -> void:
	_frustum(parent, foot, radius * 1.21, radius, 0.88, 8, BASEMENT)
	var shaft := _frustum(parent, foot + Vector3.UP * 0.70, radius, radius * 0.93, height - 0.70, 8, ASHLAR)
	shaft.material_override = _masonry
	for lift in [height * 0.40, height * 0.75, height - 0.45]:
		_frustum(parent, foot + Vector3.UP * lift, radius * 1.08, radius * 1.08, 0.16, 8, CARVING)
	_frustum(parent, foot + Vector3.UP * (height - 0.23), radius * 1.12, radius * 1.17, 0.50, 8, BRASS, true)
	var eave := foot + Vector3.UP * (height + 0.25)
	_frustum(parent, eave, radius * 1.14, radius * 0.69, spire * 0.30, 8, PATINA)
	_frustum(parent, eave + Vector3.UP * spire * 0.30, radius * 0.69, 0.055, spire * 0.70, 8, PATINA)
	for index in 8:
		var angle := TAU * index / 8.0
		var side := Vector3(cos(angle), 0, sin(angle))
		var knee := eave + side * radius * 0.69 + Vector3.UP * spire * 0.30
		_rod(parent, eave + side * radius * 1.14, knee, 0.039, BRASS)
		_rod(parent, knee, eave + Vector3.UP * spire, 0.029, BRASS)
	_rod(parent, eave + Vector3.UP * (spire - 0.10), eave + Vector3.UP * (spire + 0.91), 0.077, GOLD)
	var crown := SphereMesh.new()
	crown.radius = 0.15
	crown.height = 0.30
	crown.radial_segments = 8
	crown.rings = 4
	_mesh(parent, crown, eave + Vector3.UP * (spire + 0.46), GOLD, true)
	_lancet(parent, foot + Vector3(0, height * 0.56, radius * 0.895), radius * 0.23, 0.92, 0.71, true)


func _roof(parent: Node3D, at: Vector3, width: float, depth: float, rise: float, ink: Color, gilded: bool) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left := Vector3(-width * 0.5, 0, 0)
	var right := Vector3(width * 0.5, 0, 0)
	var apex := Vector3(0, rise, 0)
	var front := Vector3.BACK * depth * 0.5
	var back := -front
	for point in [
		left + front, apex + front, left + back, apex + front, apex + back, left + back,
		apex + front, right + front, apex + back, right + front, right + back, apex + back,
		left + front, right + front, apex + front, right + back, left + back, apex + back
	]:
		surface.set_uv(Vector2(point.x + point.y, point.z) * 0.30)
		surface.add_vertex(point)
	surface.generate_normals()
	var roof := _mesh(parent, surface.commit(), at, ink)
	var slate := roof.material_override.duplicate() as StandardMaterial3D
	slate.cull_mode = BaseMaterial3D.CULL_DISABLED
	roof.material_override = slate
	var trim := GOLD if gilded else BRASS
	_rod(parent, at + apex + front, at + apex + back, 0.095, trim)
	for side in [left, right]:
		_rod(parent, at + side + front, at + apex + front, 0.09, trim)
	for row in 3:
		var y := float(row + 1) / 4.0
		for side in [left, right]:
			var p: Vector3 = side.lerp(apex, y)
			_rod(parent, at + p + front, at + p + back, 0.032, BRASS)


func _lancet(parent: Node3D, foot: Vector3, half_width: float, jamb: float, rise: float, glazed: bool) -> void:
	var spring := foot + Vector3.UP * jamb
	if glazed:
		_box(parent, foot + Vector3.UP * (jamb * 0.5), Vector3(half_width * 1.86, jamb, 0.054), GLASS)
		var glass := PrismMesh.new()
		glass.size = Vector3(half_width * 1.89, rise * 0.93, 0.055)
		_mesh(parent, glass, spring + Vector3.UP * (rise * 0.46), GLASS)
		_box(parent, foot + Vector3(0, jamb * 0.57, 0.055), Vector3(0.071, jamb * 1.2, 0.073), BRASS, true)
		_box(parent, foot + Vector3(0, -0.05, 0.084), Vector3(half_width * 2.28, 0.14, 0.21), CARVING)
	for side in [-1.0, 1.0]:
		_box(parent, foot + Vector3(side * half_width, jamb * 0.5, 0.03),
			Vector3(0.16 if glazed else 0.31, jamb, 0.23), CARVING)
	_arch(parent, spring, half_width, rise, 0.18 if glazed else 0.40, CARVING)


func _arch(parent: Node3D, spring: Vector3, half_width: float, rise: float, trim: float, ink: Color, metal := false) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var inner := spring + Vector3.RIGHT * side * half_width
		var outer := spring + Vector3.RIGHT * side * (half_width + trim)
		for segment in 9:
			var t := float(segment) / 9.0
			var u := float(segment + 1) / 9.0
			var a := _rib_point(inner, spring, t, rise)
			var b := _rib_point(inner, spring, u, rise)
			var c := _rib_point(outer, spring, t, rise + trim)
			var d := _rib_point(outer, spring, u, rise + trim)
			var cap := Vector3.BACK * trim * 0.8
			for p in [a + cap, d + cap, b + cap, a + cap, c + cap, d + cap,
				a, b, b + cap, a, b + cap, a + cap,
				c, d + cap, d, c, c + cap, d + cap]:
				surface.set_uv(Vector2(p.x, p.y) * 0.37)
				surface.add_vertex(p)
	surface.generate_normals()
	var edge := _mesh(parent, surface.commit(), Vector3.ZERO, ink, metal)
	var finish := edge.material_override.duplicate() as StandardMaterial3D
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	edge.material_override = finish


func _pilaster(parent: Node3D, foot: Vector3, height: float, width: float) -> void:
	_box(parent, foot + Vector3.UP * height * 0.50, Vector3(width, height, width), ASHLAR)
	for y in [0.15, height - 0.12]:
		_box(parent, foot + Vector3.UP * y, Vector3(width * 1.55, 0.23, width * 1.55), CARVING)


func _masonry_box(parent: Node3D, at: Vector3, size: Vector3) -> MeshInstance3D:
	var view := _box(parent, at, size, ASHLAR)
	view.material_override = _masonry
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return view


func _frustum(parent: Node3D, foot: Vector3, bottom: float, top: float, height: float, sides: int,
	ink: Color, metal := false) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.bottom_radius = bottom
	shape.top_radius = top
	shape.height = height
	shape.radial_segments = sides
	shape.rings = 0
	var view := _mesh(parent, shape, foot + Vector3.UP * height * 0.5, ink, metal)
	view.rotation.y = PI / 8.0
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return view
