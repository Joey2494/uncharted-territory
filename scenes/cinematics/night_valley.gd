extends Node3D
## A distant kingdom arranged from the campaign's existing stone kit.

const FIT := preload("res://scenes/dungeon/castle_stone_finish.gd")
const RUBBLE := preload("res://assets/dungeon/almsyone/SM_Rubble.glb")
const FLOOR := preload("res://assets/dungeon/almsyone/SM_Floor_Stone.glb")
const PORTCULLIS := preload("res://assets/dungeon/almsyone/SM_Portcullis.glb")
const GRAIN := preload("res://scenes/dungeon/castle_stone_grain.tres")
const WINDOW_TINT := Color("ffc171")
const VALLEY_Y := -13.6

var _kit := FIT.new()
var _stone_materials: Dictionary[Material, BaseMaterial3D] = {}
var _windows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
var _window_materials: Array[StandardMaterial3D] = []


func _ready() -> void:
	_kit.visuals.stone_brightness = 0.49
	_build_landscape()
	_build_kingdom()
	_mount_windows()


func dim(lantern: float, time: float) -> void:
	for zone in _window_materials.size():
		var nightfall := smoothstep(4.6 + zone * 0.81, 7.65 + zone * 0.64, time)
		var brightness := (1.0 - nightfall) * lerpf(0.78, 1.0, clampf(lantern, 0.0, 1.0))
		var material := _window_materials[zone]
		material.albedo_color = Color("181716").lerp(WINDOW_TINT * 0.78, brightness)
		material.emission_energy_multiplier = 1.45 * brightness


func _build_landscape() -> void:
	var rocks := Node3D.new()
	rocks.name = "MountainRidges"
	add_child(rocks)
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color("343d47")
	rock.albedo_texture = GRAIN
	rock.uv1_triplanar = true
	rock.uv1_world_triplanar = true
	rock.uv1_scale = Vector3.ONE * 0.085
	rock.roughness = 0.97
	var foothills := _kit.box(rocks, "ContinuousFoothills", Vector3(16, -31.0, -34),
		Vector3(245.0, 15.5, 220.0), Color("303943"))
	foothills.material_override = rock
	for ridge in [
		[Vector3(-4, -13.2, 1), Vector3(26, 26, 23), 0.16, 0.08],
		[Vector3(5, -12.8, -4), Vector3(24, 25, 23), 0.83, -0.06],
		[Vector3(-12, -13.0, -10), Vector3(24, 25, 26), 0.80, 0.06],
		[Vector3(-25, -15.8, -17), Vector3(29, 23, 24), 0.21, -0.23],
		[Vector3(-52, -15, -78), Vector3(61, 38, 45), 0.10, -0.29],
		[Vector3(-29, -17, -69), Vector3(53, 34, 36), 0.65, 0.35],
		[Vector3(-10, -16, -85), Vector3(57, 42, 48), 0.38, -0.28],
		[Vector3(16, -17, -78), Vector3(51, 31, 36), 0.70, 0.31],
		[Vector3(39, -19, -71), Vector3(65, 31, 36), -0.73, 0.45],
		[Vector3(58, -15, -82), Vector3(64, 38, 43), 0.50, -0.32],
		[Vector3(86, -18, -61), Vector3(69, 33, 39), -0.33, 0.24]
	]:
		var slope := Node3D.new()
		slope.position = ridge[0]
		slope.rotation.z = ridge[3]
		rocks.add_child(slope)
		var ridge_model := _kit.fit(slope, RUBBLE, "RockRidge", Vector3.ZERO, ridge[1], ridge[2])
		for surface: MeshInstance3D in ridge_model.find_children("*", "MeshInstance3D", true, false):
			surface.material_override = rock
	var hill := CylinderMesh.new()
	hill.top_radius = 11.7
	hill.bottom_radius = 12.35
	hill.height = 2.5
	hill.radial_segments = 16
	var pedestal := MeshInstance3D.new()
	pedestal.name = "SummitFooting"
	pedestal.mesh = hill
	pedestal.position.y = -1.31
	pedestal.material_override = rock
	add_child(pedestal)
	var summit := Node3D.new()
	summit.name = "SummitMasonry"
	add_child(summit)
	for block in 20:
		var angle := TAU * block / 20.0
		var edge := Vector3(cos(angle), 0, sin(angle))
		var buttress := Node3D.new()
		buttress.position = edge * 11.25 + Vector3.DOWN * 0.9
		buttress.rotation.y = PI * 0.5 - angle
		summit.add_child(buttress)
		_kit.fit(buttress, FIT.WALL, "TerraceAshlar", Vector3.ZERO, Vector3(3.68, 1.78, 0.75))
	for row in range(-3, 4):
		for column in range(-3, 4):
			var tile := Vector3(column * 2.95, -0.10, row * 2.95)
			if tile.length() < 9.6:
				_kit.fit(summit, FLOOR, "SummitPaving", tile, Vector3(2.95, 0.18, 2.95))
	var valley := _kit.box(self, "ValleyFloor", Vector3(43, VALLEY_Y - 2.0, -12), Vector3(68, 4, 62), Color("2d3439"))
	valley.material_override = rock


func _build_kingdom() -> void:
	var kingdom := Node3D.new()
	kingdom.name = "Kingdom"
	add_child(kingdom)
	for row in 4:
		for column in range(6 - int(row == 3)):
			var variation := float((row * 11 + column * 7) % 11) / 11.0
			var x := 16.75 + column * 4.48 + sin(row * 2.07 + column) * 1.11
			var z := -1.75 - row * 5.8 + cos(column * 2.1) * 1.15
			_building(kingdom, Vector3(x, VALLEY_Y, z), Vector3(2.3 + variation * 1.9, 2.4 + variation * 2.6, 3.2), row % 3)
	var keep := Vector3(29.0, VALLEY_Y + 0.25, -23.5)
	_kit.fit(kingdom, FIT.WALL, "KeepCurtain", keep + Vector3(0, 2.05, 3.5), Vector3(12.0, 4.1, 1.8))
	_kit.fit(kingdom, PORTCULLIS, "KeepEntrance", keep + Vector3(0, 1.86, 4.46), Vector3(3.3, 3.72, 0.42))
	for side in [-1.0, 1.0]:
		_kit.fit(kingdom, FIT.PILLAR, "KeepButtress", keep + Vector3(side * 2.36, 2.0, 4.45), Vector3(0.91, 4.0, 1.05))
	_building(kingdom, keep, Vector3(7.6, 7.2, 6.7), 2)
	_building(kingdom, keep + Vector3(-4.15, 0, 2.8), Vector3(2.95, 8.2, 2.7), 2)
	_building(kingdom, keep + Vector3(4.4, 0, 2.7), Vector3(3.0, 9.8, 3.0), 2)
	_building(kingdom, keep + Vector3(0.15, 1.7, -4.9), Vector3(3.1, 10.5, 3.95), 2)
	_apply_stone_finish(kingdom)
	_apply_stone_finish(get_node("SummitMasonry"))


func _apply_stone_finish(group: Node3D) -> void:
	for surface: MeshInstance3D in group.find_children("*", "MeshInstance3D", true, false):
		var source := surface.get_active_material(0) as BaseMaterial3D
		if source == null or not source.resource_name.begins_with("M_Stone"):
			continue
		if not _stone_materials.has(source):
			var stone := source.duplicate() as BaseMaterial3D
			stone.roughness = maxf(stone.roughness, 0.86)
			if stone.albedo_texture == null:
				stone.albedo_texture = GRAIN
				stone.uv1_triplanar = true
				stone.uv1_world_triplanar = true
				stone.uv1_scale = Vector3.ONE * 0.34
			_stone_materials[source] = stone
		surface.material_override = _stone_materials[source]


func _building(parent: Node3D, origin: Vector3, dimensions: Vector3, zone: int) -> void:
	var halfway := dimensions * Vector3(0, 0.5, 0)
	_kit.fit(parent, FIT.WALL, "StoneFront", origin + halfway, dimensions)
	var roof_rise := minf(dimensions.x * 0.44, dimensions.y * 0.30)
	for side in [-1.0, 1.0]:
		var roof := Node3D.new()
		parent.add_child(roof)
		roof.position = origin + Vector3(side * dimensions.x * 0.25, dimensions.y + roof_rise * 0.50, 0)
		roof.rotation.z = -side * atan2(roof_rise, dimensions.x * 0.5)
		var slope := Vector2(dimensions.x * 0.5, roof_rise).length()
		_kit.fit(roof, FLOOR, "RoofTile", Vector3.ZERO, Vector3(slope + 0.18, 0.21, dimensions.z * 1.08))
	for window in [-0.27, 0.0, 0.27]:
		_windows[zone].append(origin + Vector3(dimensions.x * window, dimensions.y * 0.64, dimensions.z * 0.506))
		if dimensions.y > 5.5:
			_windows[zone].append(origin + Vector3(dimensions.x * window, dimensions.y * 0.84, dimensions.z * 0.506))


func _mount_windows() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.21, 0.53)
	for zone in _windows.size():
		var windows := MultiMesh.new()
		windows.transform_format = MultiMesh.TRANSFORM_3D
		windows.mesh = quad
		windows.instance_count = _windows[zone].size()
		for index in windows.instance_count:
			windows.set_instance_transform(index, Transform3D(Basis.IDENTITY, _windows[zone][index]))
		var view := MultiMeshInstance3D.new()
		view.name = "KingdomWindows%d" % zone
		view.multimesh = windows
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.emission_enabled = true
		material.emission = WINDOW_TINT
		view.material_override = material
		_window_materials.append(material)
		add_child(view)
