extends "res://scenes/dungeon/level04/observatory_art_base.gd"
## Shared materials for twelve rooms and sixteen corridors.
## No wall extensions, new geometry or changes to existing visibility/physics.
const PLAN := preload("res://scenes/dungeon/level04/observatory_plan.gd")
const SURFACES := preload("res://scenes/dungeon/level04/observatory_sample_materials.gd")
var surfaces := SURFACES.new()
var scopes := {}
var portals: Array[Dictionary] = []
var _camera: Camera3D
var _protected_materials: Array[Material] = []

func apply(level: Node3D) -> void:
	if level.has_node("UnifiedRuinsArt"): return
	name = "UnifiedRuinsArt"
	level.add_child(self)
	_camera = level.get_node("Camera3D")
	var darkroom: Node3D = level.layout.get_node("L/NightDarkroomArt")
	_protected_materials.append(darkroom._status)
	for indicator: Dictionary in level.layout.get_node("G/MailMaintenanceArt").indicators:
		_protected_materials.append(indicator.material)
	_reskin_details(level.layout)
	# Art fitted to authoritative controls uses the same finish, while live
	# clue shaders, lamps and owned status materials remain untouched.
	for path: String in ["Stations","Puzzles","Combat"]:
		_reskin_details(level.get_node(path))
	for id: String in PLAN.CENTERS:
		var room: Node3D = level.layout.get_node(id)
		_scope(room)
		_boundaries(room)
		for link: String in PLAN.LINKS:
			if not link.contains(id): continue
			var path := PLAN.bridge_path(id,link.replace(id,""))
			var at := path[0]-Vector2(PLAN.CENTERS[id])
			var outward := path[0].direction_to(path[1])
			var axis := Vector2(-outward.y,outward.x)
			# Audit metadata only; no new lintels, jambs or corner posts.
			portals.append({"room":id,"link":link,"at":at,"axis":axis,"width":level.layout.HALF_BRIDGE*2})
	for link: String in PLAN.LINKS:
		var bridge: Node3D = level.layout.get_node(link)
		_scope(bridge)
		_boundaries(bridge)

func _scope(branch: Node3D) -> Node3D:
	var node := Node3D.new()
	node.name = str(branch.name)
	add_child(node)
	node.global_transform = branch.global_transform
	scopes[str(branch.name)] = node
	return node

func _boundaries(branch: Node3D) -> void:
	for body in branch.get_children():
		if not body is StaticBody3D or not body.has_node("Surface"): continue
		var shape := body.get_child(0) as CollisionShape3D
		if shape == null or not shape.shape is BoxShape3D: continue
		var size: Vector3 = shape.shape.size
		if not is_equal_approx(size.x,0.30) or not is_equal_approx(size.y,1.5): continue
		var base: MeshInstance3D = body.get_node("Surface")
		if not _authored_castle_finish(base): _assign(base,surfaces.material("masonry",Color("d0d7d6")))
		for child in body.get_children():
			if child is MeshInstance3D and child != base and not _authored_castle_finish(child): _assign(child,surfaces.material("brass"))

func _authored_castle_finish(view: MeshInstance3D) -> bool:
	return view.get_meta("arrival_castle_finish",false) or view.get_meta("loading_castle_finish",false) or view.get_meta("index_castle_finish",false) or view.get_meta("castle_campaign_finish",false)

func _reskin_details(layout: Node3D) -> void:
	for view: MeshInstance3D in layout.find_children("*","MeshInstance3D",true,false):
		if _authored_castle_finish(view): continue
		if not view.get_meta("observatory_art_detail",false) and not view.has_meta("observatory_background_surface"): continue
		var previous := view.material_override as StandardMaterial3D
		if _camera._faded_meshes.has(view.get_instance_id()):
			previous = _camera._faded_meshes[view.get_instance_id()].original_material as StandardMaterial3D
		if previous == null or previous in _protected_materials: continue
		if previous.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or previous.emission_enabled: continue
		var kind := ""
		if previous.resource_name.begins_with("ObservatorySample_"):
			kind = previous.resource_name.trim_prefix("ObservatorySample_")
		elif previous.metallic > 0.25:
			kind = "iron" if previous.albedo_color.get_luminance() < 0.28 else "edge" if previous.roughness < 0.45 else "brass"
		else:
			var ink := previous.albedo_color
			# Preserve paper, timber, film and warm-toned working records.
			if ink.r > ink.g*1.07 and ink.b < ink.g*0.94: continue
			kind = "stone"
		if view.get_meta("observatory_background_surface","") in ["masonry","shaft","vault"]: kind = "masonry"
		var tint := Color("d0d7d6") if kind == "masonry" else Color("d5dcd9") if kind == "stone" else Color.WHITE
		if previous.albedo_color.get_luminance() < 0.16: tint = Color("5c6e78")
		_assign(view,surfaces.material(kind,tint,previous.cull_mode == BaseMaterial3D.CULL_DISABLED))

func _assign(view: MeshInstance3D, material: StandardMaterial3D) -> void:
	var id := view.get_instance_id()
	if _camera._faded_meshes.has(id):
		# Keep camera-owned temporary alpha materials and their restore target
		# in sync, including when this pass is applied after a frame has drawn.
		var entry: Dictionary = _camera._faded_meshes[id]
		entry.original_material = material
		entry.material = material.duplicate()
		entry.material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		entry.material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		entry.alpha = material.albedo_color.a
		var ink: Color = material.albedo_color
		ink.a *= 1.0-entry.fade
		entry.material.albedo_color = ink
		view.material_override = entry.material
	else: view.material_override = material
