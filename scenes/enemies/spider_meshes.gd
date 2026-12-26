@static_unload
extends RefCounted
## 在关节自己的坐标系里合批。躯干保留原始材质和发光眼，八条腿独立摆动。
## 只处理战斗实例。场景和图鉴仍保留全部可编辑零件。
static var _cache: Dictionary = {}
static var _leg_finish: StandardMaterial3D

static func prepare(kind: int, body: Node3D, legs: Array[Node3D]) -> void:
	_merge(kind, body, false)
	for leg in legs: _merge(kind, leg, true)

static func _merge(kind: int, joint: Node3D, limb: bool) -> void:
	var key := "%d/%s" % [kind, joint.name]
	var parts := joint.find_children("*", "MeshInstance3D", false, false)
	if parts.size() < 2: return
	if not _cache.has(key):
		_cache[key] = _bake(parts, limb)
	var combined := MeshInstance3D.new()
	combined.name = "ShellBatch"
	combined.mesh = _cache[key]
	combined.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	joint.add_child(combined)
	for piece in parts: piece.free()

static func _bake(parts: Array[Node], limb: bool) -> ArrayMesh:
	if not _leg_finish:
		_leg_finish = StandardMaterial3D.new()
		_leg_finish.vertex_color_use_as_albedo = true
		_leg_finish.vertex_color_is_srgb = true
		_leg_finish.roughness = 0.55
		_leg_finish.metallic = 0.28
		_leg_finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	var groups := {}
	var elements := {}
	var offsets := {}
	var colors := PackedColorArray()
	for piece: MeshInstance3D in parts:
		var original := piece.get_active_material(0) as StandardMaterial3D
		var finish := _leg_finish if limb else original
		if not groups.has(finish):
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[finish] = tool
			elements[finish] = PackedInt32Array()
			offsets[finish] = 0
		var source := piece.mesh
		# The original shell and leg segments use triangle soup. Spherical
		# joints use indices. A mixed SurfaceTool otherwise renders only the
		# indexed pieces, leaving disconnected knees suspended in midair.
		var data := source.surface_get_arrays(0)
		var count: int = data[Mesh.ARRAY_VERTEX].size()
		var indices: PackedInt32Array = elements[finish]
		var base: int = offsets[finish]
		if data[Mesh.ARRAY_INDEX] == null or data[Mesh.ARRAY_INDEX].is_empty():
			for i in count: indices.append(base + i)
		else:
			for i in data[Mesh.ARRAY_INDEX]: indices.append(base + i)
		elements[finish] = indices
		offsets[finish] = base + count
		if limb:
			var section := PackedColorArray()
			section.resize(count)
			section.fill(original.albedo_color)
			colors.append_array(section)
		groups[finish].append_from(source, 0, piece.transform)
	var mesh := ArrayMesh.new()
	for finish in groups:
		var arrays: Array = groups[finish].commit_to_arrays()
		arrays[Mesh.ARRAY_INDEX] = elements[finish]
		if limb: arrays[Mesh.ARRAY_COLOR] = colors
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, finish)
	return mesh
