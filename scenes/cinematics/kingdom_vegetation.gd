extends RefCounted
## Low-poly river and hillside trees with a shared set of instanced meshes.

const LEAF_COLORS := [Color("608840"), Color("759744"), Color("8ba34d"), Color("527a43")]


static func plant(parent: Node3D, trees: Array[Vector4]) -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.072
	trunk.bottom_radius = 0.14
	trunk.height = 1.45
	trunk.radial_segments = 5
	var canopy := SphereMesh.new()
	canopy.radial_segments = 7
	canopy.rings = 4
	canopy.radius = 0.9
	canopy.height = 1.8
	var trunks := _instances(parent, "TreeTrunks", trunk, trees.size(), Color("725342"))
	var leaves := _instances(parent, "DeciduousCanopies", canopy, trees.size() * 3, Color.WHITE)
	for index in trees.size():
		var tree := trees[index]
		var root := Vector3(tree.x, tree.y, tree.z)
		var size := tree.w
		var turn := Basis(Vector3.UP, index * 2.36)
		trunks.set_instance_transform(index, Transform3D(turn.scaled(Vector3.ONE * size), root + Vector3.UP * 0.70 * size))
		for crown in 3:
			var pose := Vector3(-0.44 + crown * 0.46, 2.02 if crown == 1 else 1.51, 0.18 if crown == 2 else -0.13)
			var scale := Vector3(0.96, 1.17, 0.91) if crown == 1 else Vector3(0.83, 0.82, 0.86)
			var instance := index * 3 + crown
			leaves.set_instance_transform(instance, Transform3D(turn.scaled(scale * size), root + turn * pose * size))
			leaves.set_instance_color(instance, LEAF_COLORS[(index + crown) % LEAF_COLORS.size()])


static func _instances(parent: Node3D, label: String, mesh: Mesh, count: int, tint: Color) -> MultiMesh:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	instances.mesh = mesh
	instances.instance_count = count
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.94
	var view := MultiMeshInstance3D.new()
	view.name = label
	view.multimesh = instances
	view.material_override = material
	parent.add_child(view)
	return instances
