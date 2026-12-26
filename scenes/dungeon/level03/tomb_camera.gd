extends "res://scenes/dungeon/level03/tide_camera.gd"
## Art-only visibility for tall walls above the original low whitebox colliders.
func _visual_obstacles(points: PackedVector3Array, hidden: Dictionary) -> void:
	# All camera-to-actor segments lie inside this AABB. Skip the distant
	# architecture before testing individual chest, head and side points.
	var eye := global_position
	var rays := AABB(eye, Vector3.ZERO)
	for point in points: rays = rays.expand(point)
	rays = rays.grow(0.02)
	for visual in get_tree().get_nodes_in_group("tomb_visual_occluders"):
		if not get_parent().is_ancestor_of(visual) or not visual.is_visible_in_tree(): continue
		var bounds: AABB = visual.get_meta("tomb_bounds")
		var pose: Transform3D = visual.global_transform
		var world_bounds: AABB = pose * bounds
		if not world_bounds.intersects(rays): continue
		var inverse := pose.affine_inverse()
		var from := inverse * eye
		var blocked := false
		for point in points:
			if bounds.intersects_segment(from,inverse*point) != null:
				blocked = true
				break
		if not blocked: continue
		for mesh in visual.find_children("*","MeshInstance3D",true,false):
			if not mesh.is_visible_in_tree(): continue
			var id: int = mesh.get_instance_id()
			if not _faded_meshes.has(id): _remember_occluder(mesh)
			hidden[id] = 0.7
