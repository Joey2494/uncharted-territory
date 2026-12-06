extends RefCounted
## Shared mesh construction, without combat telegraph geometry.
static func material(color: Color, metal := false, glow := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.72 if metal else 0.0
	mat.roughness = 0.38 if metal else 0.91
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if color.a < 1.0: mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow:
		mat.emission_enabled = true
		mat.emission = Color(color.r, color.g, color.b)
		mat.emission_energy_multiplier = 1.6
	return mat

static func mesh(parent: Node3D, geometry: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = geometry
	instance.material_override = mat
	parent.add_child(instance)
	instance.position = at
	return instance

static func ellipsoid(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var geometry := SphereMesh.new()
	geometry.radius = 0.5
	geometry.height = 1.0
	geometry.radial_segments = 16
	geometry.rings = 10
	var instance := mesh(parent, geometry, at, mat)
	instance.scale = size
	return instance

static func box(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var geometry := BoxMesh.new()
	geometry.size = size
	return mesh(parent, geometry, at, mat)

static func rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material, taper := 1.0) -> MeshInstance3D:
	var geometry := CylinderMesh.new()
	geometry.height = a.distance_to(b)
	geometry.top_radius = radius * taper
	geometry.bottom_radius = radius
	geometry.radial_segments = 8
	var instance := mesh(parent, geometry, (a + b) * 0.5, mat)
	var up := (b - a).normalized()
	var right := up.cross(Vector3.FORWARD).normalized()
	if right.length_squared() < 0.01: right = Vector3.RIGHT
	instance.basis = Basis(right, up, right.cross(up))
	return instance

static func ring(parent: Node3D, at: Vector3, radius: float, thickness: float, mat: Material) -> MeshInstance3D:
	var geometry := TorusMesh.new()
	geometry.inner_radius = radius - thickness
	geometry.outer_radius = radius + thickness
	geometry.rings = 20
	geometry.ring_segments = 8
	return mesh(parent, geometry, at, mat)

static func cloth(parent: Node3D, at: Vector3, top: float, bottom: float, height: float, mat: Material, open_back := false) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := 24
	var rows := 7
	var points: Array[Vector3] = []
	for row in rows + 1:
		var t := float(row) / rows
		for col in columns + 1:
			var a := lerpf(0.35, TAU - 0.35, float(col) / columns) if open_back else TAU * col / columns
			var fold := sin(a * 12.0 + t * 0.8) * 0.045 * t
			var radius := lerpf(top, bottom, t) + fold
			points.append(Vector3(sin(a) * radius, -height * t + sin(a * 7.0) * t * t * 0.045, -cos(a) * radius * 0.72))
	for row in rows:
		for col in columns:
			var a := row * (columns + 1) + col
			var b := a + columns + 1
			for index in [a, b, a + 1, a + 1, b, b + 1]:
				surface.set_uv(Vector2(float(index % (columns + 1)) / columns, float(index / (columns + 1)) / rows))
				surface.add_vertex(points[index])
	surface.generate_normals()
	return mesh(parent, surface.commit(), at, mat)

static func crown(parent: Node3D, at: Vector3, size: float, silver: Material, ruby: Material) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.position = at
	root.scale = Vector3.ONE * size
	ring(root, Vector3.ZERO, 0.5, 0.065, silver)
	ring(root, Vector3.UP * 0.13, 0.51, 0.03, silver)
	for i in 7:
		var a := i * TAU / 7.0
		var base := Vector3(sin(a) * 0.49, 0.08, cos(a) * 0.49)
		var tip := Vector3(sin(a) * 0.57, 0.62 if i % 2 == 0 else 0.4, cos(a) * 0.57)
		rod(root, base, tip, 0.12, silver, 0.0)
		ellipsoid(root, base + Vector3.UP * 0.12, Vector3(0.11, 0.2, 0.09), ruby)
	rod(root, Vector3(0, 0.12, -0.5), Vector3(0, 1.0, -0.55), 0.19, silver, 0.0)
	ellipsoid(root, Vector3(0, 0.37, -0.58), Vector3(0.28, 0.4, 0.12), ruby)
	for side in [-1, 1]:
		for j in 3:
			rod(root, Vector3(side * (0.12 + j * 0.07), 0.18 + j * 0.11, -0.57), Vector3(side * (0.23 + j * 0.05), 0.29 + j * 0.13, -0.59), 0.024, silver)
	return root
